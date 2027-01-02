local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Unexpectation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.unexpectation"
local Factions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_tricks"
local Vine = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.skills.vine"
local Heg = require "packages.hegemony.util"

local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"

local M = {}
M.minimumThreat = 3

local drawCount = {
  ziqiao__foresight = 2,
  ziqiao__strengthen_state = 2,
}

-- Both trusts belong to this observer. Only the caster's own declared target
-- (or the attached victim they chose for Collateral) receives this weight.
local function intendedWeight(ai, effect, victim, forNullification)
  local use, source, target = effect.use, effect.from, effect.to
  if not forNullification or not source or not use or (use.ziqiaoTrickTargetChoosers or {})[target] ~= source then return 1 end
  if victim ~= target and not table.contains((use.ziqiaoChosenSubTargets or {})[target] or {}, victim) then return 1 end
  local a, b = Diplomacy.allianceTrust(ai, source), Diplomacy.allianceTrust(ai, victim)
  if a <= 0 or b <= 0 then return 1 end
  return (1 + b - a) / 2
end

local function weightLoss(value, weight)
  return value > 0 and value * weight or value
end

local function damageThreat(ai, result, target, weight, forNullification, priority)
  local hp = target.hp - math.max(0, result.direct - target.shield) - result.directHpLoss
  local pressure = priority or (result.direct > 0 and hp == 1 and target.hp > 1 and 2 or 0)
  local full = -Damage.positionValue(ai, result, target, pressure)
  if forNullification and hp <= 0 and target.hp > 0 and not ai:isFriend(target) then
    full = full + math.max(0, ai:attitude(target)) * Diplomacy.seatResources(ai.room, target)
  end
  if weight == 1 then return full end
  local others = -Damage.positionWithoutTarget(ai, result, target)
  return others + weightLoss(full - others, weight)
end

local function transferThreat(ai, source, target, loss, gain, weight)
  local changes = {}
  if source then changes[source] = gain end
  local others = -Diplomacy.actionScore(ai, changes, 0)
  changes[target] = (changes[target] or 0) - loss
  local full = -Diplomacy.actionScore(ai, changes, 0)
  return others + weightLoss(full - others, weight)
end

local function responseThreat(ai, effect, name, value, defenseCost, uncertain, weight)
  local target = effect.to
  if effect:isDisresponsive(target) then return value end
  local count = effect:getResponseTimes(target)
  if target == ai.player and count == 1 and defenseCost then
    local cost = defenseCost(name)
    return cost and math.min(value, weightLoss(cost, weight)) or value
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
  responseCost = weightLoss(responseCost, weight)
  responseCost = math.max(-math.abs(value), math.min(math.abs(value), responseCost))
  if visible >= count then return responseCost end
  if count - visible > unknown then return value end
  local chance = 1 - (name == "jink" and 0.85 or 0.8) ^ unknown
  if count - visible > 1 then chance = chance ^ (count - visible) end
  return uncertain(chance, responseCost, value)
end

