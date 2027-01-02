local Control = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.server_control"
local Heg = require "packages.hegemony.util"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local MarkerValue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"

local M = {}
M.pointsPerHp = 6
M.pointsPerCard = 2.4
M.hiddenBaseHostility = 0.30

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

function M.allegianceSupport(ai)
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
  return counts, hiddenSupport
end

function M.wildAllegiance(ai, choices)
  local counts, hiddenSupport = M.allegianceSupport(ai)
  local best, pick = 0, "Cancel"
  for _, option in ipairs(choices) do
    local faction = option:match("^ziqiao_wild_ascend::([^:]+)::")
    if faction then
      local support = (counts[faction] or 0) + hiddenSupport
      if support > best then best, pick = support, option end
    end
  end
  return pick
end

function M.seatResources(room, player)
  local cards = math.min(5, player:getHandcardNum()) + math.min(4, #player:getCardIds("e"))
  return (4 + cards) * M.pointsPerCard + MarkerValue.publicValue(room, player, M.pointsPerCard)
end

local function strength(room, player)
  local endurance = math.min(6, math.max(0, player.hp) + player.shield)
  local value = M.pointsPerHp * endurance + M.seatResources(room, player)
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
      position.own = position.own + strength(ai.room, player)
      position.allies[player] = true
    elseif ai:isEnemy(player) then
      local key = M.publicFaction(player)
      if key ~= nil then
        position.groups[key] = (position.groups[key] or 0) + strength(ai.room, player)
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

local function factionEffects(own, before, after, value, remaining)
  local beforeShare = share(own, before, value)
  local afterShare = share(own, after, remaining)
  return beforeShare * (value - remaining), remaining * (beforeShare - afterShare)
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
    local loss, gain = factionEffects(own, before, after, value, projected[key])
    direct = direct + loss
    containment = containment + gain
  end
  return direct + containmentWeight * containment
end

function M.containmentWeight(ai)
  return 1 + 0.15 * Personality.axis(ai, "cooperation") + 0.10 * Personality.axis(ai, "strategy")
end

-- Model just this hidden seat as a separate faction gaining one card.
-- Its own share is unchanged. Only the other factions' containment matters.
local function hiddenContainment(ai, target)
  local position = currentPosition(ai)
  if not next(position.groups) then return 0 end
  local before = total(position.groups) + strength(ai.room, target)
  local after = before + M.pointsPerCard
  local containment = 0
  for _, value in pairs(position.groups) do
    local _, gain = factionEffects(position.own, before, after, value, value)
    containment = containment + gain
  end
  return M.containmentWeight(ai) * containment / M.pointsPerCard
end

function M.actionScore(ai, changes, ownChange)
  local position = currentPosition(ai)
  local deltas = {}
  for player, change in pairs(changes) do
    if position.allies[player] then
      ownChange = ownChange + change
    else
      local group = position.enemies[player]
      if group ~= nil then deltas[group] = (deltas[group] or 0) + change end
    end
  end
  return M.score(position.own, position.groups, deltas, ownChange, M.containmentWeight(ai))
end

function M.resourceScore(ai, player, change)
  return player and change ~= 0 and M.actionScore(ai, { [player] = change }, 0) or 0
end

-- Keep confirmed teammates above temporary partners and preserve the order
-- of positive marginal scores even when ordinary attitude saturates at one.
function M.allianceTrust(ai, target)
  if ai:isFriend(target) then return 1 end
  if not ai:isEnemy(target) then return 0 end
  local gain = math.max(0, M.resourceScore(ai, target, M.pointsPerCard) / M.pointsPerCard)
  return gain / (1 + gain)
end

function M.supportWeight(ai, target)
  if target == ai.player then return 1 end
  if ai:isFriend(target) then
    return 1 + 0.20 * Personality.axis(ai, "cooperation") + (M.isHumanSeat(ai, target) and 0.25 or 0)
  end
  return 1
end

function M.isHumanSeat(ai, target)
  local state = target._splayer:getState()
  return target ~= ai.player and state ~= fk.Player_Robot and state ~= fk.Player_Invalid
end

-- Return the unadjusted attitude and the share attributable to support.
-- Evaluate every seat on the same basis, before any human preference.
local function baseAttitude(ai, target)
  if ai:isFriend(target) then return 1, 1 end
  if ai:isEnemy(target) then
    local value = M.resourceScore(ai, target, M.pointsPerCard) / M.pointsPerCard
    return math.max(-1, math.min(1, value)), 0
  end
  local Hidden = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hidden_targets"
  local side, allyChance = Hidden.side(ai, target)
  if not side then return end
  if side == "friend" then return 1, 1 end
  if side == "enemy" then return -1, 0 end
  local bias = 0.10 * (1 + Personality.axis(ai, "risk"))
  local unknown = -M.hiddenBaseHostility - bias + hiddenContainment(ai, target)
  if allyChance then return allyChance + (1 - allyChance) * unknown, allyChance end
  return unknown, 0
end

local fullHostilityThreshold = 0.5

local function humanAttackScale(ai)
  local memory = ai.handler and ai.mem
  if memory and memory.humanAttackScale then return memory.humanAttackScale end
  local highest = 0
  for _, player in ipairs(ai.room:getPresentPlayers()) do
    local base = baseAttitude(ai, player)
    if base then highest = math.max(highest, -base) end
    if highest >= fullHostilityThreshold then break end
  end
  local scale = math.min(1, highest / fullHostilityThreshold)
  if memory then memory.humanAttackScale = scale end
  return scale
end

local function targetAttitude(ai, target)
  local base, support = baseAttitude(ai, target)
  if not base or not M.isHumanSeat(ai, target) then return base end
  local friendliness = Personality.axis(ai, "humanAttitude")
  local humanVsAI = Locked.isHumanVsAI(ai.room)
  local attitude = base + support * (0.20 * friendliness + (humanVsAI and 0.15 or 0.05))
  if support == 1 then return attitude + (ai:isFriend(target) and 0.20 or 0) end
  local hostility = 0.05
  if humanVsAI then
    hostility = Control.isRobot(ai.player) and Locked.humanHostility(ai.room) or 0.10
  end
  -- Attack priority uses negative attitude. Scale both signs of the correction.
  return attitude - (1 - support) * (hostility - 0.30 * friendliness) * humanAttackScale(ai)
end

function M.attitude(ai, target)
  return targetAttitude(ai, target) or 0
end

function M.canAttack(ai, target)
  local attitude = targetAttitude(ai, target)
  return attitude ~= nil and attitude <= 0
end

-- A one-HP payoff gives half the maximum before the small public threat
-- adjustment. Higher damage and dying bonuses approach the cap smoothly.
function M.attackPriority(ai, target, tactical)
  local attitude = targetAttitude(ai, target)
  if not attitude or not tactical or tactical < 0 then return end
  local cards = math.min(5, target:getHandcardNum()) + math.min(4, #target:getCardIds("e"))
  local coefficient = tactical / (tactical + M.pointsPerHp) * (0.85 + 0.15 * cards / 9)
  return -attitude * coefficient
end

function M.hostileScore(ai, target, tactical)
  if tactical == 0 then return M.canAttack(ai, target) and 0 or nil end
  local priority = M.attackPriority(ai, target, tactical)
  -- Convert the same ranking back to card/HP points for cost comparisons.
  if priority and priority >= 0 then return priority * (2 * M.pointsPerHp) end
end

function M.supportScore(ai, target, tactical)
  if tactical and ai:isFriend(target) then return tactical * M.attitude(ai, target) end
  return tactical
end

return M
