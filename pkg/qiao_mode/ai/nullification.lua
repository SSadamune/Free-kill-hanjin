local Adaptation = require "packages.qiao.pkg.qiao_mode.rules.adaptation"
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"
local Removal = require "packages.qiao.pkg.qiao_mode.ai.removal"
local Factions = require "packages.qiao.pkg.qiao_mode.rules.faction_tricks"
local Vine = require "packages.qiao.pkg.qiao_cards.skills.vine"
local Heg = require "packages.hegemony.util"

local Delayed = require "packages.qiao.pkg.qiao_mode.ai.delayed_tricks"

local M = {}
M.minimumThreat = 3

local drawCount = {
  qiao__foresight = 2,
  qiao__strengthen_state = 2,
}

local function damageThreat(ai, result, target)
  local hp = target.hp - math.max(0, result.direct - target.shield) - result.directHpLoss
  local pressure = result.direct > 0 and hp == 1 and target.hp > 1 and 2 or 0
  return -Damage.positionValue(ai, result, target, pressure)
end

local function responseThreat(ai, effect, name, value, defenseCost, uncertain)
  local target = effect.to
  if effect:isDisresponsive(target) then return value end
  local count = effect:getResponseTimes(target)
  if target == ai.player and count == 1 and defenseCost then
    return math.min(value, defenseCost(name) or value)
  end
  local visible, unknown = 0, 0
  for _, id in ipairs(target:getCardIds("h")) do
    if target == ai.player or ai.player:cardVisible(id, nil, true) then
      local card = Fk:getCardById(id)
      if card.trueName == name then visible = visible + 1 end
    else
      unknown = unknown + 1
    end
  end
  local responseCost = -Diplomacy.resourceScore(ai, target, -count * Income.unknown(ai, target))
  responseCost = math.max(-math.abs(value), math.min(math.abs(value), responseCost))
  if visible >= count then return responseCost end
  if count - visible > unknown then return value end
  local chance = 1 - (name == "jink" and 0.85 or 0.8) ^ unknown
  if count - visible > 1 then chance = chance ^ (count - visible) end
  return uncertain(chance, responseCost, value)
end

local function directDamage(ai, effect, defenseCost, uncertain)
  local card, target, source = effect.card, effect.to, effect.from
  if Vine.nullifiesCard(card) and Cost.effectable(target, Vine.name) then return 0 end
  local result = Damage.incoming(ai, effect, target)
  local value = damageThreat(ai, result, target)
  if card.trueName == "archery_attack" or card.trueName == "savage_assault" then
    return responseThreat(ai, effect, card.trueName == "archery_attack" and "jink" or "slash", value, defenseCost, uncertain)
  elseif card.trueName == "duel" then
    -- A Slash buys one exchange; additional replies can still be required.
    local reply = responseThreat(ai, effect, "slash", value, defenseCost, uncertain)
    return (value + reply) / 2
  elseif card.trueName == "drowning" then
    local equips = #target:getCardIds("e")
    if equips == 0 then return value end
    local gearLoss = equips * (4 - Income.equipmentLossDraw(ai, target))
    local gear = -Diplomacy.resourceScore(ai, target, -gearLoss)
    if effect.use and Adaptation.hasEffect(effect.use, "execute_both") then
      local amount = Damage.cardAmount(card, effect, source)
      local damage = Damage.assess(ai, target, amount, Damage.cardNature(card, effect),
        { source = source, card = card, ignoreTargetArmor = true })
      return -Damage.positionValue(ai, damage, target, gearLoss)
    end
    local harm = Health.harm(ai, target, result.direct, result.directHpLoss)
    return gearLoss < harm and gear or value
  elseif card.trueName == "fire_attack" then
    if target:isKongcheng() or not source or source:isKongcheng() then return 0 end
    return uncertain(1 - 0.75 ^ source:getHandcardNum(), value)
  elseif card.trueName == "unexpectation" then
    local hand = target:getHandcardNum()
    if hand == 0 then return 0 end
    local likelihood = 0.75
    if source == ai.player then
      for _, id in ipairs(target:getCardIds("h")) do
        if ai.player:cardVisible(id, nil, true) and Fk:getCardById(id).suit ~= card.suit then
          likelihood = 1
          break
        end
      end
    end
    return uncertain(likelihood, value)
  end
  return value