local function directDamage(ai, effect, defenseCost, uncertain, forNullification, weight)
  local card, target, source = effect.card, effect.to, effect.from
  if Vine.nullifiesCard(card) and Cost.effectable(target, Vine.name) then return 0 end
  local result = Damage.incoming(ai, effect, target, forNullification)
  local value = damageThreat(ai, result, target, weight, forNullification)
  if card.trueName == "archery_attack" or card.trueName == "savage_assault" then
    return responseThreat(ai, effect, card.trueName == "archery_attack" and "jink" or "slash", value, defenseCost, uncertain, weight)
  elseif card.trueName == "duel" then
    -- A Slash buys one exchange; additional replies can still be required.
    local reply = responseThreat(ai, effect, "slash", value, defenseCost, uncertain, weight)
    return (value + reply) / 2
  elseif card.trueName == "drowning" then
    local equips = #target:getCardIds("e")
    if equips == 0 then return value end
    local gearLoss = equips * (4 - Income.equipmentLossDraw(ai, target))
    local gear = weightLoss(-Diplomacy.resourceScore(ai, target, -gearLoss), weight)
    if source and table.contains(card.skillNames, "ziqiao__skill_han061_2") and not (effect.use and effect.use.ziqiao_daofa) then
      gear = gear - Diplomacy.resourceScore(ai, source, Income.drawValue(ai, source, 2))
    end
    if effect.use and Adaptation.hasEffect(effect.use, "execute_both") then
      local amount = Damage.cardAmount(card, effect, source)
      local damage = Damage.assess(ai, target, amount, Damage.cardNature(card, effect),
        { source = source, card = card, ignoreTargetArmor = true, weighHidden = forNullification })
      return damageThreat(ai, damage, target, weight, forNullification, gearLoss)
    end
    local harm = Health.harm(ai, target, result.direct, result.directHpLoss)
    return gearLoss < harm and gear or value
  elseif card.trueName == "fire_attack" then
    if target:isKongcheng() or not source or source:isKongcheng() then return 0 end
    if not result.propagates and Heg.compareKingdomWith(source, target) and not (effect.extra_data or {}).extra_effect
      and Damage.avoidsFriendlyDamage(ai, source, target, result) then return 0 end
    return uncertain(1 - 0.75 ^ source:getHandcardNum(), value)
  elseif card.trueName == "unexpectation" then
    if target:isKongcheng() or not source then return 0 end
    -- The chooser's visible cards decide whether a mismatch is certain; the
    -- valuer's own knowledge only fills in cards hidden from the chooser.
    return uncertain(Unexpectation.hitChance(ai, card, target, source, effect.use or effect), value)
  end
  return value
end

