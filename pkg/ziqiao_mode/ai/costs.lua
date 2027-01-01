local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Slash = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_supply"
local SkillEffects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local Heg = require "packages.hegemony.util"
local WonderMap = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.wonder_map"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local CardOptions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_options"

local M = {}

local adaptationPoints = {
  execute_both = 2,
  discard_target_equip = 2, disresponsive = 1, add_target = 1,
  remove_target = 1, obtain_response_card = 1, ignore_times = 1,
}

M.effectable = SkillEffects.effectable

function M.zhaxiangTrade(player)
  return player.hp >= 3 and M.effectable(player, "ziqiao__skill_wu004_2")
end

local function copies(ai, card, wholeHand)
  local selected = not wholeHand and ai.handler and (ai.command == "AskForUseActiveSkill" or ai.command == "PlayCard")
    and ai:getSelectedCards() or {}
  return CardOptions.copies(ai, card.trueName, selected)
end

local function slashValue(ai, card, count)
  if count <= 1 then return 4 end
  local capacity = Slash.cardCapacity(ai, card)
  return capacity and capacity > 1 and 3.5 or 2
end

local function jinkValue(ai, count)
  return Health.baseUnit(ai) * (count > 1 and 0.5 or 1)
end

local function baseValue(ai, card, owner, excludedPeachTarget, wholeHand)
  if card.trueName == "peach" then
    if not BattleRoyal.inBattleRoyal(ai.room, ai.player) then
      return owner == ai.player and Health.peachValue(ai, card, excludedPeachTarget) or Health.recoveryUnit(ai, owner)
    end
    local slash, jink = Fk:cloneCard("ziqiao__slash"), Fk:cloneCard("ziqiao__jink")
    local attack = Health.damage(ai, slashValue(ai, slash, copies(ai, slash, wholeHand) + 1) / Health.pointsPerHp)
    local defense = jinkValue(ai, copies(ai, jink, wholeHand) + 1) + Personality.cardBonus(ai, jink)
    return math.max(attack, defense)
  end
  if card.trueName == "god_salvation" then return Health.recoveryUnit(ai) * 0.5 end
  if card.trueName == "nullification" then return 7 end
  if card.trueName == "analeptic" then
    return math.max(Health.damage(ai, 1), Health.recoveryUnit(ai)) * 5 / 6
  end
  if card.trueName == "threaten_emperor" then return Heg.isBigKingdomPlayer(ai.player) and 8.5 or 3 end
  if card.trueName == "indulgence" then return Heg.isBigKingdomPlayer(ai.player) and 7 or 6 end
  if card.trueName == "burning_camps" then
    local nextPlayer = ai.player:getNextAlive()
    if not ai:isEnemy(nextPlayer) then return 1.5 end
    local formation = Heg.getFormationRelation(nextPlayer)
    local enemies = #table.filter(formation, function(player) return ai:isEnemy(player) end)
    return 4.5 + math.min(2.5, enemies)
  end
  if card.trueName == "jink" then return jinkValue(ai, copies(ai, card, wholeHand)) end
  if card.trueName == "slash" then return slashValue(ai, card, copies(ai, card, wholeHand)) end
  if card.type == Card.TypeEquip then
    return ai.player:hasEmptyEquipSlot(card.sub_type) and 4 or 1
  end
  if card.name == "ziqiao__foresight" or card.name == "ziqiao__strengthen_state" then return 6 end
  if card.name == "ziqiao__lightning" or card.name == "ziqiao__lure_tiger" then return 1 end
  return 3
end

-- Value a known card for its recipient without looking at that character's
-- undisclosed cards. Only the acting robot can count its own duplicates.
function M.gainValue(ai, player, card)
  if player:isHandAreaSealed() then return 0 end
  if WonderMap.matches(card) then return WonderMap.acquisitionValue(ai, player) end
  if card.type == Card.TypeEquip then return player:hasEmptyEquipSlot(card.sub_type) and 3.5 or 1 end
  if card.trueName == "peach" then
    if player == ai.player and not BattleRoyal.inBattleRoyal(ai.room, player) then return Health.peachValue(ai, card) end
    if BattleRoyal.inBattleRoyal(ai.room, player) then return Health.baseUnit(ai) * 0.8 end
    return math.max(Health.recoveryUnit(ai, player), Health.recovery(ai, player, 1))
  end
  if card.trueName == "jink" then
    return jinkValue(ai, player == ai.player and copies(ai, card) + 1 or 1)
  end
  if card.trueName == "slash" then
    return player == ai.player and slashValue(ai, card, copies(ai, card) + 1) or 4
  end
  if card.trueName == "nullification" then return 7 end
  if card.name == "ziqiao__foresight" or card.name == "ziqiao__strengthen_state" then
    return 2 * Income.unknown(ai, player)
  end
  if card.name == "ziqiao__lightning" or card.name == "ziqiao__lure_tiger" then return 1 end
  return Income.unknown(ai, player)
