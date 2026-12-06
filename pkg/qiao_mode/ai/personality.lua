local M = {}

M.nameBanner = "qiao_robot_names"

local profiles = { "aggressive", "conservative", "supportive", "draw" }
-- The axis order is the digit order in the displayed name.
local axes = { "tactics", "cooperation", "strategy", "risk", "humanAttitude" }
local roomSerial = 0

local riskWeight = { aggressive = 0.2, conservative = -0.2 }

-- An aggregate mean is sufficient for a forecast that has no outcome distribution.
function M.expectedValue(_, value)
  return value
end

local function riskAdjusted(ai, mean, deviation, lowest, highest)
  local value = mean + (riskWeight[ai.personality] or 0) * deviation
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

function M.assign(room)
  roomSerial = roomSerial + 1
  -- A separate random stream leaves the room's draws and selections alone.
  local modulus = 2147483647
  local state = (math.floor(os.getms()) + 65537 * roomSerial) % (modulus - 1) + 1
  for _, player in ipairs(room.players) do
    state = (48271 * state) % modulus
    player.ai.personality = profiles[state % #profiles + 1]
  end
  for _, player in ipairs(room.players) do
    local preferences = {}
    for _, axis in ipairs(axes) do
      state = (48271 * state) % modulus
      preferences[axis] = 2 * (state - 1) / (modulus - 2) - 1
    end
    player.ai.personalityAxes = preferences
  end
end

function M.robotName(preferences)
  local digits = {}
  for i, axis in ipairs(axes) do
    digits[i] = math.floor((preferences[axis] + 1) * 4.5 + 0.5)
  end
  return "人工智障" .. table.concat(digits) .. "号"
end

M.standardOrder = { "draw", "setup", "support", "disrupt", "damage", "delayed" }
local aggressive = { "draw", "disrupt", "damage", "setup", "support", "delayed" }
local conservative = { "setup", "support", "draw", "disrupt", "damage", "delayed" }
local supportive = { "draw", "support", "setup", "disrupt", "damage", "delayed" }
local draw = { "draw", "setup", "support", "cheap_recast", "disrupt", "damage", "delayed" }

function M.hasAlly(ai)
  return table.find(ai.room:getPresentPlayers(), function(player)
    return player ~= ai.player and ai:isFriend(player)
  end) ~= nil
end

function M.playOrder(ai)
  if ai.personality == "aggressive" and ai.player.hp > 1 then return aggressive end
  if ai.personality == "conservative" and ai.player.hp <= 2 then return conservative end
  if ai.personality == "supportive" and M.hasAlly(ai) then return supportive end
  if ai.personality == "draw" then return draw end
  return M.standardOrder
end

function M.cardBonus(ai, card)
  local profile = ai.personality
  local name = card.trueName
  if profile == "conservative" then
    if name == "jink" or name == "nullification" then return 1 end
    if card.sub_type == Card.SubtypeArmor or card.sub_type == Card.SubtypeDefensiveRide then return 0.5 end
  end
  if profile == "supportive" and (name == "god_salvation" or name == "iron_chain"
    or card.name == "qiao__restore_heartland") and M.hasAlly(ai) then return 0.75 end
  if profile == "draw" and (card.name == "qiao__foresight" or card.name == "qiao__strengthen_state"
    or card.name == "qiao__restore_heartland" or card.name == "qiao__befriend_attacking") then return 0.75 end
  return 0
end

return M