end

local function effectThreat(ai, effect, defenseCost, uncertain)
  local card, source, target = effect.card, effect.from, effect.to
  if not card or not target or not target:isAlive() or target:isRemoved() then return 0 end
  local function threat(targetChange)
    return -Diplomacy.resourceScore(ai, target, targetChange)
  end
  local hand, name = target:getHandcardNum(), card.trueName
  local draw = Income.unknown(ai, target)
  if name == "lightning" then
    local hongyan = "qiao__skill_wu011_2"
    local projected = Damage.assess(ai, target, 3, fk.ThunderDamage, { card = card })
    local harm = damageThreat(ai, projected, target)
    if (target == ai.player or target:hasShownSkill(hongyan)) and Cost.effectable(target, hongyan) then
      return Delayed.hasJuxian(ai, target) and harm or 0
    end
    return uncertain(8 / 52, harm) * Delayed.lightningWeight(ai, target)
  elseif name == "indulgence" then
    return uncertain(0.75, threat(-(2 + math.min(hand, 6) + 1.5 * draw))) * Delayed.phaseWeight(ai, target)
  elseif name == "supply_shortage" then
    return threat(-Income.blockDraw(ai, target))
  elseif Removal.isCard(card) or name == "dismantlement" or name == "snatch" then
    local obtains = name == "snatch" or card.name == "qiao__chasing_near" and source and source:distanceTo(target) == 1
    local loss = Removal.maxLoss(ai, target, obtains)
    if not loss then return 0 end
    local changes = { [target] = -loss }
    if obtains and source then changes[source] = (changes[source] or 0) + Income.drawValue(ai, source, 1) end
    return -Diplomacy.actionScore(ai, changes, 0)
  elseif name == "collateral" then
    local victim = effect:getSubTos(target)[1]
    local weapon = #target:getEquipments(Card.SubtypeWeapon) > 0 and 4.5 or 0
    local changes = { [target] = -weapon }
    if source then changes[source] = (changes[source] or 0) + weapon end
    local transfer = -Diplomacy.actionScore(ai, changes, 0)
    if not victim then return transfer end
    local slash = Fk:cloneCard("qiao__slash")
    local projected = Damage.assess(ai, victim, 1, fk.NormalDamage, { source = target, card = slash })
    return math.max(transfer, damageThreat(ai, projected, victim))
  elseif card.is_damage_card then
    return directDamage(ai, effect, defenseCost, uncertain)
  elseif name == "god_salvation" then
    return threat(Health.recovery(ai, target, 1))
  elseif name == "alliance_feast" then
    local value = target == source
      and math.max(draw, Health.recovery(ai, target, 1)) * math.max(0, #(effect.tos or {}) - 1) or draw
    return threat(value)
  elseif name == "iron_chain" or name == "fight_together" then
    if target.chained and name == "fight_together" then return threat(draw) end
    return threat((target.chained and 1 or -1) * (2 + (target.hp <= 1 and 2 or 0)))
  elseif name == "await_exhausted" or name == "amazing_grace" then
    return threat(Income.drawValue(ai, target, 1))
  elseif name == "threaten_emperor" then
    return hand > 0 and threat(Income.drawPhaseCount(ai, target) * draw + 2) or 0
  elseif card.name == "qiao__lure_tiger" then
    return threat(-(target == ai.room.current and 6 or 3))
  elseif card.name == "qiao__danggu_zhihuo" then
    return threat(-((target.general ~= "anjiang" or target.deputyGeneral ~= "anjiang") and 5 or 3))
  elseif card.name == "qiao__luanwu_chaos" then
    return hand > 0 and threat(-Removal.handLoss(ai, target)) or 0
  elseif card.name == "qiao__command_world" then
    local healthLead = 0
    for _, other in ipairs(ai.room:getPresentPlayers()) do
      if ai:isEnemy(other) and other.hp < target.hp then healthLead = healthLead + 1 end
    end
    return threat(-math.min(10, 2.5 * healthLead))
  elseif card.name == "qiao__restore_heartland" then
    local boosted = Factions.useConfirmed(effect.extra_data) and Factions.isConfirmedKingdom(source, "shu")
    return threat((boosted and 2 or 1) * draw)
  elseif card.name == "qiao__sihai_guiping" then
    return threat(2 * draw)
  end
  return threat((drawCount[card.name] or 0) * draw)
end

local function pendingTargets(effect, first)
  local use = effect.use or effect
  local targets = {}
  local pending = not first
  for _, target in ipairs(use.tos or (effect.to and { effect.to }) or {}) do
    if target == first then pending = true end
    if pending and target:isAlive() and not target:isRemoved()
      and not table.contains(use.nullifiedTargets or {}, target) then
      table.insert(targets, target)
    end
  end
  return targets
end

local function effectFor(effect, target)
  if effect.to == target then return effect end
  local use = effect.use or effect
  return CardEffectData:new{
    from = use.from, card = use.card, to = target, tos = use.tos, subTos = use.subTos, use = use,
    extra_data = use.extra_data, additionalDamage = use.additionalDamage, additionalRecover = use.additionalRecover,
  }
end

local function prevention(ai, effect, pending, blocked, sign, defenseCost, alternatives)
  if effect.card.trueName == "befriend_attacking" then
    local use = effect.use or effect
    local drawn = (use.extra_data or effect.extra_data or {}).qiao_befriend_attacking_drawn
    local remaining = table.filter(pending, function(target) return not table.contains(blocked, target) end)
    local allowed = Income.befriendChanges(ai, use.from, pending, drawn)
    local prevented = Income.befriendChanges(ai, use.from, remaining, drawn)
    for player, change in pairs(alternatives or {}) do
      prevented[player] = (prevented[player] or 0) + change
    end
    return sign * (Diplomacy.actionScore(ai, prevented, 0) - Diplomacy.actionScore(ai, allowed, 0))
  end
  local function uncertain(chance, success, failure)
    -- Risk applies to the signed payoff of declining, including on a counter.
    return -sign * Personality.binaryValue(ai, chance, -sign * success, -sign * (failure or 0))
  end
  local value = 0
  for _, target in ipairs(blocked) do
    if table.contains(pending, target) then
      value = value + effectThreat(ai, effectFor(effect, target), defenseCost, uncertain)
    end
  end
  return sign * (value + (alternatives and Diplomacy.actionScore(ai, alternatives, 0) or 0))
end

-- Estimate cancellation before effect resolution, including any replacement effects.
function M.prevent(ai, use, targets, alternatives)
  return prevention(ai, use, pendingTargets(use), targets, 1, nil, alternatives)
end

local function nullificationScope(effect, pending, national)
  if national and Diplomacy.knownKingdom(effect.to.kingdom) then
    return table.filter(pending, function(target) return Heg.compareKingdomWith(effect.to, target) end)
  end
  return { effect.to }
end

function M.threat(ai, effect, defenseCost, national)
  local sign = 1
  local firstNullification
  while effect and effect.card and effect.card.trueName == "nullification" do
    firstNullification = effect
    sign = -sign
    effect = effect.responseToEvent
  end
  if not effect or not effect.card or not effect.to then return 0 end
  if firstNullification then
    national = (firstNullification.extra_data or {}).hegN_all
  end
  local pending = pendingTargets(effect, effect.to)
  return prevention(ai, effect, pending, nullificationScope(effect, pending, national), sign, defenseCost)
end

return M
