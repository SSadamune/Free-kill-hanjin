local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local WonderMap = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.wonder_map"

local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"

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
  local changes = {}
  if area == Card.PlayerEquip then
    local movable = M.equipScore(card)
    local loss = WonderMap.matches(card) and WonderMap.equippedValue(ai, from) or movable
    changes[from] = Income.equipmentLossDraw(ai, from) - loss
    if to then changes[to] = WonderMap.matches(card) and WonderMap.placementValue(ai, to) or movable end
  elseif area == Card.PlayerJudge and M.harmfulDelay(card) then
    changes[from] = (to and 2 or 4) * Delayed.phaseWeight(ai, from)
    if to then changes[to] = -2 * Delayed.phaseWeight(ai, to) end
  else
    return
  end
  local score = 0
  for player, change in pairs(changes) do
    if change < 0 and not ai:isFriend(player) then
      local attack = ai:hostileScore(player, -change)
      if not attack then return end
      score = score + attack
    else
      score = score + ai:attitude(player) * change
    end
  end
  return score, changes
end

M.moveScore = moveScore

local function pairScore(ai, from, to, zone, allowed, mandatory)
  if from == to then return end
  local best
  for _, id in ipairs(from:getCardIds(zone or "ej")) do
    if allowed and allowed(from, to, id) or not allowed and from:canMoveCardInBoardTo(to, id) then
      local score = moveScore(ai, from, to, id)
      if mandatory and not score then score = 0 end
      if score and (mandatory or score > 0) and (not best or score > best) then best = score end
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

function M.choosePlayers(ai, zone, allowed, mandatory)
  local bestFrom, bestTo, best
  for _, from in ipairs(ai:getEnabledTargets()) do
    ai:selectTarget(from, true)
    for _, to in ipairs(ai:getEnabledTargets()) do
      local score = pairScore(ai, from, to, zone, allowed, mandatory)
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
