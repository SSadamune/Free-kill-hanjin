-- 五名选将阶段隐士、客将重抽与双将确认共享一次 Request。
-- 只有有效双将回包关闭〖肇始〗；预置的默认组合、浏览和中途操作均不算确认。
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local Offers = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.offers"
local Opening = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.opening"
local Visibility = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_visibility"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local M = { deal = Offers.deal }

local function live(state, player)
  return state and state.yinshi and state.req.result[player.id] == nil
end

local function validReply(player, state, reply)
  if type(reply) ~= "table" then return false end
  local opening = Opening.view(player.room, player)
  if opening and opening.running then return false end
  local names = Selection.decode(reply)
  if #names ~= 2 then return false end
  local result = Selection.validate(player.room, state.offers[player], names, state.kingdom, player)
  return result ~= nil and not result.fallback
end

local function canRotate(player, state)
  if state.session.confirmed or state.session.rotated then return false end
  if state.kingdom and player.room:getSettings("gameMode") ~= Modes.free then return false end
  for _, other in ipairs(state.session.players) do
    if other ~= player and validReply(other, state.session.states[other], state.req.result[other.id]) then
      return false
    end
  end
  return true
end

local function actions(player, state, opening)
  local available = table.simpleClone(opening and opening.actions or {})
  if opening and opening.running then return available end
  for _, name in ipairs(state.offers[player]) do
    local code = Hermit.code(name)
    if code == "ys001" and canRotate(player, state) or code == "ys002" or code == "ys003" or code == "ys006"
      or code == "ys004" and not (opening and opening.fixed) then table.insert(available, code) end
  end
  if not Offers.canPair(player, state) then table.insert(available, "reforge") end
  return available
end

local function updateSlots(player, state)
  local index = 1
  for slot, previous in ipairs(state.slots) do
    if not state.removed[previous] then
      state.slots[slot] = assert(state.offers[player][index], "Missing active general slot")
      index = index + 1
    end
  end
end

local function personalFactions(player, state, extra)
  if not (table.contains(state.offers[player], Hermit.ys006) or Hermit.renwo(player)) then return end
  local room = player.room
  local faces, legal, blocked = {}, {}, {}
  local function add(name)
    local usable = Guest.factionsOf(room, name, player)
    legal[name] = Guest.resolvedFactions(usable)
    if Hermit.code(name) then return end
    if not usable and not extra.freeAssign then blocked[name] = true end
    local entry = Guest.personal(room, name, false)
    if not entry or entry.wild then return end
    local factions = table.simpleClone(entry.kingdoms)
    if Guest.replacementEnabled(room) then
      table.insertTableIfNeed(factions, Guest.guestKingdoms(name))
    end
    faces[name] = factions
  end
  for _, name in ipairs(state.offers[player]) do add(name) end
  for name in pairs(extra.pairing) do add(name) end
  extra.yinshi.factions = faces
  -- 牌面保留全部客籍字样，效忠提示只能按本人可选的势力筛选。
  extra.yinshi.legalFactions = legal
  extra.yinshi.blocked = blocked
end

function M.refresh(player, state, send, reason)
  local room, list = player.room, state.offers[player]
  local data = Selection.askData(room, list, state.failed, state.kingdom, player.seat, player)
  data.component.url = Selection.redraw_url
  local prop = data.component.model.prop
  local extra = prop.extraData
  local opening = Opening.view(room, player)
  updateSlots(player, state)
  prop.generals = table.simpleClone(state.slots)
  extra.offers = table.simpleClone(state.slots)
  extra.yinshi = {
    removed = table.simpleClone(state.removed), seat = player.seat,
    -- 中途更新只发送 extraData，获配势力的标题还需同步新座次。
    prompt = state.kingdom and prop.prompt,
    rotated = state.session.rotated, renwo = Hermit.renwo(player), opening = opening,
    actions = actions(player, state, opening), exchange = Offers.exchangeable(player, state),
    reason = reason,
  }
  personalFactions(player, state, extra)
  state.req:setData(player, data)
  local pair = Offers.canPair(player, state)
  state.req:setDefaultReply(player, pair and { pair.main, pair.deputy } or {})
  -- 普通 doNotify 还会发给跟随该座的旁观者。这份数据含私有候选和整手牌。
  if send then Visibility.notifySeats(room, { player }, "UpdateMiniGame", { "yinshi", extra }, nil, true) end
  return data
end

local function allSeats(session)
  for _, p in ipairs(session.players) do
    local state = session.states[p]
    if live(state, p) then M.refresh(p, state, true) end
  end
end

