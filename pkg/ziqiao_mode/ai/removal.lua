local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local SkillEffects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local WonderMap = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.wonder_map"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"

local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"

local Heg = require "packages.hegemony.util"

local M = {}

local removal = { ziqiao__dismantlement = true, ziqiao__snatch = true, ziqiao__chasing_near = true }

function M.isCard(card)
  return removal[card.name]
end

local function offensiveTarget(ai, target)
  return ai:isEnemy(target) or Diplomacy.canAttack(ai, target)
end

local function lossValue(ai, target, value)
  return offensiveTarget(ai, target) and value * (1 + Personality.resourcePressure(ai)) or value
end

function M.handLoss(ai, target, size)
  size = size or target:getHandcardNum()
  if size <= 0 then return 0 end
  return lossValue(ai, target,
    Income.unknown(ai, target) + 1.5 / size - Income.handChange(ai, target, -1, size))
end

function M.handPressure(ai, target)
  local loss = M.handLoss(ai, target)
  if loss > 0 then
    local gain = Income.unknown(ai, ai.player)
    local rank = ai:hostileScore(target, loss + gain)
    if rank then return rank, gain - ai:attitude(target) * loss end
  end
end

local function hasRetrialMaterial(player, material)
  if not player:isKongcheng() then return true end
  if material == "hand_or_equip" then return #player:getCardIds("e") > 0 end
  if material == "black_hand_or_equip" then
    return table.find(player:getCardIds("e"), function(id)
      return Fk:getCardById(id).color == Card.Black
    end) ~= nil
  end
  return false
end

local function enemyRetrial(ai)
  return table.find(ai.room:getPresentPlayers(), function(player)
    if not ai:isEnemy(player) then return false end
    for name, material in pairs(SkillEffects.retrial) do
      if Cost.effectable(player, name) and hasRetrialMaterial(player, material) then
        return true
      end
    end
    return false
  end)
end

function M.judgeValue(ai, owner, card, forOwner)
  local name = card.trueName
  local ally = ai:isFriend(owner)
  if (ally or forOwner) and (name == "indulgence" or name == "supply_shortage") then
    return name == "indulgence" and 8 * Delayed.phaseWeight(ai, owner) or Income.blockDraw(ai, owner)
  end
  if name == "lightning" then
    if Delayed.hasJuxian(ai, owner) then
      if ally then
        local outcome = Damage.assess(ai, owner, 3, fk.ThunderDamage, { card = card })
        local harm = math.max(0, -outcome.balance)
        return Personality.binaryValue(ai, 8 / 52, harm) * Delayed.lightningWeight(ai, owner)
      end
      return
    end
    if (ally or ai:isEnemy(owner)) and enemyRetrial(ai) then
      return forOwner and not ally and -7.5 or 7.5
    end
  end
end

local function equipmentLoss(ai, target, card, id)
  if WonderMap.matches(card) then return WonderMap.equippedValue(ai, target) end
  local score = card.sub_type == Card.SubtypeArmor and 7
    or card.sub_type == Card.SubtypeDefensiveRide and 5.5
    or card.sub_type == Card.SubtypeWeapon and 4.5 or 3.5
  local rebound = Income.equipmentLossDraw(ai, target)
  if offensiveTarget(ai, target) then rebound = Personality.skillValue(ai, rebound, true) end
  return score - rebound + Protection.equipmentLoss(ai, target, id)
end

M.equipmentLoss = equipmentLoss

