-- Only infer a side when public information settles it. Other seats'
-- private faction choices never participate in target selection.
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"
local Locked = require "packages.qiao.pkg.qiao_mode.rules.locked_factions"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Rules = require "packages.qiao.pkg.qiao_mode.rules.faq_core_rules"

local M = {}

local function ownFaction(ai)
  return Diplomacy.publicFaction(ai.player) or ai.player:getMark("__heg_kingdom")
end

-- A balanced split is conclusive only when one side has filled all of
-- its possible slots. Dead and removed seats still count toward the limit.
local function splitSide(ai, seats)
  local own, partners, opponents = ownFaction(ai), 1, 0
  if not Diplomacy.knownKingdom(own) then return "unknown" end
  for _, player in ipairs(seats) do
    if player ~= ai.player then
      local faction = Diplomacy.publicFaction(player)
      if faction == own then partners = partners + 1
      elseif faction then opponents = opponents + 1 end
    end
  end
  local limit = (#seats + 1) // 2
  if partners >= limit then return "enemy" end
  if opponents >= limit then return "friend" end
  return "unknown"
end

local function normalSide(ai)
  local own = ownFaction(ai)
  if type(own) == "table" or own == "wild" then return "enemy" end
  if not Diplomacy.knownKingdom(own) then return "unknown" end
  local partners = 1
  for _, other in ipairs(ai.room.players) do
    if other ~= ai.player and Diplomacy.publicFaction(other) == own then partners = partners + 1 end
  end
  return partners >= Rules.max_kingdom_players(ai.room) and "enemy" or "unknown"
end

function M.side(ai, target)
  if not target or target == ai.player or target.dead or target:isRemoved() or Diplomacy.publicFaction(target) then return end
  local room = ai.room
  local rule = Locked.roomRule(room)
  if Locked.isLandlord(room) then
    local landlord = room.qiaoOpeningLandlord
    if not landlord then return "unknown" end
    return (target.id == landlord or ai.player.id == landlord) and "enemy" or "friend"
  elseif rule == Modes.twoVsTwo or (room:getSettings("gameMode") == Modes.locked and #room.players == 4 and not rule) then
    return splitSide(ai, room.players)
  elseif rule == Modes.humanVsAI then
    local robots = room.qiaoOpeningRobots
    if not robots or robots[ai.player.id] == nil or robots[target.id] == nil then return "unknown" end
    local robot = robots[ai.player.id]
    if robots[target.id] ~= robot then return "enemy" end
    local seats = table.filter(room.players, function(p) return robots[p.id] == robot end)
    local others = #room.players - #seats
    local split = robot and #seats >= others + 2 or not robot and #seats > others
    if split then return splitSide(ai, seats) end
    return "friend"
  end
  return normalSide(ai)
end

return M