end

local function adaptationBonus(ai, card)
  local player, room = ai.player, ai.room
  local bonus = 0
  for _, entry in ipairs((card.extra_data or {}).ziqiao_adaptation or {}) do
    local condition = entry.condition
    local satisfied
    if condition == "kongchao" then
      satisfied = player:getHandcardNum() == 1
    elseif condition == "fujia" and entry.effect ~= "ignore_times" then
      local remaining = player:getHandcardNum() - 1
      satisfied = table.every(room:getPresentPlayers(), function(other)
        return other == player or remaining >= other:getHandcardNum()
      end)
    else
      satisfied = Adaptation.conditionSatisfied(room, player, condition)
    end
    if satisfied then
      local effect = entry.effect
      local points = (effect == "damage" or effect == "thunder_damage") and Health.damage(ai, 1 / 3)
        or (effect == "draw" and Income.unknown(ai, player) or adaptationPoints[effect]) or 0
      bonus = bonus + points
    end
  end
  return math.min(bonus, 3)
end

-- A card's usual use score and its holding score are different scales. When a
-- card is actually spent, only a fixed share of its use basis is a real loss;
-- explicit skill, adaptation and personality adjustments stay additive.
M.holdRatio = 0.5
M.equippedBase = 6

-- Cards over the current hand limit are likely to be discarded, so all cards
-- this robot holds share a smaller holding value. One extra card is 80%, two
-- are 2/3 and four are 50%; no excess leaves the value unchanged.
M.handOverflowStep = 0.25

function M.handOverflowFactor(ai)
  -- SmartAI starts a new memory for each reply. Selecting candidates within
  -- that reply does not move real cards or change the player's hand limit.
  local memory = ai.handler and ai.mem
  if memory and memory.handOverflowFactor then return memory.handOverflowFactor end
  local excess = math.max(0, ai.player:getHandcardNum() - ai.player:getMaxCards())
  local factor = 1 / (1 + M.handOverflowStep * excess)
  if memory then memory.handOverflowFactor = factor end
  return factor
end

local function evaluate(ai, id, usedAs, excludedPeachTarget, ratio, mode)
  local wholeHand = mode == "play"
  local card, player = Fk:getCardById(id), ai.player
  local area = ai.room:getCardArea(id)
  local owner = ai.room:getCardOwner(id)
  local bonus = (not owner or owner == player) and Personality.cardBonus(ai, card) or 0
  local handFactor = not mode and owner == player and area == Card.PlayerHand and M.handOverflowFactor(ai) or 1
  local equip = area == Card.PlayerEquip and owner and owner:getVirtualEquip(id)
  if WonderMap.matches(equip or card) then
    if area == Card.PlayerEquip and owner then
      return WonderMap.equippedValue(ai, owner) + bonus
    elseif not owner or owner == player then
      return (WonderMap.acquisitionValue(ai, player) + bonus) * handFactor
    end
  end
  local function useBase(card, owner)
    local value = baseValue(ai, card, owner, excludedPeachTarget, wholeHand)
    if card.is_damage_card then value = Health.damage(ai, value / Health.pointsPerHp) end
    return ratio * value
  end
  if area == Card.PlayerEquip then return M.equippedBase + bonus end
  local result = useBase(card, owner) + bonus
  if owner and owner ~= player then return result end
  if card.type == Card.TypeEquip then
    if M.effectable(player, "ziqiao__skill_wu008_2") then result = result + 1.5 end
    if M.effectable(player, "ziqiao__skill_wu015a_2") then result = result + 1 end
  elseif card.type == Card.TypeTrick and not card:isConverted() and not card:isRuleVirtual()
    and M.effectable(player, "ziqiao__skill_shu007_1") then
    result = result + 1.5
  end
  if card.number >= 9 and table.find(SkillEffects.pindian, function(skill) return M.effectable(player, skill) end) then
    result = result + 0.25 * (card.number - 8)
  end
  if owner == player and area == Card.PlayerHand then result = result + adaptationBonus(ai, card) end
  if owner == player and area == Card.PlayerHand then
    local options = CardOptions.forAI(ai)[id]
    if options then
      local best = options[card.trueName] == card and result or nil
      local count = best and 1 or 0
      for _, converted in pairs(options) do
        if converted ~= card and converted.trueName ~= usedAs then
          count = count + 1
          local value = useBase(converted, owner) + Personality.cardBonus(ai, converted)
          if not best or value > best then best = value end
        end
      end
      if best then return (best + (count > 1 and 0.5 or 0)) * handFactor end
      if usedAs and options[usedAs] then return 0 end
    end
  end
  return result * handFactor
