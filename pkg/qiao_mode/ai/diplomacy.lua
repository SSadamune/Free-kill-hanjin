local Control = require "packages.qiao.pkg.qiao_mode.rules.server_control"
local Heg = require "packages.hegemony.util"
local Locked = require "packages.qiao.pkg.qiao_mode.rules.locked_factions"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"

local M = {}
local enemyAttitude = -0.4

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

local function strength(player)
  local endurance = math.min(6, math.max(0, player.hp) + player.shield)
  local base = 4 + 0.5 * (endurance + math.min(5, player:getHandcardNum()) + math.min(4, #player:getCardIds("e")))
  for _, deputy in ipairs({ false, true }) do
    local name = Exchange.publicGeneral(player, deputy)
    if Exchange.isLordGeneral(name) or Exchange.isWildGeneral(name) then return 1.5 * base end
  end
  return base
end

local function weighOpponents(ai)
  local weights = {}
  local own, opponents, groups = 0, {}, {}
  for _, player in ipairs(ai.room:getPresentPlayers()) do
    if ai:isFriend(player) then
      own = own + strength(player)
    elseif ai:isEnemy(player) then
      local key = M.publicFaction(player)
      groups[key] = (groups[key] or 0) + strength(player)
      opponents[player] = key
    end
  end

  local largest, second, smallest = 0, 0, math.huge
  for _, power in pairs(groups) do
    if power > largest then
      largest, second = power, largest
    else
      second = math.max(second, power)
    end
    smallest = math.min(smallest, power)
  end

  if second == 0 or largest == smallest then return weights end

  -- Only a clear leader above our own faction can change diplomatic attitudes.
  local pressure = math.max(0, math.min(1, (largest - math.max(own, second) - 2) / 8))
  for player, key in pairs(opponents) do
    local lead = groups[key] - smallest
    local relative = lead / (largest - smallest)
    weights[player] = {
      attitude = enemyAttitude + pressure * (0.8 - 1.4 * relative),
      attackBonus = math.min(0.5, lead / 16),
    }
  end
  return weights
end

local function opponentWeight(ai, target)
  -- SmartAI rebuilds this memory for each request. Calls outside a dashboard
  -- read the current room directly, including changes since the last request.
  local memory = ai.handler and ai.mem
  local weights = memory and memory.hanjinOpponentWeights or weighOpponents(ai)
  if memory then memory.hanjinOpponentWeights = weights end
  return weights[target]
end

function M.attitude(ai, target)
  if ai:isFriend(target) then return 1 end
  if not ai:isEnemy(target) then return 0 end
  local weight = opponentWeight(ai, target)
  return weight and weight.attitude or enemyAttitude
end

function M.supportWeight(ai, target, temporary)
  if target == ai.player then return 1 end
  local cooperation = 0.20 * Personality.axis(ai, "cooperation")
  if ai:isFriend(target) then return 1 + cooperation end
  if temporary and M.attitude(ai, target) > 0 then return 0.8 + cooperation end
  return 1
end

local function humanSeat(ai, target)
  local state = target._splayer:getState()
  return target ~= ai.player and state ~= fk.Player_Robot and state ~= fk.Player_Invalid
end

local function humanPreference(ai, target, support)
  if not humanSeat(ai, target) then return 0 end
  if Locked.isHumanVsAI(ai.room) then
    if support then return 0.15 end
    return Control.isRobot(ai.player) and 0.5 or 0.1
  end
  local value = Personality.axis(ai, "humanAttitude") * (support and 1 or -1)
  return 0.05 + 0.3 * value
end

function M.hostileScore(ai, target, tactical)
  if ai:isEnemy(target) then
    local weight = opponentWeight(ai, target)
    local factionBonus = weight and weight.attackBonus - 8 * (weight.attitude - enemyAttitude) or 0
    return tactical + factionBonus + humanPreference(ai, target, false)
  end
end

function M.supportScore(ai, target, tactical)
  return ai:isFriend(target) and tactical + humanPreference(ai, target, true) or tactical
end

return M
