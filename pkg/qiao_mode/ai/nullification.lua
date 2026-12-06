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
  local value = -result.balance
  local hp = target.hp - math.max(0, result.direct - target.shield) - result.directHpLoss
  if result.direct > 0 and hp == 1 and target.hp > 1 then
    value = value + 2 * Diplomacy.sideValue(ai, target)
  end
  return value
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
  local responseCost = math.min(math.abs(value), count * Income.unknown(ai, target))
    * Diplomacy.sideValue(ai, target)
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
    local gear = equips * (4 - Income.equipmentLossDraw(ai, target)) * Diplomacy.sideValue(ai, target)
    if effect.use and Adaptation.hasEffect(effect.use, "execute_both") then
      local amount = Damage.cardAmount(card, effect, source)
      local damage = Damage.assess(ai, target, amount, Damage.cardNature(card, effect),
        { source = source, card = card, ignoreTargetArmor = true })
      return gear + damageThreat(ai, damage, target)
    end
    return Diplomacy.sideValue(ai, target) < 0 and math.max(value, gear) or math.min(value, gear)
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
  local side = Diplomacy.sideValue(ai, target)
  local caster = Diplomacy.sideValue(ai, source)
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
    return uncertain(0.75, side * (2 + math.min(hand, 6) + 1.5 * draw)) * Delayed.phaseWeight(ai, target)
  elseif name == "supply_shortage" then
    return side * Income.blockDraw(ai, target)
  elseif Removal.isCard(card) or name == "dismantlement" or name == "snatch" then
    local obtains = name == "snatch" or card.name == "qiao__chasing_near" and source and source:distanceTo(target) == 1
    local loss = Removal.maxLoss(ai, target, obtains)
    return loss and (side * loss - (obtains and source and caster * Income.unknown(ai, source) or 0)) or 0
  elseif name == "collateral" then
    local victim = effect:getSubTos(target)[1]
    local weapon = #target:getEquipments(Card.SubtypeWeapon) > 0 and 4.5 or 0
    local transfer = weapon * (side - caster)
    if not victim then return transfer end
    local slash = Fk:cloneCard("qiao__slash")
    local projected = Damage.assess(ai, victim, 1, fk.NormalDamage, { source = target, card = slash })
    return math.max(transfer, damageThreat(ai, projected, victim))
  elseif card.is_damage_card then
    return directDamage(ai, effect, defenseCost, uncertain)
  elseif name == "god_salvation" then
    return -side * Health.recovery(ai, target, 1)
  elseif name == "befriend_attacking" then
    local onlyTarget = #(effect.tos or {}) <= 1
    return -side * Income.drawValue(ai, target, 1)
      - (onlyTarget and source and caster * Income.drawValue(ai, source, 3) or 0)
  elseif name == "alliance_feast" then
    local value = target == source
      and math.max(draw, Health.recovery(ai, target, 1)) * math.max(0, #(effect.tos or {}) - 1) or draw
    return -side * value
  elseif name == "iron_chain" or name == "fight_together" then
    if target.chained and name == "fight_together" then return -side * draw end
    return side * (target.chained and -1 or 1) * (2 + (target.hp <= 1 and 2 or 0))
  elseif name == "await_exhausted" or name == "amazing_grace" then
    return -side * Income.drawValue(ai, target, 1)
  elseif name == "threaten_emperor" then
    return hand > 0 and -side * (Income.drawPhaseCount(ai, target) * draw + 2) or 0
  elseif card.name == "qiao__lure_tiger" then
    return side * (target == ai.room.current and 6 or 3)
  elseif card.name == "qiao__danggu_zhihuo" then
    return side * ((target.general ~= "anjiang" or target.deputyGeneral ~= "anjiang") and 5 or 3)
  elseif card.name == "qiao__luanwu_chaos" then
    return hand > 0 and side * Removal.handLoss(ai, target) or 0
  elseif card.name == "qiao__command_world" then
    local healthLead = 0
    for _, other in ipairs(ai.room:getPresentPlayers()) do
      if ai:isEnemy(other) and other.hp < target.hp then healthLead = healthLead + 1 end
    end
    return side * math.min(10, 2.5 * healthLead)
  elseif card.name == "qiao__restore_heartland" then
    local boosted = Factions.useConfirmed(effect.extra_data) and Factions.isConfirmedKingdom(source, "shu")
    return -side * (boosted and 2 or 1) * draw
  elseif card.name == "qiao__sihai_guiping" then
    return -side * 2 * draw
  end
  return -side * (drawCount[card.name] or 0) * draw
end

function M.threat(ai, effect, defenseCost)
  local sign = 1
  while effect and effect.card and effect.card.trueName == "nullification" do
    sign = -sign
    effect = effect.responseToEvent
  end
  if not effect then return 0 end
  local function uncertain(chance, success, failure)
    -- Risk applies to the signed payoff of declining, including on a counter.
    return -sign * Personality.binaryValue(ai, chance, -sign * success, -sign * (failure or 0))
  end
  return sign * effectThreat(ai, effect, defenseCost, uncertain)
end

-- National Nullification can also cancel the remaining targets of the same
-- faction. Counter-Nullifications target a card and get no such choice.
function M.followingFactionThreat(ai, effect)
  if not effect or not effect.to or not Diplomacy.knownKingdom(effect.to.kingdom) then return 0 end
  local following, value = false, 0
  for _, target in ipairs(effect.tos or {}) do
    if following and Heg.compareKingdomWith(effect.to, target)
      and not table.contains(effect.use and effect.use.nullifiedTargets or {}, target) then
      local use = effect.use or effect
      local nextEffect = CardEffectData:new{
        from = use.from, card = use.card, to = target, tos = use.tos, subTos = use.subTos,
        use = effect.use, extra_data = use.extra_data, additionalDamage = use.additionalDamage,
      }
      value = value + M.threat(ai, nextEffect)
    end
    if target == effect.to then following = true end
  end
  return value
end

return M