end

function M.value(ai, id, usedAs, excludedPeachTarget)
  return evaluate(ai, id, usedAs, excludedPeachTarget, 1)
end

-- General holding value used when a real card is spent. It keeps the same
-- additive skill and personality corrections, but only a share of the usual
-- use basis is charged.
function M.holdValue(ai, id, usedAs, excludedPeachTarget)
  return evaluate(ai, id, usedAs, excludedPeachTarget, M.holdRatio)
end

-- Replacing a hand card keeps the excess hand size. Price the material on
-- the same scale as the incoming draw, including its other available uses.
function M.replacementValue(ai, id, usedAs)
  return evaluate(ai, id, usedAs, nil, 1, "replace")
end

-- Compare ending play now with spending a set of materials. Only cards that
-- count against the limit can save a discard. A protected card still counts.
local function discardPlan(ai)
  local player, room = ai.player, ai.room
  local plan = { counted = {}, choices = {}, excess = 0 }
  local limit = player:getMaxCards()
  if player:getHandcardNum() <= limit then return plan end
  local current = room.logic:getCurrentEvent()
  if current and current:findParent(GameEvent.Turn, true) and not player:canSkip(Player.Discard) then
    return plan
  end
  local count = 0
  for _, id in ipairs(player:getCardIds("h")) do
    local card = Fk:getCardById(id)
    if table.every(room.status_skills[MaxCardsSkill] or Util.DummyTable, function(skill)
      return not skill:excludeFrom(player, card)
    end) then
      count = count + 1
      plan.counted[id] = true
      if not player:prohibitDiscard(id) then
        local value = evaluate(ai, id, nil, nil, 1, "play")
        table.insert(plan.choices, { id = id, value = value })
      end
    end
  end
  plan.excess = math.max(0, count - limit)
  table.sort(plan.choices, function(a, b) return a.value == b.value and a.id < b.id or a.value < b.value end)
  return plan
end

local function discardLoss(ai, plan, spent, holding)
  local remaining, loss = plan.excess, 0
  for id in pairs(spent) do
    if plan.counted[id] then remaining = remaining - 1 end
  end
  for _, item in ipairs(plan.choices) do
    if remaining <= 0 then break end
    if not spent[item.id] then
      remaining = remaining - 1
      if holding and not item.hold then item.hold = evaluate(ai, item.id, nil, nil, M.holdRatio, "play") end
      loss = loss + (holding and item.hold or item.value)
    end
  end
  return loss
end

-- PlayCard only. Do not give a second material the same saved discard or
-- reduce the price of a response, a card exchange or an equipped card.
function M.playCost(ai, ids, usedAs, holding)
  local price = holding and M.holdValue or M.value
  local active = ai.command == "PlayCard" and ai.room.current == ai.player and ai.player.phase == Player.Play
  local total, hand, spent = 0, 0, {}
  for _, id in ipairs(ids) do
    if active and ai.room:getCardOwner(id) == ai.player and ai.room:getCardArea(id) == Card.PlayerHand then
      spent[id] = true
      hand = hand + evaluate(ai, id, usedAs, nil, holding and M.holdRatio or 1, "play")
    else
      total = total + price(ai, id, usedAs)
    end
  end
  if not next(spent) then return total end
  local memory = ai.handler and ai.mem
  local plan = memory and memory.discardPlan or discardPlan(ai)
  if memory then memory.discardPlan = plan end
  local saved = discardLoss(ai, plan, {}, holding) - discardLoss(ai, plan, spent, holding)
  return total + math.max(0, hand - math.max(0, saved))
