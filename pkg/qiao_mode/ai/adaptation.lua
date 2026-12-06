local Control = require "packages.qiao.pkg.qiao_mode.rules.server_control"
local Rules = require "packages.qiao.pkg.qiao_mode.rules.adaptation"
local ExtraTargets = require "packages.qiao.pkg.qiao_mode.rules.extra_targets"
local Cards = require "packages.qiao.pkg.qiao_mode.ai.cards"
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Removal = require "packages.qiao.pkg.qiao_mode.ai.removal"
local SlashDefense = require "packages.qiao.pkg.qiao_mode.ai.slash_defense"
local BronzeSparrow = require "packages.qiao.pkg.qiao_cards.skills.bronze_sparrow"
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"

local M = {}

local function damageBenefit(ai, use, target, bonus, options)
  local nature = Damage.cardNature(use.card, use)
  local amount = Damage.cardAmount(use.card, use) + bonus
  local projected = Damage.assess(ai, target, amount, nature, options)
  if not Damage.worth(projected) then return end
  local before = bonus > 0 and Damage.assess(ai, target, amount - bonus, nature, options)
  local gain = Damage.value(projected) - (before and before.balance or 0)
  if gain > 0 then return gain end
end

local function equipmentBenefit(target, all)
  local count = #target:getCardIds("e")
  if count == 0 then return end
  local defense = #target:getEquipments(Card.SubtypeArmor) > 0 and 0.5 or 0
  local refund = target:hasSkill("qiao__skill_wu008_2") and 1 or 0
  return 1.5 + (all and math.min(count, 3) or 1) + defense - refund
end

local function extraTargetBenefit(ai, use, entry, score)
  if use.card.name == "qiao__collateral" then return end
  local candidates = ExtraTargets.candidates(ai.room, use, {
    target_condition = entry.target_condition, excluded_player_id = ai.player.id,
  })
  local actor = use.from.ai
  if Control.isRobot(use.from) and actor and actor.hostileScore then
    local chosen = Cards.bestCandidate(actor, candidates, function(target)
      return M.targetScore(actor, use.card, target, "#qiao_adaptation_add_target", use)
    end)
    if chosen then return score(chosen) end
    return
  end
  -- A human controls the next selection. Price the least favorable option.
  local lowest
  for _, target in ipairs(candidates) do
    local value = score(target)
    if not value then return end
    lowest = lowest and math.min(lowest, value) or value
  end
  return lowest
end

local function benefit(ai, use, entry, temporary)
  local function allowed(target)
    return ai:isEnemy(target) and (not temporary or use.from.ai:isEnemy(target))
  end
  local card, effect = use.card, entry.effect
  if effect == "draw" and not temporary then return Income.unknown(ai, use.from) end
  local options = {
    partner = temporary and use.from.ai or nil,
    source = use.from,
    card = card,
    -- Water Attack discards every equipped card before dealing thunder.
    ignoreTargetArmor = effect == "execute_both" and card.name == "qiao__drowning",
  }
  local function score(target)
    if not allowed(target) or table.contains(use.nullifiedTargets or {}, target) then return end
    local value
    if effect == "execute_both" and card.name == "qiao__drowning" then
      local equipment = equipmentBenefit(target, true)
      local damage = damageBenefit(ai, use, target, 0, options)
      -- The unassisted target can choose the cheaper consequence. The
      -- incremental pressure is the more expensive consequence.
      if equipment and damage then value = math.max(equipment, damage) end
    elseif effect == "execute_both" and card.name == "qiao__chasing_near" then
      if #target:getCardIds("he") >= 2 and #target:getCardIds("j") == 0 then
        value = #target:getCardIds("e") > 0 and 3 or 2.5
      end
    elseif effect == "discard_target_equip" then
      value = equipmentBenefit(target, false)
    elseif effect == "damage" and card.is_damage_card then
      value = damageBenefit(ai, use, target, 1, options)
    elseif effect == "add_target" and Cards.scoreTarget(ai, card, target, use) then
      if card.is_damage_card then
        value = damageBenefit(ai, use, target, 0, options)
        if value and (card.name == "qiao__unexpectation" or card.name == "qiao__fire_attack"
          or (card.trueName == "slash" and not target:isKongcheng())) then value = value - 0.75 end
        if card.name == "qiao__fire_attack" and use.from:isKongcheng() then return end
      else
        value = 2.5
      end
    end
    if value then return value + 2 * math.max(0, -0.4 - ai:attitude(target)) end
  end

  if effect == "add_target" then return extraTargetBenefit(ai, use, entry, score) end
  local total = 0
  for _, target in ipairs(use.tos) do
    local value = score(target)
    if not value then return end
    total = total + value
  end
  return total
end

