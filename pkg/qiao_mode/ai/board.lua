local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"
local WonderMap = require "packages.qiao.pkg.qiao_mode.ai.wonder_map"

local Delayed = require "packages.qiao.pkg.qiao_mode.ai.delayed_tricks"

local M = {}

function M.harmfulDelay(card)
  return card.trueName == "indulgence" or card.trueName == "supply_shortage"
end

function M.equipScore(card)
  if card.sub_type == Card.SubtypeArmor then return 3 end
  if card.sub_type == Card.SubtypeDefensiveRide then return 2 end
  return 1
end

local function moveScore(ai, from, to, id)
  local card = from:getVirtualEquip(id) or Fk:getCardById(id)
  local area = ai.room:getCardArea(id)
  if area == Card.PlayerEquip and WonderMap.matches(card) then
    if not (ai:isEnemy(from) or ai:isFriend(from)) or not (ai:isEnemy(to) or ai:isFriend(to)) then return end
    local loss = WonderMap.equippedValue(ai, from)
    local gain = WonderMap.placementValue(ai, to)
    return (ai:isEnemy(from) and loss or -loss) + (ai:isFriend(to) and gain or -gain)
  end
  if area == Card.PlayerJudge and ai:isFriend(from) and (not to or ai:isEnemy(to)) and M.harmfulDelay(card) then
    local relief = Delayed.phaseWeight(ai, from)
    return to and 2 * (relief + Delayed.phaseWeight(ai, to)) or 4 * relief
  end
  if area == Card.PlayerEquip and ai:isEnemy(from) and (not to or ai:isFriend(to))
    and not from:hasSkill("qiao__skill_wu008_2") then
    return M.equipScore(card)
  end
end

local function pairScore(ai, from, to, zone, allowed)
  if from == to then return end
  local best
  for _, id in ipairs(from:getCardIds(zone or "ej")) do
    local score = moveScore(ai, from, to, id)
    if score and score > 0 and (allowed and allowed(from, to, id) or not allowed and from:canMoveCardInBoardTo(to, id)) then
      local enemy = ai:isEnemy(from) and from or to
      local friend = ai:isFriend(to) and to or from
      score = ai:supportScore(friend, score)
      score = ai:hostileScore(enemy, score) or score
      if not best or score > best then best = score end
    end
  end
  return best
end

function M.worthMoving(ai, zone, allowed)
  local players = ai.room:getPresentPlayers()
  return table.find(players, function(from)
    return table.find(players, function(to) return pairScore(ai, from, to, zone, allowed) ~= nil end) ~= nil
  end) ~= nil
end

function M.choosePlayers(ai, zone, allowed)
  local bestFrom, bestTo, best
  for _, from in ipairs(ai:getEnabledTargets()) do
    ai:selectTarget(from, true)
    for _, to in ipairs(ai:getEnabledTargets()) do
      local score = pairScore(ai, from, to, zone, allowed)
      if score and (not best or score > best) then bestFrom, bestTo, best = from, to, score end
    end
    ai:unSelectAllTargets()
  end
  if not bestFrom then return "" end
  ai:selectTarget(bestFrom, true)
  ai:selectTarget(bestTo, true)
  return Requests.reply(ai)
end

function M.chooseCard(ai, groups, first, second, mandatory)
  local best, bestScore
  -- The engine supplies only cards that can move to the other role. The
  -- surviving owner determines the direction if both can move a card.
  for _, group in ipairs(groups) do
    for _, id in ipairs(group[2]) do
      local from = ai.room:getCardOwner(id)
      local to = from == first and second or from == second and first or nil
      local score = from and moveScore(ai, from, to, id)
      if mandatory and not score then score = 0 end
      if score and (mandatory or score > 0) and (not bestScore or score > bestScore) then best, bestScore = id, score end
    end
  end
  return best and { best } or {}
end

function M.chooseNativeMove(ai, data)
  if not table.find(data.cards, function(id)
    local from = ai.room:getCardOwner(id)
    return WonderMap.matches(from and from:getVirtualEquip(id) or Fk:getCardById(id))
  end) then return end
  local best, value
  for index, id in ipairs(data.cards) do
    local position = data.cardsPosition[index]
    local from = ai.room:getPlayerById(data.playerIds[position + 1])
    local to = ai.room:getPlayerById(data.playerIds[2 - position])
    local score = from and moveScore(ai, from, to, id) or 0
    if not value or score > value then best, value = { cardId = id, pos = position }, score end
  end
  return best
end

return M
