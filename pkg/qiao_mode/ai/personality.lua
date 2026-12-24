local RobotNamePrefixes = require "packages.qiao.pkg.qiao_mode.ai.robot_name_prefixes"

local M = {}

M.nameBanner = "qiao_robot_names"

-- The axis order is the digit order in the displayed name.
local axes = { "tactics", "cooperation", "strategy", "risk", "humanAttitude" }
local roomSerial = 0

function M.axis(ai, name)
  return ai.personalityAxes and ai.personalityAxes[name] or 0
end

function M.resourcePressure(ai)
  return 0.05 * M.axis(ai, "tactics") + 0.15 * M.axis(ai, "strategy")
end

function M.skillValue(ai, value, enemy)
  local direction = enemy and 1 or -1
  return value * (1 + direction * 0.30 * M.axis(ai, "strategy"))
end


-- An aggregate mean is sufficient for a forecast that has no outcome distribution.
function M.expectedValue(_, value)
  return value
end

local function riskAdjusted(ai, mean, deviation, lowest, highest)
  local value = mean + 0.30 * M.axis(ai, "risk") * deviation
  return math.max(lowest, math.min(highest, value))
end

function M.binaryValue(ai, chance, success, failure)
  failure = failure or 0
  local mean = chance * success + (1 - chance) * failure
  local deviation = math.sqrt(chance * (1 - chance)) * math.abs(success - failure)
  return riskAdjusted(ai, mean, deviation, math.min(success, failure), math.max(success, failure))
end

function M.uniformValue(ai, outcomes)
  local total = 0
  for _, value in ipairs(outcomes) do total = total + value end
  local mean = total / #outcomes
  local squaredDeviation = 0
  for _, value in ipairs(outcomes) do squaredDeviation = squaredDeviation + (value - mean) ^ 2 end
  return riskAdjusted(ai, mean, math.sqrt(squaredDeviation / #outcomes),
    math.min(table.unpack(outcomes)), math.max(table.unpack(outcomes)))
end

function M.distributionValue(ai, outcomes, probabilities)
  local mean, lowest, highest = 0, math.huge, -math.huge
  for i, probability in ipairs(probabilities) do
    if probability > 0 then
      local value = outcomes[i]
      mean = mean + probability * value
      lowest = math.min(lowest, value)
      highest = math.max(highest, value)
    end
  end
  if M.axis(ai, "risk") == 0 or lowest == highest then return mean end
  local variance = 0
  for i, probability in ipairs(probabilities) do
    if probability > 0 then variance = variance + probability * (outcomes[i] - mean) ^ 2 end
  end
  return riskAdjusted(ai, mean, math.sqrt(variance), lowest, highest)
end

-- Higher strategy values retaining flexibility. Higher risk is more willing
-- to give up a certain gain for a possible better window.
function M.waitingValue(ai, outcomes, probabilities)
  local value = M.distributionValue(ai, outcomes, probabilities)
  return value * (1 + 0.25 * M.axis(ai, "strategy"))
end

function M.assign(room)
  roomSerial = roomSerial + 1
  -- A separate random stream leaves the room's draws and selections alone.
  local modulus = 2147483647
  local state = (math.floor(os.getms()) + 65537 * roomSerial) % (modulus - 1) + 1
  local function nextRandomInteger()
    state = (48271 * state) % modulus
    return state - 1
  end
  for _, player in ipairs(room.players) do
    local preferences = {}
    for _, axis in ipairs(axes) do
      preferences[axis] = 2 * nextRandomInteger() / (modulus - 2) - 1
    end
    player.ai.personalityAxes = preferences
  end
  return function()
    return nextRandomInteger() / (modulus - 1)
  end
end

local function matchesRanges(preferences, ranges)
  for axis, range in pairs(ranges) do
    local value = preferences[axis]
    if value < range[1] or value > range[2] then return false end
  end
  return true
end

local defaultName = "人工智障"

local function drawNamePrefix(rules, preferences, random)
  local total = 0
  local prefixes, weights = {}, {}
  for _, rule in ipairs(rules) do
    if rule.chance > 0 and matchesRanges(preferences, rule.ranges) then
      local prefix = rule.prefix
      if weights[prefix] == nil then
        prefixes[#prefixes + 1] = prefix
        weights[prefix] = 0
      end
      weights[prefix] = weights[prefix] + rule.chance
      total = total + rule.chance
    end
  end
  if total == 0 then return nil end

  local roll = random() * math.max(total, 100)
  local cumulative = 0
  for _, prefix in ipairs(prefixes) do
    cumulative = cumulative + weights[prefix]
    if roll < cumulative then return prefix end
  end
  -- A missed roll keeps the default name and must not enter another draw.
  return defaultName
end

function M.robotName(preferences, random)
  local digits = {}
  for i, axis in ipairs(axes) do
    local digit = math.floor((preferences[axis] + 1) * 7.5 + 0.5)
    digits[i] = string.format("%x", digit)
  end
  local prefix
  if random then
    prefix = drawNamePrefix(RobotNamePrefixes.rules, preferences, random)
      or drawNamePrefix(RobotNamePrefixes.unmatchedRules, preferences, random)
  end
  return (prefix or defaultName) .. "#" .. table.concat(digits)
end

M.standardOrder = { "draw", "setup", "support", "disrupt", "damage", "delayed" }

function M.hasAlly(ai)
  return table.find(ai.room:getPresentPlayers(), function(player)
    return player ~= ai.player and ai:isFriend(player)
  end) ~= nil
end

function M.playOrder(ai)
  local tactics = M.axis(ai, "tactics")
  local resource = M.resourcePressure(ai)
  local cooperation = M.hasAlly(ai) and M.axis(ai, "cooperation") or 0
  local hp = ai.player.hp + ai.player.shield
  local priorities = {
    draw = 6 - 14 * resource,
    setup = 5 - (hp <= 2 and 2.5 * tactics or 0),
    support = 4 + 1.75 * cooperation,
    disrupt = 3 + 14 * resource,
    damage = 2 + 4 * (hp <= 1 and math.min(0, tactics) or tactics),
    delayed = 1 + 12 * resource,
    cheap_recast = -20 * resource,
  }
  local order = {}
  local rank = {}
  for i, stage in ipairs(M.standardOrder) do
    order[i], rank[stage] = stage, i
  end
  if priorities.cheap_recast > math.min(priorities.delayed, priorities.disrupt, priorities.damage)
    and resource < 0 then
    table.insert(order, "cheap_recast")
    rank.cheap_recast = #order
  end
  table.sort(order, function(a, b)
    if priorities[a] == priorities[b] then return rank[a] < rank[b] end
    return priorities[a] > priorities[b]
  end)
  return order
end

function M.cardBonus(ai, card)
  local survival = -M.axis(ai, "tactics")
  if card.trueName == "jink" or card.trueName == "nullification" then return survival end
  if card.sub_type == Card.SubtypeArmor or card.sub_type == Card.SubtypeDefensiveRide then return 0.5 * survival end
  if (card.trueName == "god_salvation" or card.trueName == "iron_chain"
    or card.name == "qiao__restore_heartland") and M.hasAlly(ai) then
    return 0.75 * M.axis(ai, "cooperation")
  end
  if card.name == "qiao__foresight" or card.name == "qiao__strengthen_state"
    or card.name == "qiao__restore_heartland" or card.name == "qiao__befriend_attacking" then
    return -3.75 * M.resourcePressure(ai)
  end
  return 0
end

return M