function M.support(ai, extra)
  local use, entry = Rules.supportContext(extra)
  if not use then return end
  local temporary = not ai:isFriend(use.from)
  if temporary and (ai:attitude(use.from) <= 0 or not use.from.ai or not use.from.ai.hostileScore) then return end
  local value = benefit(ai, use, entry, temporary)
  if not value or (temporary and value < 1.25 * Health.baseUnit(ai)) then return end
  if entry.effect ~= "draw" then value = value * Diplomacy.supportWeight(ai, use.from, temporary) end
  value = ai:supportScore(use.from, value)

  local lowReserve = ai.player.hp <= 1 or ai.player:getHandcardNum() <= 2
  local margin = (lowReserve and 1.5 or 0.5) + (temporary and 1.5 or 0)
  local budget = (lowReserve and 2 or 4) - (temporary and 1 or 0)
  return Cost.select(ai, 1, budget, function(id) return value > Cost.value(ai, id) + margin end)
end

local function bronzeBenefit(ai, use, entry)
  local card, effect = use.card, entry.effect
  if effect == "draw" then return Income.unknown(ai, ai.player) end
  if effect == "obtain_response_card" then
    if not use.responseToEvent or not use.toCard or ai.room:getCardArea(use.toCard) ~= Card.Processing then return 0 end
    local value = 0
    for _, id in ipairs(Card:getIdList(use.toCard)) do
      value = value + Cost.gainValue(ai, ai.player, Fk:getCardById(id))
    end
    return value
  end
  if effect == "add_target" or effect == "remove_target" then
    local targets = effect == "add_target" and ExtraTargets.candidates(ai.room, use, {
      target_condition = entry.target_condition,
    }) or use.tos
    local _, value = Cards.bestCandidate(ai, targets, function(target)
      return M.targetScore(ai, card, target, "#qiao_adaptation_" .. effect, use)
    end)
    return value
  end
  if effect == "execute_both" or effect == "discard_target_equip" then return benefit(ai, use, entry, false) end

  local total = 0
  for _, target in ipairs(use.tos) do
    if not table.contains(use.nullifiedTargets or {}, target) then
      if not ai:isEnemy(target) then return end
      local before = Cards.attackValue(ai, card, target, use) or 0
      if effect == "damage" or effect == "thunder_damage" then
        local bonus = effect == "damage" and 1 or 0
        local nature = effect == "thunder_damage" and fk.ThunderDamage or nil
        local adjusted = Cards.damageOutcome(ai, card, target, use, nil, bonus, nature)
        if adjusted and adjusted.unsafe then return end
        local after = adjusted and Damage.worth(adjusted)
          and SlashDefense.expectedDamage(ai, Damage.value(adjusted), ai.player, card, target, use) or 0
        total = total + after - before
      elseif effect == "disresponsive" then
        local outcome = Cards.damageOutcome(ai, card, target, use)
        if card.trueName == "slash" and outcome and Damage.worth(outcome) then
          total = total + Damage.value(outcome) - before
        elseif card.name == "qiao__collateral" and not target:isKongcheng() and not ai.player:isHandAreaSealed()
          and #target:getEquipments(Card.SubtypeWeapon) > 0 and not table.contains(use.disresponsiveList or {}, target) then
          total = total + 2
        end
      end
    end
  end
  return total
end

function M.bronzeSparrow(ai, use, choices)
  if not use or use.from ~= ai.player or not use.card then return end
  local natural = Rules.snapshot(ai.room, use)
  local extra = use.extra_data or {}
  local best, bestValue = nil, 0
  local effective = {}
  for _, entry in ipairs(Rules.effectiveEntries(use.card, use, ai.player)) do effective[entry.id] = entry end
  for index, displayed in ipairs(BronzeSparrow.ignorableEntries(use)) do
    local entry, choice = effective[displayed.id], choices[index]
    if entry and choice and not natural[entry.condition] and not table.find(extra.qiao_adaptation_ignores or {}, function(token)
      return not token.spent and (token.entry_id or token.chosen_id) == entry.id
    end) then
      local value = bronzeBenefit(ai, use, entry)
      if value and value > bestValue then best, bestValue = choice, value end
    end
  end
  return best
end

function M.targetScore(ai, card, target, prompt, use)
  if prompt == "#qiao_adaptation_remove_target" then
    if Cards.isHarmful(card) and not ai:isEnemy(target) then
      if Removal.isCard(card) and Removal.effectValue(ai, card, target) then return end
      return (ai:isFriend(target) and 30 or 15) - target.hp
    elseif card.name == "qiao__restore_heartland" then
      return ai:hostileScore(target, 1)
    end
  elseif prompt == "#qiao_adaptation_sub_target" then
    if card.name == "qiao__collateral" then return ai:hostileScore(target, 20 - target.hp) end
  elseif card.name == "qiao__collateral" then
    return ai:hostileScore(target, #target:getEquipments(Card.SubtypeWeapon))
  else
    return Cards.scoreTarget(ai, card, target, use)
  end
end

return M
