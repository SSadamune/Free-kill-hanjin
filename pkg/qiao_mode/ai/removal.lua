local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local SkillEffects = require "packages.qiao.pkg.qiao_mode.ai.skill_effects"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local WonderMap = require "packages.qiao.pkg.qiao_mode.ai.wonder_map"

local M = {}

local removal = { qiao__dismantlement = true, qiao__snatch = true, qiao__chasing_near = true }

function M.isCard(card)
  return removal[card.name]
end

function M.handPressure(ai, target)
  local size = target:getHandcardNum()
  if size > 0 then return ai:hostileScore(target, 10 / size) end
end

local function enemyRetrial(ai)
  return table.find(ai.room:getPresentPlayers(), function(player)
    if not ai:isEnemy(player) then return false end
    for name, material in pairs(SkillEffects.retrial) do
      if Cost.effectable(player, name) and (not player:isKongcheng() or (material == "black_hand_or_equip"
        and table.find(player:getCardIds("e"), function(id) return Fk:getCardById(id).color == Card.Black end))) then
        return true
      end
    end
    return false
  end)
end

function M.judgeValue(ai, owner, card)
  local name = card.trueName
  local ally = ai:isFriend(owner)
  if ally and (name == "indulgence" or name == "supply_shortage") then
    return name == "indulgence" and 8 or 7
  end
  if name == "lightning" and (ally or ai:isEnemy(owner)) and enemyRetrial(ai) then return 7.5 end
end

local function equipmentLoss(target, card)
  if WonderMap.matches(card) then return WonderMap.equippedValue(target) end
  local score = card.sub_type == Card.SubtypeArmor and 7
    or card.sub_type == Card.SubtypeDefensiveRide and 5.5
    or card.sub_type == Card.SubtypeWeapon and 4.5 or 3.5
  return score - (Cost.effectable(target, "qiao__skill_wu008_2") and 1.5 or 0)
end

function M.iceCard(ai, target, skipped)
  local enemy = ai:isEnemy(target)
  if not enemy and not ai:isFriend(target) then return end
  local best, value
  local function offer(id, loss)
    local gain = enemy and loss or -loss
    if not value or gain > value or (gain == value and id < best) then best, value = id, gain end
  end
  local hand = target:getHandcardNum() - (skipped == -1 and 1 or 0)
  if hand > 0 then offer(-1, 3 + 1.5 / hand) end
  for _, id in ipairs(target:getCardIds("e")) do
    if id ~= skipped and not target:prohibitDiscard(id) then
      local card = target:getVirtualEquip(id) or Fk:getCardById(id)
      local loss = equipmentLoss(target, card)
      if card.name == "qiao__peace_spell" then
        if not target:isHandAreaSealed() then loss = loss - 6 end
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

function M.pick(ai, target, areas, obtains, refundSpade)
  local friend, enemy = ai:isFriend(target), ai:isEnemy(target)
  if not friend and not enemy then return end
  local best, value
  local function offer(id, score)
    if score and (not best or score > value or (score == value and id < best)) then best, value = id, score end
  end
  if enemy and areas:find("h", 1, true) and not target:isKongcheng() then
    offer(-1, (obtains and 2 or 0) + 3 + 1.5 / target:getHandcardNum() - (refundSpade and 0.5 or 0))
  end
  if areas:find("e", 1, true) then
    for _, id in ipairs(target:getCardIds("e")) do
      if obtains or not target:prohibitDiscard(id) then
        local card = target:getVirtualEquip(id) or Fk:getCardById(id)
        if WonderMap.matches(card) then
          local loss = equipmentLoss(target, card)
          local score = (enemy and loss or -loss) + (obtains and WonderMap.acquisitionValue(ai.player) or 0)
          if refundSpade and card.suit == Card.Spade then score = score - 3 end
          if score > 0 then offer(id, score) end
        elseif enemy then
          local score = equipmentLoss(target, card)
          if refundSpade and card.suit == Card.Spade then score = score - 3 end
          offer(id, score + (obtains and 2 or 0))
        end
      end
    end
  end
  if areas:find("j", 1, true) then
    for _, id in ipairs(target:getCardIds("j")) do
      local card = target:getVirtualEquip(id) or Fk:getCardById(id)
      if obtains or not target:prohibitDiscard(id) then offer(id, M.judgeValue(ai, target, card)) end
    end
  end
  return best, value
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

function M.effectValue(ai, card, target)
  local obtains = card.name == "qiao__snatch"
    or (card.name == "qiao__chasing_near" and ai.player:distanceTo(target) == 1)
  local _, value = M.pick(ai, target, "hej", obtains)
  return value
end

return M
