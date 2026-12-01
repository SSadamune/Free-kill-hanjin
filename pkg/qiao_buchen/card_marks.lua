-- 不臣篇特定实体手牌效果标记同步（问计、量反、忿傲）。
--
-- 不使用 Room:setCardMark 全员广播，也不带 -turn/-phase 后缀（避免 clearHistory
-- 向无权看手牌的其他客户端广播手牌 ID）。仅当实体牌位于受益者手牌区且对应效果
-- 仍有效时，向牌主本人及当前对该牌合法可见的座位单播可见标记；离手或到期时清除。
local O = require "packages.qiao.pkg.qiao_mode.rules.only_as"
local PrivateMarks = require "packages.qiao.pkg.qiao_mode.rules.private_marks"
local Visibility = require "packages.qiao.pkg.qiao_mode.rules.card_visibility"

local M = {}

M.WENJI_SOURCE = "qiao_wenji-turn"
M.LIANGFAN_SOURCE = "qiao_liangfan_cards-turn"
M.FENAO_PREFIX = "qiao__skill_shuqun072_1:"

M.WENJI_DISPLAY = "@@qiao_wenji_card"
M.LIANGFAN_DISPLAY = "@@qiao_liangfan_card"
M.FENAO_DISPLAY = "@@qiao_fenao_card"

local VIEWERS_TAG = "qiao_buchen_card_mark_viewers"

-- 回合结算只在服务端查实体 ID。房间 tag 不会随玩家标记广播或进入重连包。
function M.trackTurnCard(room, owner, source, id)
  local owners = room:getTag(source) or {}
  owners[owner.id] = owners[owner.id] or {}
  owners[owner.id][id] = true
  room:setTag(source, owners)
  M.syncCard(room, id)
end

function M.hasTurnCard(room, owner, source, id)
  local owners = room:getTag(source)
  return owners ~= nil and owners[owner.id] ~= nil and owners[owner.id][id] == true
end

local DEFS = {
  {
    display = M.WENJI_DISPLAY,
    turn_scoped = true,
    active = function(room, owner, id)
      return M.hasTurnCard(room, owner, M.WENJI_SOURCE, id)
    end,
  },
  {
    display = M.LIANGFAN_DISPLAY,
    turn_scoped = true,
    active = function(room, owner, id)
      return M.hasTurnCard(room, owner, M.LIANGFAN_SOURCE, id)
    end,
  },
  {
    display = M.FENAO_DISPLAY,
    turn_scoped = false,
    active = function(room, owner, id)
      local src = O.getSource(room, M.FENAO_PREFIX .. owner.id)
      return src ~= nil and table.contains(src.cards or {}, id)
    end,
  },
}

local function viewersState(room)
  local state = room:getTag(VIEWERS_TAG)
  if type(state) ~= "table" then
    state = {}
    room:setTag(VIEWERS_TAG, state)
  end
  return state
end

local function allowedViewers(room, owner, id)
  local map, list = {}, {}
  for _, p in ipairs(room.players) do
    if p == owner or p:cardVisible(id) then
      map[p.id] = true
      table.insert(list, p)
    end
  end
  return map, list
end

local function notifyMark(room, card, display, value, players)
  if #players == 0 then return end
  local payload = { card.id, display, value }
  if #room.observers == 0 or room:getSettings("enableObserverViewCard") then
    room:doBroadcastNotify("SetCardMark", payload, players)
    return
  end
  -- ServerPlayer:doNotify 还会转发给挂在该座位的旁观者。禁看手牌时只投递给座位控制端。
  local bytes = cbor.encode(payload)
  for _, seat in ipairs(players) do
    for _, controller in ipairs(seat._observers) do
      if controller:getState() ~= fk.Player_Robot then controller:doNotify("SetCardMark", bytes) end
    end
  end
end

