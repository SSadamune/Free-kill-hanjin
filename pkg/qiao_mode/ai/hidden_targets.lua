-- Estimate sides only for a tactical decision. The room's public factions
-- and the robot's own selection are the only faction identities used here.
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"
local Locked = require "packages.qiao.pkg.qiao_mode.rules.locked_factions"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Rules = require "packages.qiao.pkg.qiao_mode.rules.faq_core_rules"
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"

local M = {}

local function ownFaction(ai)
  return Diplomacy.publicFaction(ai.player) or ai.player:getMark("__heg_kingdom")
end

-- Count the equally likely completions of a balanced public split, given the
-- seats already revealed. Removed and dead seats still occupy their slots.
local function combinations(n, k)
  if k < 0 or k > n then return 0 end
  local count = 1
  for i = 1, k do count = count * (n - i + 1) / i end
  return count
end

local function splitChance(ai, seats)
  local own, partners, unknown = ownFaction(ai), 1, 0
  for _, player in ipairs(seats) do
    if player ~= ai.player then
      local faction = Diplomacy.publicFaction(player)
      if faction == own then partners = partners + 1
      elseif faction == nil then unknown = unknown + 1 end
    end
  end
  local total, friendly = 0, 0
  for size = #seats // 2, (#seats + 1) // 2 do
    local open = size - partners
    total = total + combinations(unknown, open)
    friendly = friendly + combinations(unknown - 1, open - 1)
  end
  if total > 0 then return 1 - friendly / total end
end

local function normalChance(ai)
  local allowed = ai.room:getBanner("all_kingdoms") or {}
  local own = ownFaction(ai)
  if type(own) == "table" or own == "wild" then return 1 end
  if not table.contains(allowed, own) or #allowed < 2 then return end
  -- A smoothed estimate from this room's allowed factions and public reveals.
  -- The acting seat contributes its own known selection.
  local ownCount, observed = 2, #allowed + 1
  for _, other in ipairs(ai.room.players) do
    local faction = Diplomacy.publicFaction(other)
    if other ~= ai.player and table.contains(allowed, faction) then
      observed = observed + 1
      if faction == own then ownCount = ownCount + 1 end
    end
  end
  -- With our own seat, a full faction has no slot for another teammate.
  -- The public cap counts dead seats as well.
  if ownCount - 1 >= Rules.max_kingdom_players(ai.room) then return 1 end
  return 1 - ownCount / observed
end

local function unconfirmed(ai, target)
  return target and target ~= ai.player and not target.dead and not target:isRemoved()
    and not Diplomacy.publicFaction(target)
end

function M.chance(ai, target)
  if not unconfirmed(ai, target) then return end
  local room = ai.room
  local rule = Locked.roomRule(room)
  if Locked.isLandlord(room) then
    local landlord = room.qiaoOpeningLandlord
    if landlord then return (target.id == landlord or ai.player.id == landlord) and 1 or 0 end
  elseif rule == Modes.twoVsTwo or (room:getSettings("gameMode") == Modes.locked and #room.players == 4 and not rule) then
    return splitChance(ai, room.players)
  elseif rule == Modes.humanVsAI then
    local robots = room.qiaoOpeningRobots
    if not robots then return end
    local robot = robots[ai.player.id]
    if robots[target.id] ~= robot then return 1 end
    local seats = table.filter(room.players, function(p) return robots[p.id] == robot end)
    local others = #room.players - #seats
    local split = robot and #seats >= others + 2 or not robot and #seats > others
    if split then return splitChance(ai, seats) end
    return 0
  end
  return normalChance(ai)
end

function M.humanAttackAttitude(ai, target)
  if not unconfirmed(ai, target) or ai:isFriend(target) or ai:isEnemy(target)
    or not Diplomacy.isHumanSeat(ai, target) then return end
  local chance = M.chance(ai, target)
  if chance == 0 or (chance == 1 and Modes.isLocked(ai.room:getSettings("gameMode"))) then return end
  return 0.8 * (Personality.axis(ai, "humanAttitude") - 0.25)
end

function M.attackValue(ai, chance, whenHostile, whenFriendly, humanAttitude)
  local caution = 1 - 0.25 * Personality.axis(ai, "tactics") + 0.15 * Personality.axis(ai, "cooperation")
  local friendly = whenFriendly * caution
  if humanAttitude ~= nil then
    -- The magnitude prices a partial stance. The rest is neutral.
    local committed = humanAttitude < 0 and whenHostile or friendly
    return Personality.binaryValue(ai, math.abs(humanAttitude), committed)
  end
  return Personality.binaryValue(ai, chance, whenHostile, friendly)
end

return M
