-- Tactical attitudes only. Never turn a private inspection into a public faction.
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Rules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"

local M = {}

-- Only the recipient gets this dialog. Uninspected hidden slots contain
-- "anjiang"; a later inspection of the other slot must not erase a known one.
function M.observe(ai, component)
  if not component or component.url ~= "packages/hegemony/qml/KnownBothBox.qml" then return end
  local prop = component.model and component.model.prop
  local id = prop and (prop.prompt or ""):match("^#ViewGeneral::(%-?%d+):")
  local target = id and ai.room:getPlayerById(tonumber(id))
  if not target or type(prop.cards) ~= "table" then return end
  ai.inspectedGenerals = ai.inspectedGenerals or {}
  local seen = ai.inspectedGenerals[target] or {}
  for slot = 1, 2 do
    local name = prop.cards[slot]
    if name and name ~= "anjiang" and Fk.generals[name] then seen[slot] = name end
  end
  ai.inspectedGenerals[target] = seen
  return true
end

-- Replacements, removals and exchanges all write the position mark. Forget
-- the slot on write, without consulting the old or replacement identity.
function M.install(room)
  if room.ziqiaoInspectionInstalled then return end
  room.ziqiaoInspectionInstalled = true
  local setMark = room.setPlayerMark
  function room:setPlayerMark(player, mark, value)
    local slot = mark == "__heg_general" and 1 or mark == "__heg_deputy" and 2
    if slot then
      for _, viewer in ipairs(self.players) do
        local memory = viewer.ai and viewer.ai.inspectedGenerals
        if memory and memory[player] then memory[player][slot] = nil end
      end
    end
    return setMark(self, player, mark, value)
  end
end

function M.ownFaction(ai)
  local public = Diplomacy.publicFaction(ai.player)
  if public then return public end
  local options = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom").options(ai.room, ai.player)
  if options then return #options == 1 and options[1] or nil end
  return ai.player:getMark("__heg_kingdom")
end

-- A balanced split is conclusive only when one side has filled all of
-- its possible slots. Dead and removed seats still count toward the limit.
local function splitSide(ai, seats)
  local own, partners, opponents = M.ownFaction(ai), 1, 0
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

local function inspectedSide(ai, target, own)
  local seen = ai.inspectedGenerals and ai.inspectedGenerals[target]
  if not seen then return "unknown" end
  local choices
  for slot = 1, 2 do
    if seen[slot] then
      local entry = Guest.resolve(seen[slot], ai.room:getBanner("all_kingdoms") or {},
        Guest.replacementEnabled(ai.room))
      if entry and entry.wild then return "unknown" end
      if entry then
        choices = choices and table.filter(choices, function(k)
          return table.contains(entry.kingdoms, k)
        end) or entry.kingdoms
      end
    end
  end
  if not choices or #choices == 0 then return "unknown" end
  if not table.contains(choices, own) then return "enemy" end
  if #choices == 1 then return "friend" end
  -- The second result weights a possible ally, never a legal faction check.
  return "unknown", 1 / #choices
end

local function normalSide(ai, target)
  local own = M.ownFaction(ai)
  if type(own) == "table" or own == "wild" then return "enemy" end
  if not Diplomacy.knownKingdom(own) then return "unknown" end
  local partners = 1
  for _, other in ipairs(ai.room.players) do
    if other ~= ai.player and Diplomacy.publicFaction(other) == own then partners = partners + 1 end
  end
  if partners >= Rules.max_kingdom_players(ai.room) then return "enemy" end
  return inspectedSide(ai, target, own)
end

function M.side(ai, target)
  if not target or target == ai.player or target.dead or target:isRemoved() or Diplomacy.publicFaction(target) then return end
  local room = ai.room
  local rule = Locked.roomRule(room)
  if Locked.isLandlord(room) then
    local landlord = room.ziqiaoOpeningLandlord
    if not landlord then return "unknown" end
    return (target.id == landlord or ai.player.id == landlord) and "enemy" or "friend"
  elseif rule == Modes.twoVsTwo or (room:getSettings("gameMode") == Modes.locked and #room.players == 4 and not rule) then
    return splitSide(ai, room.players)
  elseif rule == Modes.humanVsAI then
    local robots = room.ziqiaoOpeningRobots
    if not robots or robots[ai.player.id] == nil or robots[target.id] == nil then return "unknown" end
    local robot = robots[ai.player.id]
    if robots[target.id] ~= robot then return "enemy" end
    local seats = table.filter(room.players, function(p) return robots[p.id] == robot end)
    local others = #room.players - #seats
    local split = robot and #seats >= others + 2 or not robot and #seats > others
    if split then return splitSide(ai, seats) end
    return "friend"
  end
  return normalSide(ai, target)
end

return M
