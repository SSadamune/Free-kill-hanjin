local Control = require "packages.qiao.pkg.qiao_mode.rules.server_control"
local Heg = require "packages.hegemony.util"
local Locked = require "packages.qiao.pkg.qiao_mode.rules.locked_factions"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"
local Dianhou = require "packages.qiao.pkg.qiao_mode.rules.dianhou"

local M = {}
M.pointsPerHp = 6
M.pointsPerCard = 2.4

function M.sideValue(ai, player)
  if not player or not player:isAlive() or player:isRemoved() then return 0 end
  return ai:isFriend(player) and 1 or (ai:isEnemy(player) and -1 or 0)
end

function M.knownKingdom(kingdom)
  return type(kingdom) == "string" and kingdom ~= "" and kingdom ~= "unknown" and kingdom ~= "hidden"
end

function M.publicFaction(player)
  local kingdom = player.kingdom
  if not M.knownKingdom(kingdom) then return end
  return Heg.getKingdom(player)
end

function M.wildAllegiance(ai, choices)
  local counts, unknown = {}, 0
  for _, other in ipairs(ai.room:getPresentPlayers()) do
    if other ~= ai.player then
      local faction = M.publicFaction(other)
      if type(faction) == "string" then
        counts[faction] = (counts[faction] or 0) + 1
      elseif faction == nil then
        unknown = unknown + 1
      end
    end
  end
  local factions = ai.room:getBanner("all_kingdoms") or {}
  local hiddenSupport = unknown / math.max(1, #factions)
  local best, pick = 0, "Cancel"
  for _, option in ipairs(choices) do
    local faction = option:match("^qiao_wild_ascend::([^:]+)::")
    if faction then
      local support = (counts[faction] or 0) + hiddenSupport
      if support > best then best, pick = support, option end
    end
  end
  return pick
end

local function markerValue(player)
  local vanguard = player:getMark("@!!vanguard")
  local wild = player:getMark("@!!wild")
  local fish = player:getMark("@!!yinyangfish")
  local companion = player:getMark("@!!companion")
  local rearGuard = player:getMark(Dianhou.mark)
  local refill = M.pointsPerCard * math.max(0, 4 - player:getHandcardNum())
  local value = M.pointsPerCard * (vanguard + fish + rearGuard) + M.pointsPerHp * (companion + wild)

  -- Several marks can offer the same refill, but only one can fill the current gap.
  local extra = math.max(0,
    vanguard > 0 and refill - M.pointsPerCard or 0,
    wild > 0 and refill - M.pointsPerHp or 0)
  return value + extra
end

local function strength(player)
  local endurance = math.min(6, math.max(0, player.hp) + player.shield)
  local cards = math.min(5, player:getHandcardNum()) + math.min(4, #player:getCardIds("e"))
  local value = 4 * M.pointsPerCard + M.pointsPerHp * endurance + M.pointsPerCard * cards + markerValue(player)
  for _, deputy in ipairs({ false, true }) do
    local name = Exchange.publicGeneral(player, deputy)
    if Exchange.isLordGeneral(name) or Exchange.isWildGeneral(name) then return 1.5 * value end
  end
  return value
end

local function snapshot(ai)
  local position = { own = 0, allies = {}, enemies = {}, groups = {} }
  for _, player in ipairs(ai.room:getPresentPlayers()) do
    if ai:isFriend(player) then
      position.own = position.own + strength(player)
      position.allies[player] = true
    elseif ai:isEnemy(player) then
      local key = M.publicFaction(player)
      if key ~= nil then
        position.groups[key] = (position.groups[key] or 0) + strength(player)
        position.enemies[player] = key
      end
    end
  end
  return position
end

local function currentPosition(ai)
  -- The reference position is shared by candidates within this request.
  local memory = ai.handler and ai.mem
  local position = memory and memory.hanjinPosition or snapshot(ai)
  if memory then memory.hanjinPosition = position end
  return position
end

local function total(groups)
  local value = 0
  for _, strength in pairs(groups) do value = value + strength end
  return value
end

local function share(own, opponents, faction)
  return own > 0 and own / (own + opponents - faction) or 0
end

-- Deltas and ownChange are signed resource changes in the same units as strengths.
-- Hold own strength fixed in the shares while comparing the same action with waiting.
function M.score(own, groups, deltas, ownChange, containmentWeight)
  if not next(deltas) then return ownChange end
  local before = total(groups)
  local projected, after = {}, 0
  for key, value in pairs(groups) do
    projected[key] = math.max(0, value + (deltas[key] or 0))
    after = after + projected[key]
  end

  local direct, containment = ownChange, 0
  for key, value in pairs(groups) do
    local remaining = projected[key]
    local beforeShare = share(own, before, value)
    local afterShare = share(own, after, remaining)
    direct = direct + beforeShare * (value - remaining)
    containment = containment + remaining * (beforeShare - afterShare)
  end
  return direct + containmentWeight * containment
end

function M.containmentWeight(ai)
  return 1 + 0.15 * Personality.axis(ai, "cooperation") + 0.10 * Personality.axis(ai, "strategy")
end

function M.actionScore(ai, changes, ownChange, presumedEnemy)
  local position = currentPosition(ai)
  local groups = position.groups
  if presumedEnemy then
    -- Treat an unconfirmed target as a separate opponent for this candidate alone.
    groups = table.simpleClone(groups)
    groups[presumedEnemy] = strength(presumedEnemy)
  end
  local deltas = {}
  for player, change in pairs(changes) do
    if position.allies[player] then
      ownChange = ownChange + change
    else
      local group = player == presumedEnemy and player or position.enemies[player]
      if group ~= nil then deltas[group] = (deltas[group] or 0) + change end
    end
  end
  return M.score(position.own, groups, deltas, ownChange, M.containmentWeight(ai))
end

function M.resourceScore(ai, player, change)
  return player and change ~= 0 and M.actionScore(ai, { [player] = change }, 0) or 0
end

function M.attitude(ai, target)
  if ai:isFriend(target) then return 1 end
  if not ai:isEnemy(target) then return 0 end
  local value = M.actionScore(ai, { [target] = M.pointsPerCard }, 0)
  return math.max(-1, math.min(1, value / M.pointsPerCard))
end

function M.supportWeight(ai, target)
  if target == ai.player then return 1 end
  if ai:isFriend(target) then return 1 + 0.20 * Personality.axis(ai, "cooperation") end
  return 1
end

function M.isHumanSeat(ai, target)
  local state = target._splayer:getState()
  return target ~= ai.player and state ~= fk.Player_Robot and state ~= fk.Player_Invalid
end

function M.humanPreference(ai, target, support)
  if not M.isHumanSeat(ai, target) then return 0 end
  if Locked.isHumanVsAI(ai.room) then
    if support then return 0.15 end
    return Control.isRobot(ai.player) and 0.5 or 0.1
  end
  local value = Personality.axis(ai, "humanAttitude") * (support and 1 or -1)
  return 0.05 + 0.3 * value
end

function M.hostileScore(ai, target, tactical)
  if ai:isEnemy(target) then
    return M.actionScore(ai, { [target] = -tactical }, 0) + M.humanPreference(ai, target, false)
  end
end

function M.supportScore(ai, target, tactical)
  return ai:isFriend(target) and tactical + M.humanPreference(ai, target, true) or tactical
end

return M
