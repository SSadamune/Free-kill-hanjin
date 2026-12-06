local H = require "packages.hegemony.util"
local Dianhou = require "packages.qiao.pkg.qiao_mode.rules.dianhou"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"

local M = {}
local conversionKey = {}
local conversions = setmetatable({}, { __mode = "k" })
local processing = { Card.Processing }
local grants = {
  companion = function(_, player) H.addHegMark(player, "companion") end,
  [Dianhou.kind] = Dianhou.grant,
}

--- Record the mark actually spent on this server card instance.
function M.record(room, card, kind)
  if Modes.inRoom(room) and card and card:isVirtual() and #Card:getIdList(card) == 0 and grants[kind] then
    -- The engine's changeCard preserves custom fields on the replacement card.
    -- Keep the room and claim state server-side, keyed by the shared token.
    local token = {}
    card[conversionKey] = token
    conversions[token] = { room = room, kind = kind }
  end
end

local function getConversion(room, card)
  local entry = card and conversions[card[conversionKey]]
  if entry and entry.room == room and not entry.claimed then return entry end
end

function M.availableMark(room, card)
  local entry = getConversion(room, card)
  return entry and entry.kind
end

--- Preserve the same spent mark when an effect passes this card to another use.
function M.inherit(room, source, card)
  if not getConversion(room, source) or not card:isRuleVirtual() then return false end
  card[conversionKey] = source[conversionKey]
  return true
end

--- Return the eligible physical components for a normal card acquisition.
function M.materials(room, card, areas, requireAll)
  if not card then return {} end
  local allowed = room:getSubcardsByRule(card, areas or processing)
  if requireAll and #allowed ~= #Card:getIdList(card) then return {} end
  return allowed
end

function M.canObtain(room, card, options)
  if M.availableMark(room, card) then return true end
  options = options or {}
  return #M.materials(room, card, options.areas, options.requireAll) > 0
end

--- Obtain/give this card's available components, or transfer its spent mark.
--- Returns success and the physical IDs, which are empty for a mark transfer.
function M.obtain(room, player, card, options)
  if not player or player.dead then return false, {} end
  local entry = getConversion(room, card)
  if entry then
    -- Reserve it before grant-triggered events can attempt to recover it again.
    entry.claimed = true
    grants[entry.kind](room, player)
    return true, {}
  end
  options = options or {}
  local ids = M.materials(room, card, options.areas, options.requireAll)
  if #ids == 0 then return false, ids end
  room:obtainCard(player, ids, options.visible ~= false, options.reason or fk.ReasonJustMove,
    options.proposer, options.skillName)
  return table.find(ids, function(id) return room:getCardOwner(id) == player end) ~= nil, ids
end

function M.installCompanion()
  local companion = Fk.skills["companion_skill&"]
  local onUse = companion.onUse
  function companion:onUse(room, effect, ...)
    local hadMark = Modes.inRoom(room) and effect.from:getMark("@!!companion") > 0
    local use = onUse(self, room, effect, ...)
    if hadMark and type(use) == "table" and use.card and use.card.trueName == "peach" then
      M.record(room, use.card, "companion")
    end
    return use
  end
end

return M