end

-- The equipment leaves the hand on both lines. Measure only the additional
-- loss of its mandatory payment, including a possible equipment-loss draw.
function M.entryDiscardCost(ai, card, candidates)
  if not candidates or #candidates == 0 then return end
  local before = M.playCost(ai, { card.id })
  local best = math.huge
  for _, id in ipairs(candidates) do
    local price = M.playCost(ai, { card.id, id }) - before
    if ai.room:getCardArea(id) == Card.PlayerEquip then
      price = price - Income.equipmentLossDraw(ai, ai.player)
    end
    best = math.min(best, price)
  end
  return best
end

function M.cheapest(ai, accepts, usedAs, price)
  price = price or M.value
  local best, bestValue
  for _, id in ipairs(ai:getEnabledCards()) do
    if not accepts or accepts(id) then
      local value = price(ai, id, usedAs)
      if not bestValue or value < bestValue or (value == bestValue and id < best) then
        best, bestValue = id, value
      end
    end
  end
  return best, bestValue
end

function M.select(ai, count, budget, accepts, usedAs, price)
  for _ = 1, count do
    local best, bestValue = M.cheapest(ai, accepts, usedAs, price)
    if not best or (budget and bestValue > budget) then return false end
    if budget then budget = budget - bestValue end
    ai:selectCard(best, true)
  end
  return true
end

-- Reprice the selected set after every native selection. Among equally
-- affordable sets spend the lower-value material first.
function M.selectForPlay(ai, count, budget, usedAs)
  if ai.command ~= "PlayCard" then
    if M.select(ai, count, budget, nil, usedAs) then
      return true, M.playCost(ai, ai:getSelectedCards(), usedAs)
    end
    return false
  end
  local cost
  for _ = 1, count do
    local selected, best, keep = ai:getSelectedCards()
    cost = nil
    for _, id in ipairs(ai:getEnabledCards()) do
      local loss = M.playCost(ai, table.connect(selected, { id }), usedAs)
      local value = M.replacementValue(ai, id, usedAs)
      if not cost or loss < cost or (loss == cost and (value < keep or (value == keep and id < best))) then
        best, cost, keep = id, loss, value
      end
    end
    if not best or (budget and cost > budget) then return false end
    ai:selectCard(best, true)
  end
  return true, cost
end

-- Only a genuine discard gets Xiaoji credit. Transfers, view-as materials
-- and recasts still use the normal value. Credit one equipment per selection.
function M.discard(ai, count, budget, replacement, priceCard)
  local player, room = ai.player, ai.room
  local function equipped(id) return room:getCardArea(id) == Card.PlayerEquip end
  local equipmentDraw = Income.equipmentLossDraw(ai, player)
  local active = equipmentDraw > 0
  local materialValue = priceCard or (replacement and M.replacementValue or M.value)
  local total = 0
  for _ = 1, count do
    local best, price
    local limit = budget
    if active and not table.find(ai:getSelectedCards(), equipped) then
      best, price = M.cheapest(ai, function(id) return not equipped(id) end, nil, materialValue)
      local gear, gearPrice = M.cheapest(ai, equipped, nil, materialValue)
      if gear then
        gearPrice = math.max(math.min(0, gearPrice), gearPrice - equipmentDraw)
        -- For a replacement effect such as Zhiheng, the fallback is the
        -- ordinary hand card it would replace or the value of a new draw.
        local breakEven = price or (replacement and Income.unknown(ai, player) or math.huge)
        local equipmentLimit = budget and budget + (replacement and 1 or 0)
        if gearPrice < breakEven and (not equipmentLimit or gearPrice <= equipmentLimit) then
          best, price, limit = gear, gearPrice, equipmentLimit
        end
      end
    elseif active and replacement then
      best, price = M.cheapest(ai, function(id) return not equipped(id) end, nil, materialValue)
    else
      best, price = M.cheapest(ai, nil, nil, materialValue)
    end
    if not best or (limit and price > limit) then return false end
    if budget then budget = budget - price end
    total = total + price
    ai:selectCard(best, true)
  end
  return true, total
end

return M
