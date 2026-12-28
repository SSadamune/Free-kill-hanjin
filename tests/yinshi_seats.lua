local support = __dofile("../../../tests/support/hegemony.lua")
local H = require "packages.qiao.pkg.qiao_yinshi.catalog"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.selection"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local guest = "qiao_heg__han001"

Testqiao_yinshi_seats = { tearDown = support.clearRoom }

local function ids(players) return table.map(players, Util.IdMapper) end
local function extra(flow, p) return flow.req.data[p.id].component.model.prop.extraData.yinshi end
local function act(flow, p, action)
  flow.room:handleUpdateMini(p.id, { p.id, "updatemini", "yinshi", action })
  lu.assertIs(flow.room.current_request, flow.req)
  return extra(flow, p)
end

-- 原生测试入口默认保留通用客户端。两位真人按真实入房消息切换到本模式客户端。
local function inView(view, fn, ...)
  local c, p, r = ClientInstance, Self, RoomInstance
  ClientInstance, Self, RoomInstance = view.client, view.me, nil
  local ok, err = pcall(fn, ...)
  view.client, view.me = ClientInstance, Self
  ClientInstance, Self, RoomInstance = c, p, r
  if not ok then error(err, 0) end
end

local function connect(backend, index)
  local native, socket = backend.players[index], FkTest.createFakeClient()
  local view = { client = Client:new(socket) }
  local function dispatch(command, data, request)
    inView(view, ClientCallback, socket, command, data, request)
  end
  function socket:notifyUI(command, data)
    if command == "CustomDialog" and data.component and data.component.model.prop.extraData.yinshi then
      view.draft = data.component.model.prop
    elseif command == "UpdateMiniGame" and data[1] == "yinshi" then
      view.update = data[2].yinshi
    end
  end
  dispatch("Setup", cbor.encode { native:getId(), native:getScreenName(), native:getAvatar() })
  dispatch("EnterRoom", cbor.encode { #backend.players, 15, cbor.decode(backend:settings()) })
  for _, other in ipairs(backend.players) do
    if other ~= native then
      dispatch("AddPlayer", cbor.encode { other:getId(), other:getScreenName(), other:getAvatar() })
    end
  end
  function native:doNotify(command, data) dispatch(command, data, false) end
  function native:doRequest(command, data) dispatch(command, data, true) end
  return view
end

-- 固定指定隐士落点。保留原生牌堆、选将请求、轮询与双将校验。
local function play(spec, check)
  local flow = { queued = {}, updates = {}, logs = {}, draw = {}, after = {}, turns = {}, stages = {} }
  local width = spec.guest and 6 or 7
  local special = { [H.ys001] = { 4, width } }
  if spec.early then special[H.ys003] = { spec.early, 6 } end
  if spec.running then special[H.ys004] = { 6, 7 } end
  if spec.jikang then special[H.ys006] = { 6, 7 } end
  local action = Fk.game_modes[Modes.collection].logic().action
  local backend = FkTest.createFakeRoom({ 1, 2, 3, 4, 5, 6, 7, 8 })
  if spec.bots then
    for i = 2, 8 do backend.players[i]:setState(fk.Player_Robot) end
  end

  local room = support.createRoom {
    mode = Modes.collection, backend = backend, realSelection = true, allowPendingSetup = true,
    settings = {
      qiao_faction_ban_enabled = false, qiao_candidate_han = not spec.guest,
      _mode = { qiao_offer_count = width, generalTimeout = 60 },
    },
    configure = function(r)
      if spec.full then
        flow.ownerView, flow.otherView = connect(backend, 1), connect(backend, 6)
      end
      local make, shuffle, focus, log = r.makeGeneralPile, r.shuffleTable, r.notifyMoveFocus, r.sendLog
      function r:makeGeneralPile()
        make(self)
        self.general_pile = table.filter(self.general_pile, function(name)
          return special[name] or (spec.guest and name == guest)
            or (name:match("^qiao_test__[a-z]+_%d+$") and Fk.generals[name].kingdom ~= "wild")
        end)
      end
      function r:shuffleTable(list)
        if list == self.players then
          list[1], list[4] = list[4], list[1]
        elseif spec.guest and self:getBanner("all_kingdoms") and #list >= 48 and table.contains(list, guest) then
          -- 发框器先从前端预留各两张，再从尾部逐人发其余位置。刘协落在六号位第三格。
          table.removeOne(list, guest)
          table.sort(list)
          table.insert(list, #list + 1 - 5 * (width - 2), guest)
        elseif H.code(list[1]) and type(list[#list]) == "number" then
          flow.reserve = spec.jikang
          for name, pos in pairs(special) do
            local i, j = table.indexOf(list, name), #list - (pos[1] - 1) * width - pos[2] + 1
            assert(i > 0)
            list[i], list[j] = list[j], list[i]
          end
        elseif flow.reserve then
          flow.reserve = nil
          local pair = assert(Selection.firstLegalPair(self, list))
          table.removeOne(list, pair.main)
          table.removeOne(list, pair.deputy)
          table.insert(list, pair.deputy)
          table.insert(list, pair.main)
        elseif #list == width and type(list[1]) == "string" and list[1]:startsWith("qiao_test__") then
          -- 保留发框器预留在前两格的合法组合。
        else
          shuffle(self, list)
        end
      end
      if spec.running then
        local pick = r.tableRandomPick
        function r:tableRandomPick(list, n)
          if flow.req and self.current_request == flow.req and list == self.draw_pile then
            return table.slice(table.filter(list, function(id)
              return Fk:getCardById(id).type ~= Card.TypeBasic
            end), 1, n + 1)
          end
          return pick(self, list, n)
        end
      end
      function r:sendLog(entry, ...)
        if entry.type == "#qiao-zhaoshi" then table.insert(flow.logs, entry.from) end
        return log(self, entry, ...)
      end
      function r:notifyMoveFocus(players, command, timeout)
        local req = self.current_request
        if command == "AskForGeneral" and req and req.command == "CustomDialog" and not flow.req then
          flow.req, flow.old, flow.room = req, table.simpleClone(self.players), self
          self._test_disable_delay = false
          for _, p in ipairs(req.players) do
            local controller, notify = p.serverplayer, p.serverplayer.doNotify
            local wait = controller.waitForReply
            function controller:waitForReply(ms)
              if r.current_request ~= req then return wait(self, ms) end
              return flow.queued[p.id] or "__notready"
            end
            function controller:doNotify(cmd, data)
              if cmd == "UpdateMiniGame" then
                local message = cbor.decode(data)
                if message[1] == "yinshi" then flow.updates[p.id] = message[2].yinshi end
              end
              return notify(self, cmd, data)
            end
          end
          if spec.full then self.logic.action = action end
          local trigger = self.logic.trigger
          function self.logic:trigger(event, target, data, ...)
            if event == fk.DrawInitialCards then table.insert(flow.draw, target.id)
            elseif event == fk.AfterDrawInitialCards then table.insert(flow.after, target.id)
            elseif event == fk.GameStart then flow.first = target.id
            elseif event == fk.RoundStart and self.room:getBanner("RoundCount") == 2 then
              flow.nextRound = target.id
              self.room:yield()
            elseif event == fk.TurnStart then table.insert(flow.turns, target.id)
            elseif event == fk.EventPhaseStart and target.phase == Player.Play then
              table.insert(flow.stages, self.room.current.id)
            end
            return trigger(self, event, target, data, ...)
          end
        elseif command == "AskForLuckCard" then
          flow.regular = ids(req.players)
        end
        return focus(self, players, command, timeout)
      end
    end,
  }
  lu.assertNotNil(flow.req)
  lu.assertIs(room.current_request, flow.req)
  local prior = RoomInstance
  RoomInstance = room
  local ok, err = xpcall(check, debug.traceback, flow, flow.old[4], flow.old[6])
  RoomInstance = prior
  if not ok then error(err, 0) end
end

local function answer(flow, player, names)
  flow.queued[player.id] = cbor.encode(names)
  flow.room:resume("reply")
  lu.assertIs(flow.room.current_request, flow.req)
  lu.assertEquals(flow.req.result[player.id], names)
end

local function finish(flow)
  for _, p in ipairs(flow.old) do
    if not flow.queued[p.id] then flow.queued[p.id] = cbor.encode(flow.req.default_reply[p.id]) end
  end
  flow.room._test_disable_delay = true
  flow.room:resume("reply")
  lu.assertTrue(flow.nextRound ~= nil or flow.room:getTag("qiao_test_ready") == true)
  lu.assertNil(flow.room.qiaoOpeningHands)
end

function Testqiao_yinshi_seats:testEarlyHandThenRotateAndPlayFirstRound()
  play({ early = 4, full = true }, function(f, owner, other)
    lu.assertEquals(owner.seat, 4)
    local before = table.simpleClone(f.req.data[other.id].component.model.prop.generals)
    local observer = FkTest.createFakePlayer(99)
    function f.room.room:hasObserver(p) return p == observer end
    function observer:doNotify(cmd, data)
      if cmd == "ArrangeSeats" then f.publicSeats = cbor.decode(data) end
      if cmd == "UpdateMiniGame" or cmd == "CustomDialog" then f.leak = true end
    end
    table.insert(f.room.observers, { owner.id, observer, 99 })
    local early = act(f, owner, "ys003")
    lu.assertEquals(#early.opening.hand, 4)
    lu.assertTrue(table.contains(early.actions, "ys001"))
    local opening = table.simpleClone(early.opening.hand)
    lu.assertEquals(f.ownerView.update.opening.hand, opening)
    lu.assertNil(f.otherView.update)
    lu.assertNil(f.leak)
    inView(f.ownerView, function()
      for _, id in ipairs(opening) do lu.assertTrue(Self:cardVisible(id)) end
    end)
    inView(f.otherView, function()
      for _, id in ipairs(opening) do lu.assertFalse(Self:cardVisible(id)) end
    end)
    for _, p in ipairs(f.old) do
      if p ~= owner then
        lu.assertNil(extra(f, p).opening)
        for _, id in ipairs(opening) do lu.assertFalse(p:cardVisible(id)) end
      end
    end
    local update = act(f, owner, "ys001")
    lu.assertEquals(update.opening.hand, opening)
    lu.assertEquals(f.logs, { owner.id })
    local seats = {}
    for i = 1, 8 do
      local p = f.old[(i+2)%8+1]
      seats[i] = p.id
      lu.assertEquals({ p.seat, p.next.id }, { i, f.old[(i+3)%8+1].id })
      lu.assertEquals(f.updates[p.id].seat, i)
      lu.assertTrue(f.updates[p.id].rotated)
      lu.assertEquals(f.ownerView.client:getPlayerById(p.id).seat, i)
    end
    lu.assertEquals(f.req.data[other.id].component.model.prop.generals, before)
    lu.assertEquals(ids(f.room.players), seats)
    lu.assertEquals(f.publicSeats, seats)
    lu.assertNil(f.leak)
    for _, view in ipairs({ f.ownerView, f.otherView }) do
      lu.assertEquals(ids(view.client.players), seats)
      lu.assertEquals(ids(view.client.alive_players), seats)
      lu.assertEquals(view.me.seat, view.update.seat)
    end
    lu.assertNil(f.otherView.update.opening)
    f.ownerView.draft = nil
    f.room:playerReconnect(owner.id)
    lu.assertEquals(f.ownerView.draft.extraData.yinshi.opening.hand, opening)
    lu.assertEquals(f.ownerView.me:getCardIds("h"), opening)
    lu.assertEquals(f.ownerView.me.seat, 1)
    lu.assertNil(f.leak)
    lu.assertIs(f.room.current, owner)
    local pair = f.req.default_reply[owner.id]
    local reversed = { pair[2], pair[1] }
    f.queued[owner.id] = cbor.encode(reversed)
    finish(f)
    lu.assertEquals({ owner:getMark("__heg_general"), owner:getMark("__heg_deputy") }, reversed)
    lu.assertEquals(ids(f.room.alive_players), seats)
    lu.assertEquals(f.draw, seats)
    lu.assertEquals(f.after, seats)
    lu.assertEquals(f.regular, { seats[7], seats[8] })
    lu.assertEquals({ f.first, f.nextRound }, { owner.id, owner.id })
    lu.assertEquals(ids(f.ownerView.client.alive_players), seats)
    lu.assertEquals(ids(f.otherView.client.alive_players), seats)
    lu.assertEquals(f.turns, seats)
    lu.assertEquals(f.stages, seats)
  end)
end

function Testqiao_yinshi_seats:testConfirmedOtherClosesRotationBeforeRequestFinishes()
  play({}, function(f, owner, other)
    local pair = f.req.default_reply[other.id]
    local submitted = { pair[2], pair[1] }
    answer(f, other, submitted)
    lu.assertFalse(table.contains(extra(f, owner).actions, "ys001"))
    lu.assertFalse(table.contains(f.updates[owner.id].actions, "ys001"))
    local denied = act(f, owner, "ys001")
    lu.assertFalse(denied.rotated)
    lu.assertNil(denied.removed[H.ys001])
    lu.assertEquals(ids(f.room.players), ids(f.old))
    finish(f)
    lu.assertEquals({ other:getMark("__heg_general"), other:getMark("__heg_deputy") }, submitted)
    lu.assertEquals(f.logs, {})
  end)
end

function Testqiao_yinshi_seats:testInvalidReplyLeavesRotationOpen()
  play({ early = 2 }, function(f, owner, other)
    local early = f.old[2]
    lu.assertEquals(act(f, early, "ys003").opening.luck, 0)
    local name = f.req.default_reply[other.id][1]
    answer(f, other, { name, name })
    lu.assertTrue(act(f, owner, "ys001").rotated)
    lu.assertEquals(extra(f, early).opening.luck, 1)
    lu.assertEquals(act(f, early, "luck").opening.luck, 0)
    finish(f)
    lu.assertEquals(f.regular, { f.old[3].id })
    lu.assertTrue(table.contains(f.room:getTag("qiao_selection_fallbacks"), other.id))
  end)
end

function Testqiao_yinshi_seats:testBotsDoNotCloseBeforeOnlinePlayer()
  play({ bots = true }, function(f, owner)
    lu.assertEquals(owner.serverplayer:getState(), fk.Player_Online)
    for _, p in ipairs(f.old) do lu.assertNil(f.req.result[p.id]) end
    lu.assertTrue(act(f, owner, "ys001").rotated)
    finish(f)
    lu.assertIs(f.room.current, owner)
  end)
end

-- 验证先手窗口和最终配将采用同一合法性规则。用反选区分直接采用回包和超时默认。
local function premature(flow, owner, other)
  local original = table.simpleClone(flow.req.default_reply[other.id])
  lu.assertEquals(#original, 2)
  local reversed = { original[2], original[1] }
  answer(flow, other, reversed)
  lu.assertTrue(act(flow, owner, "ys001").rotated)
  finish(flow)
  lu.assertEquals({ other:getMark("__heg_general"), other:getMark("__heg_deputy") }, original)
end

function Testqiao_yinshi_seats:testConfirmWithoutRenwoClosesBothSkills()
  play({ jikang = true }, function(f, owner, other)
    lu.assertTrue(table.contains(extra(f, other).actions, "ys006"))
    local pair = f.req.default_reply[other.id]
    local submitted = { pair[2], pair[1] }
    answer(f, other, submitted)
    lu.assertFalse(table.contains(extra(f, owner).actions, "ys001"))
    f.room:handleUpdateMini(other.id, { other.id, "updatemini", "yinshi", "ys006" })
    finish(f)
    lu.assertFalse(H.renwo(other))
    lu.assertEquals({ other:getMark("__heg_general"), other:getMark("__heg_deputy") }, submitted)
  end)
end

function Testqiao_yinshi_seats:testRunningQianshiCannotSubmitFinalPair()
  play({ early = 6, running = true }, function(f, owner, other)
    act(f, other, "ys003")
    act(f, other, "ys004")
    lu.assertTrue(act(f, other, "qianshi").opening.running)
    premature(f, owner, other)
  end)
end

function Testqiao_yinshi_seats:testGuestRedrawDoesNotConfirmGenerals()
  play({ guest = true }, function(f, owner, other)
    local function offered()
      return f.req.data[other.id].component.model.prop.generals
    end
    lu.assertEquals(offered()[3], guest)
    f.room:handleUpdateMini(other.id, { other.id, "updatemini", "redraw", "3", guest })
    local after = table.simpleClone(offered())
    lu.assertNotEquals(after[3], guest)
    lu.assertNil(f.req.result[other.id])
    lu.assertTrue(act(f, owner, "ys001").rotated)
    lu.assertEquals(offered(), after)
    lu.assertEquals(extra(f, other).seat, 3)
    finish(f)
    lu.assertEquals(f.logs, { owner.id })
  end)
end

return { name = "qiao_yinshi_seats" }