function M.discardLoss(ai, target, count, excluded)
  local handCosts, equipCosts = {}, {}
  local unknown = Income.unknown(ai, target)
  local hand = target:getHandcardNum()
  for _, id in ipairs(target:getCardIds("h")) do
    if id ~= excluded then
      if target ~= ai.player and not ai.player:cardVisible(id, nil, true) then
        table.insert(handCosts, unknown)
      elseif not target:prohibitDiscard(id) then
        local value = target == ai.player and Cost.value(ai, id) or Cost.gainValue(ai, target, Fk:getCardById(id))
        table.insert(handCosts, value)
      end
    else hand = hand - 1 end
  end
  for _, id in ipairs(target:getCardIds("e")) do
    if id ~= excluded and not target:prohibitDiscard(id) then
      table.insert(equipCosts, equipmentLoss(ai, target, target:getVirtualEquip(id) or Fk:getCardById(id), id))
    end
  end
  local function accumulate(costs)
    table.sort(costs)
    costs[0] = 0
    for i = 1, math.min(count, #costs) do costs[i] = costs[i] + costs[i - 1] end
  end
  accumulate(handCosts)
  accumulate(equipCosts)
  count = math.min(count, #handCosts + #equipCosts)
  local value = math.huge
  for n = math.max(0, count - #equipCosts), math.min(count, #handCosts) do
    value = math.min(value, handCosts[n] + equipCosts[count - n] - Income.handChange(ai, target, -n, hand))
  end
  return value
end

function M.maxLoss(ai, target, obtains, chooser)
  local cooperative = chooser and Heg.compareKingdomWith(chooser, target)
  local best = cooperative and math.min or math.max
  local loss
  local function offer(value)
    loss = loss and best(loss, value) or value
  end
  for _, id in ipairs(target:getCardIds("h")) do
    if (target == ai.player or ai.player:cardVisible(id, nil, true))
      and (not chooser or chooser:cardVisible(id, nil, true)) then
      if obtains or not target:prohibitDiscard(id) then
        offer(lossValue(ai, target, Cost.gainValue(ai, target, Fk:getCardById(id)) - Income.handChange(ai, target, -1)))
      end
    else
      offer(M.handLoss(ai, target))
    end
  end
  for _, id in ipairs(target:getCardIds("e")) do
    if obtains or not target:prohibitDiscard(id) then
      offer(lossValue(ai, target, equipmentLoss(ai, target, target:getVirtualEquip(id) or Fk:getCardById(id), id)))
    end
  end
  -- Only trick removal can reach the judgment area. Removing a harmful
  -- delay is a gain to its owner, even when it is the only legal card.
  if chooser then
    for _, id in ipairs(target:getCardIds("j")) do
      if obtains or not target:prohibitDiscard(id) then
        local card = target:getVirtualEquip(id) or Fk:getCardById(id)
        offer(-(M.judgeValue(ai, target, card, true) or 0))
      end
    end
  end
  return loss
end

function M.iceCard(ai, target, skipped)
  local enemy = offensiveTarget(ai, target)
  if not enemy and not ai:isFriend(target) then return end
  local best, value
  local function offer(id, loss)
    local gain = enemy and loss or -loss
    if not value or gain > value or (gain == value and id < best) then best, value = id, gain end
  end
  local hand = target:getHandcardNum() - (skipped == -1 and 1 or 0)
  if hand > 0 then offer(-1, M.handLoss(ai, target, hand)) end
  for _, id in ipairs(target:getCardIds("e")) do
    if id ~= skipped and not target:prohibitDiscard(id) then
      local card = target:getVirtualEquip(id) or Fk:getCardById(id)
      local loss = equipmentLoss(ai, target, card, id)
      if card.name == "ziqiao__peace_spell" then
        loss = loss - 2 * Income.unknown(ai, target)
        if target.hp > 1 then loss = loss + Health.damage(ai, 1) end
      end
      offer(id, loss)
    end
  end
  return best, value
end

function M.iceValue(ai, target)
  local first, value = M.iceCard(ai, target)
  if not first then return end
  local _, nextValue = M.iceCard(ai, target, first)
  return value + (nextValue or 0)
end

function M.pick(ai, target, areas, obtains, refundSpade, skipped, valued)
  local friend, enemy = ai:isFriend(target), offensiveTarget(ai, target)
  if not friend and not enemy then return end
  local offered, visibility
  if type(areas) == "table" then
    offered, visibility = {}, areas.visible_data or {}
    for _, group in ipairs(areas.card_data or {}) do table.insertTable(offered, group[2]) end
    areas = "hej"
  end
  local function available(id) return id ~= skipped and (not offered or table.contains(offered, id)) end
  local best, value, bestLoss, bestGain, bestScore
  local function offer(id, loss, gain, raw)
    local combined = raw
    if combined == nil then combined = (loss or 0) + (gain or 0) end
    local score = combined
    if valued and enemy then score = ai:hostileScore(target, combined) end
    if (id == -1 or available(id)) and score
      and (not best or score > bestScore or (score == bestScore and id < best)) then
      best, value, bestLoss, bestGain, bestScore = id, combined, loss or 0, gain or 0, score
    end
  end
  local hidden = {}
  if enemy and areas:find("h", 1, true) and not target:isKongcheng() then
    local hand = target:getCardIds("h")
    for _, id in ipairs(offered or hand) do
      if id ~= skipped and (not offered or table.contains(hand, id)) and (obtains or not target:prohibitDiscard(id)) then
        local known = offered and visibility[tostring(id)] ~= false
          or not offered and ai.player:cardVisible(id, nil, true)
        if known then
          local card = Fk:getCardById(id)
          local refund = refundSpade and card.suit == Card.Spade and Income.unknown(ai, target) or 0
          local handCount = #hand - (table.contains(hand, skipped) and 1 or 0)
          local loss = lossValue(ai, target, Cost.gainValue(ai, target, card) - refund
            - Income.handChange(ai, target, -1, handCount))
          local gain = obtains and Income.received(ai, ai.player, Cost.gainValue(ai, ai.player, card), 1) or 0
          offer(id, loss, gain)
        else
          table.insert(hidden, id)
        end
      end
    end
    if #hidden > 0 then
      local gain = obtains and Income.drawValue(ai, ai.player, 1) or 0
      local refund = refundSpade and Personality.expectedValue(ai, 0.25 * Income.unknown(ai, target)) or 0
      local handCount = #hand - (table.contains(hand, skipped) and 1 or 0)
      offer(-1, M.handLoss(ai, target, handCount) - refund, gain)
    end
  end
  if areas:find("e", 1, true) then
    for _, id in ipairs(target:getCardIds("e")) do
      if obtains or not target:prohibitDiscard(id) then
        local card = target:getVirtualEquip(id) or Fk:getCardById(id)
        if WonderMap.matches(card) then
          local loss = lossValue(ai, target, equipmentLoss(ai, target, card, id))
          local gain = obtains and WonderMap.acquisitionValue(ai, ai.player) or 0
          if enemy then
            if refundSpade and card.suit == Card.Spade then loss = loss - Income.unknown(ai, target) end
            if loss + gain > 0 then offer(id, loss, gain) end
          else
            local score = -loss + gain
            if refundSpade and card.suit == Card.Spade then score = score - Income.unknown(ai, target) end
            if score > 0 then offer(id, nil, nil, score) end
          end
        elseif enemy then
          local score = equipmentLoss(ai, target, card, id)
          if refundSpade and card.suit == Card.Spade then score = score - Income.unknown(ai, target) end
          offer(id, lossValue(ai, target, score), obtains and Cost.gainValue(ai, ai.player, card) or 0)
        end
      end
    end
  end
  if areas:find("j", 1, true) then
    for _, id in ipairs(target:getCardIds("j")) do
      local card = target:getVirtualEquip(id) or Fk:getCardById(id)
      if obtains or not target:prohibitDiscard(id) then
        local score = M.judgeValue(ai, target, card)
        if score then
          if enemy then offer(id, score, 0) else offer(id, nil, nil, score) end
        end
      end
    end
  end
  local outcome = best and {
    value = value, loss = bestLoss or 0, gain = bestGain or 0, score = bestScore,
  }
  return best, value, hidden, outcome
end

function M.choose(ai, target, areas, obtains, refundSpade, valued)
  local id, _, hidden = M.pick(ai, target, areas, obtains, refundSpade, nil, valued)
  if id == -1 and (type(areas) == "table" or #hidden ~= target:getHandcardNum()) then
    return ai.room:tableRandomPick(hidden)
  end
  return id
end

function M.loot(ai, target, areas)
  return M.choose(ai, target, areas, true, nil, true)
end

function M.lootPair(ai, target, areas)
  local first, firstValue, hidden, firstOutcome = M.pick(ai, target, areas, true, nil, nil, true)
  if first == -1 then first = ai.room:tableRandomPick(hidden) end
  if not first then return end
  local second, secondValue, remaining, secondOutcome = M.pick(ai, target, areas, true, nil, first, true)
  if second == -1 then second = ai.room:tableRandomPick(remaining) end
  if not second then return end
  local outcome = {
    value = (firstOutcome and firstOutcome.value or 0) + (secondOutcome and secondOutcome.value or 0),
    loss = (firstOutcome and firstOutcome.loss or 0) + (secondOutcome and secondOutcome.loss or 0),
    gain = (firstOutcome and firstOutcome.gain or 0) + (secondOutcome and secondOutcome.gain or 0),
  }
  return { first, second }, firstValue + secondValue, outcome
end

function M.chooseJudge(ai, groups)
  local best, value
  for _, group in ipairs(groups) do
    for _, id in ipairs(group[2]) do
      local owner = ai.room:getCardOwner(id)
      local score = owner and M.judgeValue(ai, owner, owner:getVirtualEquip(id) or Fk:getCardById(id))
      if score and (not value or score > value) then best, value = id, score end
    end
  end
  return best and { best } or {}
end

local function effectOutcome(ai, card, target, valued)
  local obtains = card.name == "ziqiao__snatch"
    or (card.name == "ziqiao__chasing_near" and ai.player:distanceTo(target) == 1)
  local _, _, _, outcome = M.pick(ai, target, "hej", obtains, nil, nil, valued)
  return outcome
end

function M.valuedOption(ai, target, areas, obtains, refundSpade)
  local _, _, _, outcome = M.pick(ai, target, areas, obtains, refundSpade, nil, true)
  return outcome
end

function M.optionScore(ai, target, areas, obtains, refundSpade)
  local outcome = M.valuedOption(ai, target, areas, obtains, refundSpade)
  return outcome and outcome.score
end

-- Raw payoff for callers that still have costs or other effects to include.
function M.effectValue(ai, card, target)
  local outcome = effectOutcome(ai, card, target, false)
  return outcome and outcome.value
end

-- Rank the entire removal once, including any card the actor receives.
function M.effectScore(ai, card, target)
  local outcome = effectOutcome(ai, card, target, true)
  return outcome and outcome.score
end

return M