local function effectThreat(ai, effect, defenseCost, uncertain, forNullification)
  local card, source, target = effect.card, effect.from, effect.to
  if not card or not target or not target:isAlive() or target:isRemoved() then return 0 end
  local weight = intendedWeight(ai, effect, target, forNullification)
  local function threat(targetChange)
    return weightLoss(-Diplomacy.resourceScore(ai, target, targetChange), weight)
  end
  local hand, name = target:getHandcardNum(), card.trueName
  local draw = Income.unknown(ai, target)
  if name == "lightning" then
    local hongyan = "ziqiao__skill_wu011_2"
    local projected = Damage.assess(ai, target, 3, fk.ThunderDamage, { card = card, weighHidden = forNullification })
    local harm = damageThreat(ai, projected, target, weight, forNullification)
    if (target == ai.player or target:hasShownSkill(hongyan)) and Cost.effectable(target, hongyan) then
      return Delayed.hasJuxian(ai, target) and harm or 0
    end
    return uncertain(8 / 52, harm) * Delayed.lightningWeight(ai, target)
  elseif name == "indulgence" then
    return uncertain(0.75, threat(-(2 + math.min(hand, 6) + 1.5 * draw))) * Delayed.phaseWeight(ai, target)
  elseif name == "supply_shortage" then
    return threat(-Income.blockDraw(ai, target))
  elseif Removal.isCard(card) or name == "dismantlement" or name == "snatch" then
    local obtains = name == "snatch" or card.name == "ziqiao__chasing_near" and source and source:distanceTo(target) == 1
    local loss = Removal.maxLoss(ai, target, obtains, source)
    if not loss then return 0 end
    local gain = obtains and source and Income.drawValue(ai, source, 1) or 0
    return transferThreat(ai, source, target, loss, gain, weight)
  elseif name == "collateral" then
    local victim = effect:getSubTos(target)[1]
    local weapon = #target:getEquipments(Card.SubtypeWeapon) > 0 and 4.5 or 0
    local transfer = transferThreat(ai, source, target, weapon, weapon, weight)
    if not victim then return transfer end
    local slash = Fk:cloneCard("ziqiao__slash")
    local projected = Damage.assess(ai, victim, 1, fk.NormalDamage,
      { source = target, card = slash, weighHidden = forNullification })
    local victimWeight = intendedWeight(ai, effect, victim, forNullification)
    return math.max(transfer, damageThreat(ai, projected, victim, victimWeight, forNullification))
  elseif card.is_damage_card then
    return directDamage(ai, effect, defenseCost, uncertain, forNullification, weight)
  elseif name == "god_salvation" then
    return threat(Health.recovery(ai, target, 1))
  elseif name == "alliance_feast" then
    local value = target == source
      and math.max(draw, Health.recovery(ai, target, 1)) * math.max(0, #(effect.tos or {}) - 1) or draw
    return threat(value)
  elseif name == "iron_chain" or name == "fight_together" then
    if target.chained and name == "fight_together" then return threat(draw) end
    return threat((target.chained and 1 or -1) * (2 + (target.hp <= 1 and 2 or 0)))
  elseif name == "await_exhausted" and source and table.contains(card.skillNames, "ziqiao__skill_qun240_1") then
    local changes = {[target] = 0.55 * draw}
    changes[source] = (changes[source] or 0) + Diplomacy.pointsPerCard
    return -Diplomacy.actionScore(ai, changes, 0)
  elseif name == "await_exhausted" or name == "amazing_grace" then
    return threat(Income.drawValue(ai, target, 1))
  elseif name == "threaten_emperor" then
    return hand > 0 and threat(Income.drawPhaseCount(ai, target) * draw + 2) or 0
  elseif card.name == "ziqiao__lure_tiger" then
    return threat(-(target == ai.room.current and 6 or 3))
  elseif card.name == "ziqiao__danggu_zhihuo" then
    return threat(-((target.general ~= "anjiang" or target.deputyGeneral ~= "anjiang") and 5 or 3))
  elseif card.name == "ziqiao__luanwu_chaos" then
    return hand > 0 and threat(-Removal.handLoss(ai, target)) or 0
  elseif card.name == "ziqiao__command_world" then
    local healthLead = 0
    for _, other in ipairs(ai.room:getPresentPlayers()) do
      if ai:isEnemy(other) and other.hp < target.hp then healthLead = healthLead + 1 end
    end
    return threat(-math.min(10, 2.5 * healthLead))
  elseif card.name == "ziqiao__restore_heartland" then
    local boosted = Factions.useConfirmed(effect.extra_data) and Factions.isConfirmedKingdom(source, "shu")
    return threat((boosted and 2 or 1) * draw)
  elseif card.name == "ziqiao__sihai_guiping" then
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

local function graceChanges(ai, pool, targets)
  local remaining, changes = table.simpleClone(pool), {}
  for _, target in ipairs(targets) do
    if #remaining == 0 then break end
    local best, highest = 1, -math.huge
    for index, id in ipairs(remaining) do
      local value = target == ai.player and Cost.value(ai, id) or Cost.gainValue(ai, target, Fk:getCardById(id))
      if value > highest then best, highest = index, value end
    end
    table.remove(remaining, best)
    changes[target] = Income.received(ai, target, highest, 1)
  end
  return changes
end

local function prevention(ai, effect, pending, blocked, sign, defenseCost, alternatives, forNullification)
  local use = effect.use or effect
  local extra = use.extra_data or effect.extra_data or {}
  if effect.card.trueName == "befriend_attacking" or (effect.card.trueName == "amazing_grace" and extra.AGFilled) then
    local remaining = table.filter(pending, function(target) return not table.contains(blocked, target) end)
    local function changes(targets)
      if effect.card.trueName == "amazing_grace" then return graceChanges(ai, extra.AGFilled, targets) end
      return Income.befriendChanges(ai, use.from, targets, use.ziqiao_befriend_effective)
    end
    local allowed, prevented = changes(pending), changes(remaining)
    for player, change in pairs(alternatives or {}) do
      prevented[player] = (prevented[player] or 0) + change
    end
    local value = Diplomacy.actionScore(ai, prevented, 0) - Diplomacy.actionScore(ai, allowed, 0)
    return sign * value
  end
  local function uncertain(chance, success, failure)
    -- Risk applies to the signed payoff of declining, including on a counter.
    return -sign * Personality.binaryValue(ai, chance, -sign * success, -sign * (failure or 0))
  end
  local value = 0
  for _, target in ipairs(blocked) do
    if table.contains(pending, target) then
      local hit = effectFor(effect, target)
      value = value + effectThreat(ai, hit, defenseCost, uncertain, forNullification)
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
  return prevention(ai, effect, pending, nullificationScope(effect, pending, national), sign, defenseCost, nil, true)
end

return M
