-- Real mode initialization. Upstream regressions use scripted input; HanJin uses
-- real Request replies and independent test content. Both pause before automatic turns.
local M = {}
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local pairsForSeats = {
  { "hs__caocao", "hs__xiahoudun" },
  { "hs__simayi", "hs__zhangliao" },
  { "hs__liubei", "hs__guanyu" },
  { "hs__zhangfei", "hs__zhaoyun" },
  { "hs__sunquan", "hs__ganning" },
  { "hs__zhouyu", "hs__huanggai" },
  { "hs__lvbu", "hs__diaochan" },
  { "hs__yuanshao", "hs__yanliangwenchou" },
}

-- The native backend dispatches requests on the online controller's own socket.
-- FkTest also puts reply queues on other seats, which share no such client.
local function sendSingleClientRequest(controller, ...)
  if controller:getId() == ClientInstance.client:getSelf():getId() and controller:getState() == fk.Player_Online then
    return fk.ServerPlayer.doRequest(controller, ...)
  end
end

local function useBlankOpening(logic, kingdoms)
  local selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
  local choose = logic.chooseGenerals
  function logic:chooseGenerals()
    local room = self.room
    local originalAsk = selection.ask
    local originalDebug = room.settings.ziqiao_debug_mode
    room.settings.ziqiao_debug_mode = true
    selection.ask = function(askingRoom, players, ...)
      if askingRoom ~= room then return originalAsk(askingRoom, players, ...) end
      local answers = {}
      for seat, player in ipairs(players) do
        local kingdom = assert(kingdoms[seat], "Missing blank kingdom for seat " .. seat)
        local prefix = "ziqiao_test__" .. kingdom
        answers[player] = { prefix .. "_1", prefix .. "_2" }
      end
      return answers
    end
    local ok, err = pcall(choose, self)
    selection.ask = originalAsk
    room.settings.ziqiao_debug_mode = originalDebug
    if not ok then error(err, 0) end
  end
end

function M.createRoom(options)
  options = options or {}
  local modeName = options.mode or "new_heg_mode"
  if Modes.isHanjin(modeName) then __dofile("../../../tests/support/ziqiao_content.lua") end
  local mode = assert(Fk.game_modes[modeName], "Install hegemony first")
  local originalLogic = mode.logic
  local logic = originalLogic():subclass("ZiqiaoHegTestLogic")
  if options.blankKingdoms then useBlankOpening(logic, options.blankKingdoms) end
  function logic:action()
    self:trigger(fk.GamePrepared)
    GameEvent.DrawInitial:create(DrawInitialData:new({ who = self.room.players })):exec()
    if options.blankKingdoms then
      for _, player in ipairs(self.room.players) do
        player:revealGeneral(false, true)
        player:revealGeneral(true, true)
      end
    end
    self.room:setTag("ziqiao_test_ready", true)
    while true do
      local fn = coroutine.yield("__handleRequest")
      if not fn then break end
      fn()
    end
  end

  local backend = options.backend or FkTest.createFakeRoom({ 1, 2, 3, 4, 5, 6, 7, 8 })
  -- Match the native Room API; data belongs to this backend, never to a process global.
  function backend:getSessionData() return self._session_data or "{}" end
  function backend:setSessionData(data) self._session_data = data end
  backend:getOwner()._fake_router = ClientInstance.client
  for _, controller in fk.qlist(backend:getPlayers()) do
    if controller.doRequest == fk.ServerPlayer.doRequest then controller.doRequest = sendSingleClientRequest end
  end
  backend._settings = cbor.encode {
    gameMode = modeName, generalNum = 5, generalTimeout = 1, luckTime = 0,
    disabledPack = {}, disabledGenerals = {}, enableFreeAssign = false,
    enableDeputy = true, notBanToFourKingdoms = true,
    watchNextDeputy = false, revealAllOnStart = false,
  }
  if options.settings then
    local settings = cbor.decode(backend._settings)
    for key, value in pairs(options.settings) do settings[key] = value end
    backend._settings = cbor.encode(settings)
  end
  local room = Room:new(backend)
  room._test_disable_delay = true
  room.notify_max = 100000 -- Avoid scheduler throttling during deterministic setup.
  if not options.realSelection then
    function room:askToChooseIniticalGeneral(player, params)
      assert(params.isHeg and params.needDeputy, "Must use the real national-war selection flow")
      local choices, extra = {}, {}
      for seat, p in ipairs(self.players) do
        local pair = pairsForSeats[seat]
        for _, name in ipairs(pair) do assert(Fk.generals[name], "Missing general: " .. name) end
        choices[p] = table.simpleClone(pair)
        extra[p] = { kingdom = Fk.generals[pair[1]].kingdom }
      end
      return choices, extra
    end
  end
  if options.configure then options.configure(room) end
  FkTest.room = room
  mode.logic = function() return logic end
  RoomInstance = room
  local ok, err = pcall(function() room:resume("request_timer") end)
  RoomInstance = nil
  mode.logic = originalLogic
  assert(ok, err)
  if options.allowPendingSetup and not room:getTag("ziqiao_test_ready") then return room end
  assert(room:getTag("ziqiao_test_ready"), "National-war setup did not reach the test loop")
  for _, p in ipairs(room.players) do FkTest.cleanNextReplies(p) end
  return room
end

function M.initRoom() return M.createRoom() end
function M.initZiqiaoRoom() return M.createRoom { mode = "ziqiao_heg_mode", realSelection = true } end

-- Tests reading the live client handler must assign the acting general to its seat.
function M.initZiqiaoRoomWithClientFirst()
  return M.createRoom { mode = "ziqiao_heg_mode", realSelection = true, configure = function(room)
    local shuffle = room.shuffleTable
    function room:shuffleTable(list)
      shuffle(self, list)
      if list == self.players then
        local client = self:getPlayerById(ClientInstance.client:getSelf():getId())
        local seat = table.indexOf(list, client)
        list[1], list[seat] = client, list[1]
      end
    end
  end }
end

--- Start a real HanJin room with known blank pairs when the test starts after selection.
--- Supply one kingdom for each seat. Keep every faction available so the normal
--- opening can resolve the substituted replies without changing their factions.
function M.initBlankZiqiaoRoom(kingdoms)
  return M.createRoom {
    mode = "ziqiao_heg_mode", realSelection = true, blankKingdoms = kingdoms,
    settings = { ziqiao_faction_ban_enabled = false },
  }
end

--- 按正常 PlayCard 回包使用实体牌。用于区分空闲出牌与效果直接用牌。
function M.playCard(room, player, card, targets)
  local use = room:handleUseCardReply(player, { card = card.id, targets = table.map(targets or {}, Util.IdMapper) })
  if use then room:useCard(use) end
  return use
end

M.clearRoom = FkTest.clearRoom
return M
