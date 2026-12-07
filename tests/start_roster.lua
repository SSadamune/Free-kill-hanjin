local support = __dofile("../../../tests/support/hegemony.lua")
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"
local selections = {
  [101] = { "qiao_heg__wu001", "qiao_heg__jin014" },
  [102] = { "qiao_heg__jin006", "qiao_heg__jin018" },
}

local function withClient(view, fn)
  local previousClient, previousSelf, previousRoom = ClientInstance, Self, RoomInstance
  ClientInstance, Self, RoomInstance = view.client, view.player, nil
  local ok, err = pcall(fn)
  view.client, view.player = ClientInstance, Self
  ClientInstance, Self, RoomInstance = previousClient, previousSelf, previousRoom
  if not ok then error(err, 0) end
end

local function dispatch(view, command, data, isRequest)
  withClient(view, function() ClientCallback(view.cpp, command, data, isRequest) end)
end

local function newView()
  local cpp = FkTest.createFakeClient()
  local view = { cpp = cpp, client = Client:new(cpp), allianceNotices = {} }
  function cpp:notifyUI(command)
    if command == "QiaoRobotNamesChanged" then
      view.robotNames = ClientInstance:robotNames()
    end
  end
  return view
end

local function expectedRobotNames(room)
  local expected = {}
  for _, player in ipairs(room.players) do
    if player.id < 0 then
      local preferences = player.ai.personalityAxes
      for _, axis in ipairs({ "tactics", "cooperation", "strategy", "risk", "humanAttitude" }) do
        lu.assertTrue(preferences[axis] >= -1 and preferences[axis] <= 1)
      end
      expected[tostring(player.id)] = Personality.robotName(preferences)
    end
  end
  return expected
end

local function start(backend, views, firstGame)
  return support.createRoom {
    mode = "qiao_heg_mode", backend = backend, realSelection = true,
    settings = { enableFreeAssign = true, generalTimeout = 3 },
    configure = function(room)
      local shuffle = room.shuffleTable
      function room:shuffleTable(list)
        if list ~= self.players then return shuffle(self, list) end
        -- Return to the room with the other human first in the previous seat order.
        -- Keep a robot first in the next game's ArrangeSeats message.
        table.sort(list, function(a, b)
          if a.id > 0 and b.id > 0 then return a.id > b.id end
          return a.id < b.id
        end)
      end
      for index, id in ipairs({ 101, 102 }) do
        local view = views[id]
        local native = backend:getPlayers():at(index - 1)
        if firstGame then
          dispatch(view, "Setup", cbor.encode { id, native:getScreenName(), native:getAvatar() })
          dispatch(view, "EnterRoom", cbor.encode { 6, 15, cbor.decode(backend:settings()) })
          for _, other in ipairs(backend.players) do
            if other ~= native then
              dispatch(view, "AddPlayer", cbor.encode { other:getId(), other:getScreenName(), other:getAvatar() })
            end
          end
        end
        function native:doNotify(command, data) dispatch(view, command, data, false) end
        function native:doRequest(command, data) dispatch(view, command, data, true) end
        function native:waitForReply()
          local request = room.current_request
          if request and request.command == "CustomDialog" and request.focus_text == "AskForGeneral" then
            return cbor.encode(selections[id])
          end
          return "__cancel"
        end
      end
    end,
  }
end

Teststart_roster = {}

function Teststart_roster:testRobotNameEncodesTheFiveAxesInOrder()
  lu.assertEquals(Personality.robotName {
    tactics = -1, cooperation = 0.75, strategy = 0, risk = -0.5, humanAttitude = 1,
  }, "人工智障0d84f号")

  for index, digit in ipairs({ "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f" }) do
    local value = 2 * (index - 1) / 15 - 1
    lu.assertEquals(Personality.robotName {
      tactics = value, cooperation = value, strategy = value, risk = value, humanAttitude = value,
    }, "人工智障" .. string.rep(digit, 5) .. "号")
  end
end