local function rotate(player, state)
  if not canRotate(player, state) then return false end
  if not Offers.consume(player, state, Hermit.ys001) then return false end
  local room, circle = player.room, {}
  for offset = 0, #room.players - 1 do
    table.insert(circle, room.players[(player.seat - 1 + offset) % #room.players + 1])
  end
  room:arrangeSeats(circle)
  if #room.alive_players == #circle then room.alive_players = table.simpleClone(circle) end
  room:setCurrent(player)
  state.session.rotated = true
  room:sendLog { type = "#ziqiao-zhaoshi", from = player.id, toast = true }
  allSeats(state.session)
  return true
end

local function changeSlot(player, state, message)
  local slot, original = tonumber(message[2]), message[3]
  local room = player.room
  local opening = Opening.view(room, player)
  if state.kingdom or (opening and opening.running) then return false end
  if message[1] == "redraw" then return Selection.redrawSlot(player, state, slot, original) end
  if not slot or not original or state.slots[slot] ~= original or state.removed[original] then return false end
  return Offers.assign(player, state, original, message[4])
end

local function operate(player, state, message)
  local room, action = player.room, message[2]
  if message[1] == "redraw" or message[1] == "assign" then return changeSlot(player, state, message) end
  if message[1] ~= "yinshi" or not table.contains(actions(player, state, Opening.view(room, player)), action) then
    return false
  end
  if action == "ys006" then
    if not Offers.consume(player, state, Hermit.ys006) then return false end
    room:setPlayerMark(player, Hermit.mark, 1)
    return true
  elseif action == "ys001" then
    return rotate(player, state)
  elseif action == "ys002" then
    return Offers.humin(player, state, table.slice(message, 3))
  elseif action == "reforge" then
    return Offers.reforge(player, state)
  end
  if not Opening.act(room, player, action) then return false end
  if action == "ys003" or action == "ys004" then return Offers.consume(player, state, Hermit[action]) end
  return true
end

function M.update(player, message)
  local state = player.mini_game_data
  if not live(state, player) or state.busy or type(message) ~= "table" then return false end
  state.busy = true
  local ok = operate(player, state, message)
  state.busy = false
  if not (ok and message[1] == "yinshi" and message[2] == "ys001") then
    M.refresh(player, state, true, not ok and "操作条件已变化，请重新选择" or nil)
  end
  return ok
end

-- 该钩子只包本次多人请求，不改变引擎排队顺序。机器人的超时默认值不会抢先关闭窗口。
function M.begin(room, players, offers, assigned, req)
  local session = { players = table.simpleClone(players), states = {}, rotated = false, confirmed = false }
  local free = Selection.freeAssign(room)
  for _, player in ipairs(players) do
    local state = {
      type = "ziqiao_guest_selection", yinshi = true, req = req, offers = offers, session = session,
      kingdom = assigned and assigned[player], failed = {}, removed = {}, slots = table.simpleClone(offers[player]),
    }
    if free then state.copies, state.spent = {}, {} end
    session.states[player] = state
    player.mini_game_data = state
  end
  for _, player in ipairs(players) do M.refresh(player, session.states[player], false) end
  local check = req._checkReply
  if check and (free or table.find(players, function(p) return table.contains(offers[p], Hermit.ys001) end)) then
    function req:_checkReply(player, useAI)
      local reply = check(self, player, useAI)
      if not session.confirmed and not session.rotated and validReply(player, session.states[player], reply) then
        session.confirmed = true
        -- 调试桌可能中途换入南华老仙，也可能有多名持有者。
        for _, p in ipairs(session.players) do
          if p ~= player and live(session.states[p], p) and table.contains(offers[p], Hermit.ys001) then
            M.refresh(p, session.states[p], true)
          end
        end
      end
      return reply
    end
  end
  return session
end

function M.finish(room, session)
  local answers = {}
  for _, player in ipairs(session.players) do
    local state = session.states[player]
    local reply = state.req:getResult(player)
    -- 先按收到回包时的状态确认。自动重铸后不能让旧回包突然合法。
    local valid = validReply(player, state, reply)
    -- 自选副本可经自由配将回包落将，但不能计入待回收的实体牌。
    state.offers[player] = Hermit.physical(state, state.offers[player])
    if not valid then
      reply = {}
      if not Offers.canPair(player, state) then Offers.reforge(player, state) end
    end
    player.mini_game_data = nil
    Offers.release(room, player)
    answers[player] = Selection.decode(reply)
  end
  room.ziqiaoYinshiReserves = nil
  return answers
end

function M.ask(room, players, offers, assigned)
  local req = Request:new(players, "CustomDialog")
  req.focus_text = "AskForGeneral"
  req.timeout = room:getSettings("generalTimeout") or Selection.defaultTimeout
  local session = M.begin(room, players, offers, assigned, req)
  req:ask()
  return M.finish(room, session)
end

Fk:loadTranslationTable {
  ["#ziqiao-zhaoshi"] = "%from 发动了〖肇始〗，成为新的 1 号位",
  ["#ziqiao-yinshi-reforge"] = "%from 展示了无法组成双将的候选并重铸：%arg",
}
return M
