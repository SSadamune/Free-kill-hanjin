local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local Control = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.server_control"
local Rules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local BronzeSparrow = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.skills.bronze_sparrow"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"

local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local M = {}

local function damageBenefit(ai, use, target, bonus, options)
  local nature = Damage.cardNature(use.card, use)
  local amount = Damage.cardAmount(use.card, use) + bonus
  local projected = Damage.assess(ai, target, amount, nature, options)
  if not Damage.worth(projected) then return end
  local before = bonus > 0 and Damage.assess(ai, target, amount - bonus, nature, options)
  local gain = Damage.value(projected) - (before and before.balance or 0)
  if gain > 0 then return gain, projected, before end
end

local function equipmentBenefit(target, all)
  local count = #target:getCardIds("e")
  if count == 0 then return end
  local defense = #target:getEquipments(Card.SubtypeArmor) > 0 and 0.5 or 0
  local refund = target:hasSkill("ziqiao__skill_wu008_2") and 1 or 0
  return 1.5 + (all and math.min(count, 3) or 1) + defense - refund
end

local function extraTargetBenefit(ai, use, entry, score)
  if use.card.name == "ziqiao__collateral" then return end
  local candidates = ExtraTargets.candidates(ai.room, use, {
    target_condition = entry.target_condition, excluded_player_id = ai.player.id,
  })
  local actor = use.from.ai
  if Control.isRobot(use.from) and actor and actor.hostileScore then
    local chosen = Cards.bestCandidate(actor, candidates, function(target)
      return M.targetScore(actor, use.card, target, "#ziqiao_adaptation_add_target", use)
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
  local card, effect = use.card, entry.effect
  if effect == "draw" then
    return Diplomacy.actionScore(ai, { [use.from] = Income.drawValue(ai, use.from, 1) }, 0)
  end
  local options = {
    partner = temporary and use.from.ai or nil,
    source = use.from,
    card = card,
    -- Water Attack discards every equipped card before dealing thunder.
    ignoreTargetArmor = effect == "execute_both" and card.name == "ziqiao__drowning",
  }
  local function effectOf(target)
    if not ai:isEnemy(target) or table.contains(use.nullifiedTargets or {}, target)
      or (temporary and not use.from.ai:isEnemy(target)) then return end
    local loss, projected, before, ownChange
    if effect == "execute_both" and card.name == "ziqiao__drowning" then
      local equipment = equipmentBenefit(target, true)
      local damage
      damage, projected = damageBenefit(ai, use, target, 0, options)
      if not equipment or not damage then return end
      -- The unassisted target can choose the cheaper consequence.
      if equipment > damage then loss, projected = equipment, nil end
    elseif effect == "execute_both" and card.name == "ziqiao__chasing_near" then
      if #target:getCardIds("he") >= 2 and #target:getCardIds("j") == 0 then
        loss = #target:getCardIds("e") > 0 and 3 or 2.5
      end
    elseif effect == "discard_target_equip" then
      loss = equipmentBenefit(target, false)
    elseif effect == "damage" and card.is_damage_card then
      local _
      _, projected, before = damageBenefit(ai, use, target, 1, options)
    elseif effect == "add_target" and Cards.scoreTarget(ai, card, target, use) then
      if card.is_damage_card then
        if card.name == "ziqiao__fire_attack" and use.from:isKongcheng() then return end
        local _
        _, projected = damageBenefit(ai, use, target, 0, options)
        if card.name == "ziqiao__unexpectation" or card.name == "ziqiao__fire_attack"
          or (card.trueName == "slash" and not target:isKongcheng()) then ownChange = -0.75 end
      else
        loss = 2.5
      end
    end
    if not loss and not projected then return end
    return { loss = loss, projected = projected, before = before, ownChange = ownChange or 0 }
  end

  local function add(changes, target, outcome)
    if outcome.loss then changes[target] = (changes[target] or 0) - outcome.loss end
    local raw = outcome.ownChange
    if outcome.projected then raw = raw + Damage.addPositionChanges(outcome.projected, changes, 1) end
    if outcome.before then raw = raw + Damage.addPositionChanges(outcome.before, changes, -1) end
    return raw
  end
  if effect == "add_target" then
    local function targetValue(target)
      local outcome = effectOf(target)
      if not outcome then return end
      local changes = {}
      local ownChange = add(changes, target, outcome)
      return Diplomacy.actionScore(ai, changes, ownChange)
    end
    return extraTargetBenefit(ai, use, entry, function(target)
      return Cards.extraTarget(ai, use, target, targetValue)
    end)
  end
  local changes, ownChange = {}, 0
  for _, target in ipairs(use.tos) do
    local outcome = effectOf(target)
    if not outcome then return end
    ownChange = ownChange + add(changes, target, outcome)
  end
  return Diplomacy.actionScore(ai, changes, ownChange)
end

function M.support(ai, extra)
  local use, entry = Rules.supportContext(extra)
  if not use then return end
  local temporary = not ai:isFriend(use.from)
  if temporary and (not ai:isEnemy(use.from) or not use.from.ai or not use.from.ai.hostileScore) then return end
  local value = benefit(ai, use, entry, temporary)
  if not value then return end
  return Cost.select(ai, 1, nil, function(id) return value > Cost.value(ai, id) end)
end

local function bronzeBenefit(ai, use, entry)
  local card, effect = use.card, entry.effect
  if effect == "draw" then return Income.unknown(ai, ai.player) end
  if effect == "obtain_response_card" then
    if not use.responseToEvent or not use.toCard then return 0 end
    local value = 0
    for _, id in ipairs(Materials.current(ai.room, use.toCard)) do
      value = value + Cost.gainValue(ai, ai.player, Fk:getCardById(id))
    end
    return value
  end
  if effect == "add_target" or effect == "remove_target" then
    local targets = effect == "add_target" and ExtraTargets.candidates(ai.room, use, {
      target_condition = entry.target_condition,
    }) or use.tos
    local _, value = Cards.bestCandidate(ai, targets, function(target)
      return M.targetScore(ai, card, target, "#ziqiao_adaptation_" .. effect, use)
    end)
    return value
  end
  if effect == "execute_both" or effect == "discard_target_equip" then return benefit(ai, use, entry, false) end

  local total = 0
  for _, target in ipairs(use.tos) do
    if not table.contains(use.nullifiedTargets or {}, target) then
      if not Diplomacy.canAttack(ai, target) then return end
      local before = Cards.attackBenefit(ai, card, target, use) or 0
      if effect == "damage" or effect == "thunder_damage" then
        local bonus = effect == "damage" and 1 or 0
        local nature = effect == "thunder_damage" and fk.ThunderDamage or nil
        local adjusted = Cards.damageOutcome(ai, card, target, use, nil, bonus, nature)
        if adjusted and adjusted.unsafe then return end
        local after = Cards.attackBenefit(ai, card, target, use, nil, bonus, nature) or 0
        total = total + after - before
      elseif effect == "disresponsive" then
        if card.trueName == "slash" then
          local unopposed = table.simpleClone(use)
          unopposed.disresponsive = true
          total = total + (Cards.attackBenefit(ai, card, target, unopposed) or 0) - before
        elseif card.name == "ziqiao__collateral" and not target:isKongcheng() and not ai.player:isHandAreaSealed()
          and #target:getEquipments(Card.SubtypeWeapon) > 0 and not table.contains(use.disresponsiveList or {}, target) then
          total = total + 2
        end
      end
    end
  end
  return total
end

local function ignoreBenefit(ai, use, choices)
  if not use or use.from ~= ai.player or not use.card then return end
  local natural = Rules.snapshot(ai.room, use)
  local extra = use.extra_data or {}
  local best, bestValue = nil, 0
  local effective = {}
  for _, entry in ipairs(Rules.effectiveEntries(use.card, use, ai.player)) do effective[entry.id] = entry end
  for index, displayed in ipairs(BronzeSparrow.ignorableEntries(use)) do
    local entry, choice = effective[displayed.id], choices[index]
    if entry and choice and not natural[entry.condition] and not table.find(extra.ziqiao_adaptation_ignores or {}, function(token)
      return not token.spent and (token.entry_id or token.chosen_id) == entry.id
    end) then
      local value = bronzeBenefit(ai, use, entry)
      if value and value > bestValue then best, bestValue = choice, value end
    end
  end
  return best, bestValue
end

function M.bronzeSparrow(ai, use, choices)
  return ignoreBenefit(ai, use, choices)
end

function M.ignoreChoice(ai, use, choices)
  if not use then return end
  local entries = Rules.effectiveEntries(use.card, use, ai.player)
  return Requests.bestOutcome(choices, function(choice)
    local fields = choice:split(":")
    for _, entry in ipairs(entries) do
      if fields[4] == "ziqiao_condition_" .. entry.condition and fields[5] == "ziqiao_adaptation_" .. entry.effect then
        return bronzeBenefit(ai, use, entry)
      end
    end
  end)
end

function M.tongfaValue(ai, use)
  local choices = {}
  for i in ipairs(BronzeSparrow.ignorableEntries(use)) do choices[i] = i end
  local _, gain = ignoreBenefit(ai, use, choices)
  return gain or 0
end

function M.targetScore(ai, card, target, prompt, use)
  if prompt == "#ziqiao_adaptation_remove_target" then
    if Cards.isHarmful(card) and not ai:isEnemy(target) then
      if Removal.isCard(card) and Removal.effectValue(ai, card, target) then return end
      return (ai:isFriend(target) and 30 or 15) - target.hp
    elseif card.name == "ziqiao__restore_heartland" then
      return ai:hostileScore(target, 1)
    end
  elseif prompt == "#ziqiao_adaptation_sub_target" then
    if card.name == "ziqiao__collateral" then return ai:hostileScore(target, 20 - target.hp) end
  else
    return Cards.extraTarget(ai, use, target, function(to)
      if card.name == "ziqiao__collateral" then return ai:hostileScore(to, #to:getEquipments(Card.SubtypeWeapon)) end
      return Cards.scoreTarget(ai, card, to, use)
    end)
  end
end

return M