function Teststart_roster:testBothClientsKeepTheirOwnViewWhenTheServerRestartsWithRobots()
  local views = {}
  for id in pairs(selections) do
    local view = newView()
    views[id] = view
    local notify = view.cpp.notifyUI
    function view.cpp:notifyUI(command, data)
      notify(self, command, data)
      if command == "StartGame" then
        table.insert(view.allianceNotices, command)
        lu.assertEquals(#ClientInstance.players, 6)
        lu.assertEquals(ClientInstance.players[1].id, id)
        for _, player in ipairs(ClientInstance.players) do
          lu.assertNil(player.next)
          lu.assertEquals(type(ClientInstance:skillStates(player.id)), "table")
        end
      elseif command == "AddSkill" and data[1] == id and data[2] == "qiao__alliance" then
        table.insert(view.allianceNotices, data[2])
      end
    end
  end

  local previousRoom = FkTest.room
  local ok, err = pcall(function()
    local ids = { 101, 102, -11, -12, -13, -14 }
    local room = start(FkTest.createFakeRoom(ids), views, true)
    local firstNames = expectedRobotNames(room)
    for _, view in pairs(views) do
      lu.assertEquals(view.allianceNotices, { "StartGame", "qiao__alliance" },
        "合纵按钮需要在等候室切换到对局页面后送达")
      view.allianceNotices = {}
      lu.assertEquals(view.robotNames, firstNames)
      view.robotNames = nil
    end
    FkTest.runInRoom(function() room:gameOver("") end)
    for _, view in pairs(views) do
      withClient(view, ResetClientLua)
      lu.assertEquals(#view.client.players, 2)
    end

    -- The waiting room has received no new AddPlayer notifications for the bots.
    room = start(FkTest.createFakeRoom(ids), views, false)
    local expectedNames = expectedRobotNames(room)
    for _, view in pairs(views) do
      lu.assertEquals(view.allianceNotices, { "StartGame", "qiao__alliance" }, "续局也需重新发送按钮")
      lu.assertEquals(view.robotNames, expectedNames)
    end
    local checked = false
    FkTest.runInRoom(function()
      local duyu = room:getPlayerById(102)
      duyu:revealGeneral(false)
      duyu:revealGeneral(true)
      for id, view in pairs(views) do
        withClient(view, function()
          lu.assertEquals(Self.id, id)
          lu.assertEquals(view.cpp:getSelf():getId(), id)
          lu.assertEquals(table.map(ClientInstance.players, Util.IdMapper), table.map(room.players, Util.IdMapper))
          lu.assertEquals(Self:getCardIds("h"), room:getPlayerById(id):getCardIds("h"))
          lu.assertEquals(ClientInstance:getPlayerById(102).general, selections[102][1])
          lu.assertEquals(ClientInstance:getPlayerById(101).general, "anjiang")
          lu.assertEquals(Self:isFakeSkill("qiao__skill_wu001_1"), id == 101)
          lu.assertEquals(Self:hasShownSkill("qiao__skill_jin006_1"), id == 102)
        end)
      end

      local observer = FkTest.createFakePlayer(103)
      local observerView = newView()
      dispatch(observerView, "Setup", cbor.encode { 103, observer:getScreenName(), observer:getAvatar() })
      function observer:doNotify(command, data) dispatch(observerView, command, data, false) end
      room:tellRoomToObserver(observer)
      lu.assertTrue(observerView.client.settings.isObserver)
      lu.assertEquals(observerView.robotNames, expectedNames)

      local human = room:getPlayerById(101)
      local nativeName = human._splayer:getScreenName()
      human._splayer:setState(fk.Player_Trust)
      views[101].robotNames = nil
      room:playerReconnect(human.id)
      lu.assertEquals(views[101].robotNames, expectedNames)
      lu.assertEquals(expectedRobotNames(room), expectedNames)
      lu.assertEquals(views[101].player.player:getScreenName(), nativeName)

      checked = true
      room:gameOver("")
    end)
    lu.assertTrue(checked)
  end)
  FkTest.room = previousRoom
  if not ok then error(err, 0) end
end

return { name = "start_roster" }