local function applyMark(room, card, display, nextMap, nextPlayers, state)
  local byMark = state[display]
  local prevMap = byMark and byMark[card.id] or nil
  if nextMap == nil then
    if card:getMark(display) ~= 0 then card:setMark(display, 0) end
    if prevMap ~= nil then
      local oldPlayers = {}
      for pid in pairs(prevMap) do
        local p = room:getPlayerById(pid)
        if p then table.insert(oldPlayers, p) end
      end
      byMark[card.id] = nil
      if next(byMark) == nil then state[display] = nil end
      notifyMark(room, card, display, 0, oldPlayers)
    end
    return
  end

  card:setMark(display, 1)
  byMark = byMark or {}
  state[display] = byMark
  local added, removed = {}, {}
  for _, p in ipairs(nextPlayers) do
    if not (prevMap and prevMap[p.id]) then table.insert(added, p) end
  end
  if prevMap then
    for pid in pairs(prevMap) do
      if not nextMap[pid] then
        local p = room:getPlayerById(pid)
        if p then table.insert(removed, p) end
      end
    end
  end
  byMark[card.id] = nextMap
  notifyMark(room, card, display, 0, removed)
  notifyMark(room, card, display, 1, added)
end

function M.syncCard(room, id, expireTurn)
  if room == nil or type(id) ~= "number" or id == 0 then return end
  local card = Fk:getCardById(id, true)
  if card == nil or card:isVirtual() then return end
  local owner = room:getCardOwner(id)
  local inHand = owner ~= nil and room:getCardArea(id) == Card.PlayerHand
  local state = viewersState(room)
  for _, def in ipairs(DEFS) do
    local isActive = inHand and not (expireTurn and def.turn_scoped) and def.active(room, owner, id)
    if isActive then
      local map, list = allowedViewers(room, owner, id)
      applyMark(room, card, def.display, map, list, state)
    else
      applyMark(room, card, def.display, nil, nil, state)
    end
  end
end

function M.syncCards(room, ids, expireTurn)
  local seen = {}
  for _, id in ipairs(ids or {}) do
    if not seen[id] then
      seen[id] = true
      M.syncCard(room, id, expireTurn)
    end
  end
end

function M.refreshMoves(room, moves)
  local ids = {}
  for _, move in ipairs(moves or {}) do
    for _, info in ipairs(move.moveInfo or {}) do
      table.insert(ids, info.cardId)
    end
  end
  M.syncCards(room, ids, false)
end

function M.refreshTracked(room, expireTurn)
  if room == nil then return end
  if expireTurn then
    room:setTag(M.WENJI_SOURCE, nil)
    room:setTag(M.LIANGFAN_SOURCE, nil)
  end
  local state = viewersState(room)
  local ids = {}
  for _, byMark in pairs(state) do
    for id in pairs(byMark) do table.insert(ids, id) end
  end
  for _, p in ipairs(room.players) do
    for _, id in ipairs(p:getCardIds(Player.Hand)) do table.insert(ids, id) end
  end
  M.syncCards(room, ids, expireTurn)
end

local function filterSnapshot(room, snapshot, viewer, observing)
  local manager = snapshot.card_manager
  local state = room:getTag(VIEWERS_TAG)
  if not manager or not manager.card_marks or not state or not next(state) then return end
  local canViewHand = viewer and (not observing or room:getSettings("enableObserverViewCard"))
  local marks = cbor.decode(manager.card_marks)
  for display, cards in pairs(state) do
    for id in pairs(cards) do
      if marks[id] and not (canViewHand and viewer:cardVisible(id)) then
        marks[id][display] = nil
        if not next(marks[id]) then marks[id] = nil end
      end
    end
  end
  manager.card_marks = next(marks) and cbor.encode(marks) or nil
end

function M.install(room)
  if room.qiaoBuchenCardMarksInstalled then return end
  room.qiaoBuchenCardMarksInstalled = true
  PrivateMarks.registerSnapshotFilter(room, filterSnapshot)
  local broadcast = room.doBroadcastNotify
  function room:doBroadcastNotify(command, data, players)
    broadcast(self, command, data, players)
    local tracked = self:getTag(VIEWERS_TAG)
    if not tracked or not next(tracked) then return end
    if command == "SetPlayerMark" and (data[2] == Visibility.WUDU_OPEN or data[2] == Visibility.ZHAORAN_OPEN) then
      M.syncCards(self, self:getPlayerById(data[1]):getCardIds(Player.Hand))
    elseif command == "SetCardMark" and data[2] == Visibility.XIYUAN_OPEN then
      M.syncCard(self, data[1])
    elseif command == "AddBuddy" or command == "RmBuddy" then
      M.syncCards(self, self:getPlayerById(data[2]):getCardIds(Player.Hand))
    end
  end
end

Fk:loadTranslationTable {
  [M.WENJI_DISPLAY] = "问计",
  [M.LIANGFAN_DISPLAY] = "量反",
  [M.FENAO_DISPLAY] = "忿傲",
}

return M
