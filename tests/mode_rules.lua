local support = __dofile("../../../tests/support/hegemony.lua")
local content = __dofile("../../../tests/support/ascension_content.lua")
local H = require "packages.hegemony.util"
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Formation = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_formation"
local OnlyAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
local Qianxi = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.shu019_qianxi"
local Targets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local Variants = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.variants"
local SkillPrelight = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_prelight"
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")

Testmode_rules = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

function Testmode_rules:testWaitingRoomPageOnlyForLiveHanjin()
  local player = {
    getId = function() return 1 end,
    getScreenName = function() return "P1" end,
    getAvatar = function() return "caocao" end,
    getGameData = function() return { at = function() return 0 end } end,
    getTotalGameTime = function() return 0 end,
    setGameData = Util.DummyFunc, addTotalGameTime = Util.DummyFunc,
  }
  local events = {}
  local bridge = {
    getSelf = function() return player end,
    addPlayer = function() return player end,
    notifyUI = function(_, cmd, data)
      table.insert(events, cmd)
      if cmd == "PushPage" then
        lu.assertStrMatches(data.component, "file:///.*packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoRoomPage%.qml")
      end
    end,
  }
  local saved, me = ClientInstance, Self
  local ok, err = pcall(function()
    local client = Client:new(bridge)
    local function enter(mode, replay)
      events = {}
      client.replaying = replay
      -- 与 CreateRoom.qml 一致，内置核心会在进房时将模式禁包并入此列表。
      client.callbacks.EnterRoom(client, { 4, 30, {
        gameMode = mode, disabledPack = {}, disabledGenerals = {},
      } })
      client = ClientInstance
      return events
    end
    lu.assertEquals(enter("ziqiao_free_mode", false), { "PushPage", "EnterRoom" })
    lu.assertEquals(enter("ziqiao_heg_mode", false), { "PushPage", "EnterRoom" })
    lu.assertEquals(enter("ziqiao_heg_mode", true), { "EnterRoom" })
    lu.assertEquals(enter("new_heg_mode", false), { "EnterRoom" })
  end)
  ClientInstance, Self = saved, me
  if not ok then error(err) end
end

function Testmode_rules:testPublicRulesOnlyBroadcastChangedState()
  local room = FkTest.room
  local marks = {
    A.TURNS_MARK, A.WILD_ASCENDED_MARK, A.COMPANION_MARK, A.YINYANG_MARK, A.LORD_DEATH_MARK,
    Commander.SOURCE_MARK, Commander.COST_MARK, "ziqiao_commander_descriptions", OnlyAs.SOURCE_MARK,
    Qianxi.RESTRICTIONS, Formation.FEIYING_MARK, Formation.FEIYING_LAYERS_MARK, Targets.POLICY_MARK,
  }
  local markChanges, bannerChanges = {}, 0
  local discardBanner = "ziqiao_discard_before_turn"
  local broadcast = room.doBroadcastNotify
  function room:doBroadcastNotify(command, data, players)
    if command == "SetPlayerMark" and table.contains(marks, data[2]) then
      table.insert(markChanges, data)
    elseif command == "SetBanner" and data[1] == discardBanner then
      bannerChanges = bannerChanges + 1
    end
    return broadcast(self, command, data, players)
  end

  local actor, target = room.current, room.players[2]
  FkTest.runInRoom(function()
    room.logic:trigger(fk.GameStart, actor, {})
    GameEvent.Turn:create(TurnData:new(actor, "game_rule", {})):exec()
  end)
  -- 君主升变只需公开真实增加的回合计数，弃牌堆首次建立快照。
  lu.assertEquals(markChanges, { { actor.id, A.TURNS_MARK, 1 } })
  lu.assertEquals(bannerChanges, 1)

  FkTest.runInRoom(function()
    Qianxi.addRestriction(room, target, actor, Card.Black)
    markChanges = {}
    GameEvent.Turn:create(TurnData:new(actor, "game_rule", {})):exec()
  end)
  lu.assertItemsEquals(markChanges, { { actor.id, A.TURNS_MARK, 2 }, { target.id, Qianxi.RESTRICTIONS, 0 } })
  lu.assertEquals(bannerChanges, 1)
  lu.assertEquals(target:getMark(Qianxi.RESTRICTIONS), 0)
end

function Testmode_rules:testSkillButtonLabelsKeepActionableAndProtectedSkills()
  local clientClass = Fk:getBoardGame("ziqiao_heg_mode").client_klass
  local cases = {
    { "ziqiao__skill_em_shu001_flag", "六师率义旗", "六师" },
    { "ziqiao__retinue_skill_bingzhou_langqi", "并州狼骑", "并州骑" },
    { "ziqiao__retinue_skill_qingzhou_jingrui", "青州精锐", "青州兵" },
    { "ziqiao__retinue_skill_lujiang_shangjia", "庐江上甲", "庐江兵" },
    { "ziqiao__luminous_pearl_skill", "定澜夜明珠", "夜明珠" },
    { "ziqiao__sihai_liuqian_skill", "四海流钱", "流钱" },
    { "ziqiao__five_elements_fan_skill", "五行鹤翎扇", "五行扇" },
    { "ziqiao__array_summon", "阵法召唤", "阵法召" },
    { "ziqiao__spear_skill", "丈八蛇矛", "丈八矛" },
    { "ziqiao__xuehai_mowangzun_skill", "血海魔王樽", "魔王樽" },
    { "ziqiao__halberd_skill", "方天画戟", "方天戟" },
    { "ziqiao__blade_skill", "青龙偃月刀", "青龙刀" },
    { "ziqiao__triblade_skill", "三尖两刃刀", "三尖刀" },
    { "ziqiao__black_chain_skill", "乌铁锁链", "乌铁链" },
    { "ziqiao__crossbow_skill", "诸葛连弩", "诸葛弩" },
    { "ziqiao__dragon_phoenix_skill", "飞龙夺凤", "龙凤剑" },
    { "ziqiao__shenshou_sizhao_skill", "神授思召", "思召剑" },
    { "ziqiao__xuwang_zhimian_skill", "虚妄之冕", "虚妄冕" },
    { "ziqiao__jinxiu_zhengpao_skill", "锦绣征袍", "锦绣袍" },
    { "ziqiao__zhoujun_lingbingyin_skill", "州郡领兵印", "领兵印" },
    { "ziqiao__retinue_skill_bingzhou_distance", "并州狼骑·距离", false },
    { "ziqiao__retinue_skill_baima_yicong", "白马义从", false },
    { "ziqiao__skill_em_wei001_banner", "霸者求贤状", false },
    { "ziqiao__retinue_skill_bazhenbing_viewas", "八阵兵", "八阵兵" },
    { "ziqiao__retinue_skill_baima_yicong", "白马·义", "白马·义" },
    { "ziqiao__skill_wu011_2", "红颜状态", "红颜状" },
    { "ziqiao__dark_armor_skill", "黑光铠防具", "黑光铠" },
  }
  for _, case in ipairs(cases) do
    local name, full, expected = table.unpack(case)
    lu.assertNotNil(Fk.skills[name], name)
    local info = clientClass.skillButtonInfo(nil, name, full, false)
    lu.assertEquals(info.label, expected, name)
    lu.assertFalse(info.dynamic, name)
  end
  lu.assertEquals(clientClass.skillButtonInfo(nil, "ziqiao__retinue_skill_baima_yicong",
    "白马义从", true).label, "白马义")

  local id = "ziqiao__xuehai_mowangzun_skill"
  local skeleton = Fk.skills[id].skeleton
  local original = skeleton.dynamicName
  skeleton.dynamicName = function() return "新名" end
  local ok, info = pcall(function()
    return clientClass.skillButtonInfo(nil, id, Fk:getSkillName(id, nil, Self), false)
  end)
  skeleton.dynamicName = original
  lu.assertTrue(ok, tostring(info))
  lu.assertEquals(info, { label = "新名", dynamic = true })
end

function Testmode_rules:testStateSkillsCannotPrelightButMixedSkillsCan()
  local room = FkTest.room
  local player = room.players[1]
  local hongyan, mashu = "ziqiao__skill_wu011_2", "ziqiao__skill_shu006_1"
  local paoxiao = "ziqiao__skill_shu003_1"
  lu.assertFalse(SkillPrelight.canPrelight(hongyan))
  lu.assertFalse(SkillPrelight.canPrelight(mashu))
  lu.assertFalse(SkillPrelight.canPrelight("ziqiao__skill_wu017_2"))
  lu.assertFalse(SkillPrelight.canPrelight("ziqiao__skill_jin023_2"))
  lu.assertFalse(SkillPrelight.canPrelight("ziqiao__skill_wei002_3"))
  lu.assertTrue(SkillPrelight.canPrelight("ziqiao__skill_em_han001_1"))
  lu.assertTrue(SkillPrelight.canPrelight("ziqiao__skill_em_han001_3"))
  lu.assertTrue(SkillPrelight.canPrelight(paoxiao))

  FkTest.runInRoom(function()
    skill_test.installBlankGenerals(room, "shu")
    for _, name in ipairs({ hongyan, mashu, paoxiao }) do
      player:addFakeSkill(name)
      room.callbacks.prelight(room, player.id, { "", "prelight", name, "true" })
    end
    player:prelightSkill(Fk.skills[mashu], true)
  end)
  lu.assertFalse(table.contains(player.prelighted_skills, Fk.skills[hongyan]))
  lu.assertFalse(table.contains(player.prelighted_skills, Fk.skills[mashu]))
  lu.assertTrue(table.contains(player.prelighted_skills, Fk.skills[paoxiao]))

  local clientClass = Fk:getBoardGame("ziqiao_heg_mode").client_klass
  local notices = {}
  local client = clientClass:new({
    notifyUI = function(_, command, data) table.insert(notices, { command, data }) end,
  })
  FkTest.runInRoom(function()
    client:notifyUI("AddSkill", { player.id, hongyan, true })
    client:notifyUI("AddSkill", { player.id, paoxiao, true })
    client:notifyUI("LoseSkill", { player.id, hongyan, true })
    -- 这里验证视角尚未切到目标时不发送私有按钮。首座可能正好就是 Self。
    local other = table.find(room.players, function(p) return not Self or p.id ~= Self.id end)
    client:notifyUI("ChangeSelf", other.id)
  end)
  local prelightNotices = table.filter(notices, function(notice)
    return table.contains({ "AddSkill", "LoseSkill", "ZiqiaoRefreshPrelightButtons" }, notice[1])
  end)
  lu.assertEquals(prelightNotices, {
    { "AddSkill", { player.id, hongyan } },
    { "AddSkill", { player.id, paoxiao, true } },
    { "LoseSkill", { player.id, hongyan } },
    { "ZiqiaoRefreshPrelightButtons", {} },
  })
  lu.assertEquals(#table.filter(notices, function(notice)
    return notice[1] == "ZiqiaoPlayerDetailSkillsChanged"
  end), 4)
end

function Testmode_rules:testPrelightFollowsControlledSeatAndAcknowledgesRetries()
  local room = FkTest.room
  local owner, target = room.players[1], room.players[2]
  local name = "ziqiao__skill_shu003_1"
  local skill = Fk.skills[name]
  FkTest.runInRoom(function()
    skill_test.installBlankGenerals(room, "shu")
    local prelight = (room.client_callbacks or room.callbacks).prelight
    local function send(flag)
      prelight(room, owner.id, { owner.id, "prelight", name, flag })
    end
    send("true")
    lu.assertFalse(table.contains(owner.prelighted_skills, skill))
    owner:addFakeSkill(name)
    target:addFakeSkill(name)
    owner:control(target)
    table.removeOne(owner._observers, owner._splayer)
    table.insertIfNeed(target._observers, owner._splayer)
    local notify, replies = target.doNotify, {}
    function target:doNotify(command, data)
      if command == "PrelightSkill" then table.insert(replies, data) end
      return notify(self, command, data)
    end
    send("true")
    send("true")
    lu.assertTrue(table.contains(target.prelighted_skills, skill))
    lu.assertFalse(table.contains(owner.prelighted_skills, skill))
    send("false")
    lu.assertFalse(table.contains(target.prelighted_skills, skill))
    for _, related in ipairs(skill.related_skills) do
      lu.assertFalse(table.contains(target.prelighted_skills, related))
    end
    lu.assertEquals(replies, { { name, true }, { name, true }, { name, false } })
    target.doNotify = notify
    table.removeOne(target._observers, owner._splayer)
    table.insertIfNeed(owner._observers, owner._splayer)
    owner:uncontrol(target)
  end)
end

function Testmode_rules:testSeatSwitchRestoresOnlyAuthorizedSkillButtons()
  local room = FkTest.room
  local trigger, mixed, active = "ziqiao__skill_wei005_1", "ziqiao__skill_shu002_1", "reveal_skill&"
  local packets = {}
  local controller = {
    thinking = function() return false end, setThinking = Util.DummyFunc,
    getState = function() return fk.Player_Online end,
    doNotify = function(_, command, bytes) table.insert(packets, { command, cbor.decode(bytes) }) end,
    doRequest = function() table.insert(packets, { "request" }) end,
  }
  local id = room.players[2].id
  local seat = { id = id, serverplayer = controller, _observers = {},
    _manually_fake_skills = { Fk.skills[trigger], Fk.skills[mixed], Fk.skills[active] },
    prelighted_skills = { Fk.skills[trigger] } }
  local request = { room = { ziqiaoPrelightInstalled = true, players = { { _observers = {controller} }, seat } },
    data = {}, send_success = {} }
  local send = require("server.request")._sendPacket
  send(request, seat)
  send(request, seat)
  lu.assertEquals(packets, {
    { "ZiqiaoSeatSkills", { id, { {trigger, true}, {mixed, false}, {active, false} } } },
    { "ChangeSelf", id }, { "request" }, { "request" },
  })
  client_room.run(room, function(players)
    local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new({notifyUI = Util.DummyFunc})
    client.players = players
    local player = players[2]
    player.player_skills, player._fake_skills, player._manually_fake_skills = {}, {}, {}
    local savedClient, savedSelf = ClientInstance, Self
    ClientInstance, Self = client, players[1]
    local ok, err = pcall(function()
      local sync = client.callbacks.ZiqiaoSeatSkills
      client.observing = true
      sync(client, packets[1][2])
      lu.assertEquals(#player._fake_skills, 0)
      client.observing = false
      sync(client, packets[1][2])
      sync(client, packets[1][2])
      lu.assertEquals(client:seatSkillButtons(id), {})
      Self = player
      lu.assertEquals(client:seatSkillButtons(id), {
        { trigger, false, true, true }, { mixed, true, true, false }, { active, true, false, false },
      })
      client.observing = true
      player.ziqiaoPublicDetailSkills = { [mixed] = true }
      lu.assertEquals(client:seatSkillButtons(id), {
        { trigger, false, false, false }, { mixed, true, false, false }, { active, false, false, false },
      })
      client.observing = false
      sync(client, {id, {}})
      lu.assertEquals(client:seatSkillButtons(id), {})
      lu.assertTrue(table.contains(player.player_skills, Fk.skills[mixed]))
      lu.assertEquals(player.prelighted_skills, {})
    end)
    ClientInstance, Self = savedClient, savedSelf
    if not ok then error(err, 0) end
  end)
end

function Testmode_rules:testActiveAndPrelightButtonsFromHiddenSkillNotifications()
  local room = FkTest.room
  local serverPlayer = room.players[1]
  local sanchen = "ziqiao__skill_jin006_1"
  local wuku = "ziqiao__skill_jin006_3"
  local minsi = "ziqiao__skill_han007_1"
  local wusheng = "ziqiao__skill_shu002_1"
  local luoyi = "ziqiao__skill_wei005_1"
  local shangyi = "ziqiao__skill_wu017_1"
  local kanpo = "ziqiao__skill_shu011_3"
  local reconnectPackets = {}
  FkTest.runInRoom(function()
    skill_test.installBlankGenerals(room, "jin")
    skill_test.installDualGenerals(room, serverPlayer, {
      main = "ziqiao_heg__jin006", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    serverPlayer:hideGeneral(false)
    room:setCurrent(serverPlayer)
    serverPlayer.phase = Player.Play
    lu.assertTrue(serverPlayer:isFakeSkill(sanchen))
    room.callbacks.prelight(room, serverPlayer.id, { "", "prelight", sanchen, "true" })
    lu.assertFalse(table.contains(serverPlayer.prelighted_skills, Fk.skills[sanchen]))

    serverPlayer:addFakeSkill(minsi)
    serverPlayer:addFakeSkill(wusheng)
    serverPlayer:addFakeSkill(luoyi)
    local notify = serverPlayer.doNotify
    function serverPlayer:doNotify(command, data)
      if command == "Reconnect" or command == "AddSkill" then
        table.insert(reconnectPackets, { command, data })
      end
      return notify(self, command, data)
    end
    local ok, err = pcall(serverPlayer.reconnect, serverPlayer)
    serverPlayer.doNotify = notify
    if not ok then error(err, 0) end
  end)

  client_room.run(room, function(clients)
    local player = clients[1]
    player.player_skills = table.simpleClone(player.player_skills)
    player._fake_skills = table.simpleClone(player._fake_skills)
    player._manually_fake_skills = table.simpleClone(player._manually_fake_skills)
    local buttons = {}
    local board = Fk:getBoardGame("ziqiao_heg_mode")
    local client = board.client_klass:new({
      notifyUI = function(_, command, data)
        if command ~= "AddSkill" or data[1] ~= player.id then return end
        local entry = buttons[data[2]] or {}
        entry[data[3] and "prelight" or "regular"] = true
        buttons[data[2]] = entry
      end,
    })
    client.players = clients
    for _, name in ipairs({
      sanchen, "ziqiao__skill_jin017_2", "ziqiao__skill_han005_1", "ziqiao__skill_han004_1",
      "ziqiao__skill_qun001_1", "ziqiao__skill_shu001_1", minsi, wusheng, shangyi, kanpo,
    }) do
      client:addSkill({ player.id, name, true })
      lu.assertTrue(buttons[name].regular, name)
      lu.assertEquals(buttons[name].prelight == true, name == wusheng or name == shangyi or name == kanpo, name)
    end

    -- 重连从空的客户端技能列表开始，暗将技能由服务端在房间摘要之后单独补发。
    player.player_skills = {}
    player.derivative_skills = {}
    player._fake_skills = {}
    player._manually_fake_skills = {}
    player.prelighted_skills = {}
    buttons = {}
    lu.assertEquals(reconnectPackets[1][1], "Reconnect")
    local previousClient, previousSelf = ClientInstance, Self
    ClientInstance, Self = client, player
    local ok, err = pcall(function()
      for _, packet in ipairs(reconnectPackets) do
        local command, data = table.unpack(packet)
        if command == "Reconnect" then
          player:deserialize(data.players[player.id])
          player:sendDataToUI()
        else
          client:addSkill(data)
        end
      end
      lu.assertNotNil(table.find(client:playerDetailSkills(player.id), function(entry)
        return entry.orig_name == luoyi
      end), "重连补发的〖裸衣〗须出现在本人详情中")
      local preview = table.find(client:playerDetailData(player.id).skills, function(entry)
        return entry.orig_name == wuku
      end)
      lu.assertNotNil(preview, "重连后本人可查看暗置主将杜预的副将技〖武库〗")
      lu.assertEquals(preview.preview_position, "deputy")
      lu.assertNil(buttons[wuku], "预览不能添加原生按钮")
    end)
    ClientInstance, Self = previousClient, previousSelf
    if not ok then error(err, 0) end
    lu.assertEquals(buttons[sanchen], { regular = true })
    lu.assertEquals(buttons[minsi], { regular = true })
    lu.assertTrue(buttons[wusheng].prelight)

    local handler = client.request_handlers.PlayCard:new(player)
    handler:setup()
    local button = handler.scene:getAllItems("SkillButton")[sanchen]
    lu.assertNil(handler.scene:getAllItems("SkillButton")[wuku])
    lu.assertNotNil(button, "重连后技能对应的请求按钮须重新登记")
    lu.assertTrue(handler:skillButtonValidity(sanchen))
    handler:selectSkill(sanchen, { selected = true })
    lu.assertEquals(handler.skill_name, sanchen)
    lu.assertTrue(handler:targetValidity(clients[2].id))
    handler:_finish()
  end)
end

function Testmode_rules:testOneGlobalWindowAfterAllHandsAreDealt()
  support.clearRoom()
  local countdownCalls, waits = 0, 0
  support.createRoom {
    mode = "ziqiao_heg_mode",
    realSelection = true,
    configure = function(current)
      local notify, delay = current.doBroadcastNotify, current.delay
      function current:doBroadcastNotify(command, data, players)
        if command == "ZiqiaoInitialPrelight" then
          countdownCalls = countdownCalls + 1
          lu.assertNil(players)
          lu.assertEquals(data, { 3000 })
          for _, player in ipairs(self.players) do
            lu.assertTrue(player:getHandcardNum() >= 4)
          end
        end
        return notify(self, command, data, players)
      end
      function current:delay(ms)
        if ms == 3000 then
          lu.assertEquals(countdownCalls, 1)
          waits = waits + 1
        end
        return delay(self, ms)
      end
    end,
  }
  lu.assertEquals(countdownCalls, 1)
  lu.assertEquals(waits, 1)
  for _, trigger in ipairs(Fk.global_trigger) do
    lu.assertNotEquals(trigger.name, "#ziqiao_initial_prelight")
  end
end

local G = content.generals

local function room() return FkTest.room end

local function hidden(player, main, deputy, kingdom)
  FkTest.runInRoom(function()
    content.setupHidden(room(), player, main, deputy, kingdom)
  end)
end

local function turnStart(player, replies)
  FkTest.cleanNextReplies(player)
  if replies ~= nil then FkTest.setNextReplies(player, replies) end
  FkTest.runInRoom(function() room().logic:trigger(fk.TurnStart, player, {}) end)
  FkTest.cleanNextReplies(player)
end

function Testmode_rules:testModeRuleLoadsNationalWarRuleAndExchangeHistory()
  local current = room()
  lu.assertTrue(current:hasSkill("heg_rule"))
  lu.assertTrue(current:hasSkill("#ziqiao_exchange_history"))
  lu.assertTrue(current:hasSkill("#ziqiao_ascension_rule"))
  lu.assertTrue(current:hasSkill("#ziqiao_adaptation_display"))

  local counts = {}
  for _, name in ipairs(current.logic.skills) do counts[name] = (counts[name] or 0) + 1 end
  lu.assertEquals(counts["heg_rule"], 1)
  lu.assertEquals(counts["#ziqiao_exchange_history"], 1)
  lu.assertEquals(counts["#ziqiao_ascension_rule"], 1)
  lu.assertEquals(counts["#ziqiao_adaptation_display"], 1)

  -- Dependencies are attached to the real mode-rule Skill object, not left in
  -- the skeleton's display-only related_skills name list.
  local related = {}
  for _, skill in ipairs(Fk.skills["#ziqiao_commander_rule"].related_skills) do
    related[skill.name] = true
  end
  lu.assertTrue(related["heg_rule"])
  lu.assertTrue(related["#ziqiao_exchange_history"])
  lu.assertTrue(related["#ziqiao_ascension_rule"])
  lu.assertTrue(related["#ziqiao_adaptation_display"])

  -- The display effects and status skill are room-scoped, not global.
  for _, skill in ipairs(Fk.global_trigger) do
    lu.assertFalse(skill.name:startsWith("#ziqiao_adaptation_display"))
    if skill.skeleton then
      lu.assertNotEquals(skill.skeleton.name, "ziqiao__qun_control_rule")
      lu.assertNotEquals(skill.skeleton.name, "ziqiao__qun_damage_history")
    end
  end
  for _, name in ipairs({ "ziqiao__qun_dying_rule", "ziqiao__qun_cards_rule",
    "ziqiao__qun_control_rule", "ziqiao__qun_damage_history", "ziqiao__qun_duanchang_rule" }) do
    lu.assertTrue(current:hasSkill(name), "Missing room rule: " .. name)
  end
  for _, list in pairs(Fk.global_status_skill) do
    for _, skill in ipairs(list) do
      lu.assertFalse(skill.skeleton and skill.skeleton.name == "#ziqiao_adaptation_display")
    end
  end
  local statusCount = 0
  for _, list in pairs(current.status_skills) do
    for _, skill in ipairs(list) do
      if skill.skeleton and skill.skeleton.name == "#ziqiao_adaptation_display" then
        statusCount = statusCount + 1
      end
    end
  end
  lu.assertEquals(statusCount, 1)
end

function Testmode_rules:testBoardGameRegistrationUsesOneSharedEngine()
  local base = Fk:getBoardGame("new_heg_mode")
  local ziqiao = Fk:getBoardGame("ziqiao_heg_mode")
  -- The extension must not add a second boardgame that reuses the same Engine:
  -- Fk:loadPackages() postLoads every board entry, which would run the Engine's
  -- postLoad twice and duplicate game modes/card types.
  lu.assertEquals(base.page.name, "Room")
  lu.assertEquals(ziqiao.page.url, "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoRoom.qml")
  for _, name in ipairs(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.modes").names) do
    lu.assertEquals(Fk:getBoardGame(name).page, ziqiao.page, name)
  end
  lu.assertIs(ziqiao.room_klass, base.room_klass)
  lu.assertIs(ziqiao.engine, Fk)
  lu.assertNil(Fk.boardgames.ziqiao)
  lu.assertIs(ziqiao.client_klass, require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client")
  lu.assertEquals(Fk.game_modes.ziqiao_heg_mode.game_name,
    Fk.game_modes.new_heg_mode.game_name)
  local shared = 0
  for _, board in pairs(Fk.boardgames) do
    if board.engine == Fk then shared = shared + 1 end
  end
  lu.assertEquals(shared, 1)
end

function Testmode_rules:testRevealPromptAtTurnStartCanRevealMain()
  local p = room().players[1]
  hidden(p, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  turnStart(p, { { "revealMain:::ziqiao_test__wei_1" }, "__cancel" })
  lu.assertEquals(p.general, "ziqiao_test__wei_1")
  lu.assertEquals(p.deputyGeneral, "anjiang")
end

function Testmode_rules:testRevealPromptAtTurnStartCanRevealDeputy()
  local p = room().players[1]
  hidden(p, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  turnStart(p, { { "revealDeputy:::ziqiao_test__wei_2" }, "__cancel" })
  lu.assertEquals(p.general, "anjiang")
  lu.assertEquals(p.deputyGeneral, "ziqiao_test__wei_2")
end

function Testmode_rules:testRevealPromptAtTurnStartCanRevealBothOrCancel()
  local current, p = room(), room().players[1]
  hidden(p, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  turnStart(p, { { "revealMain:::ziqiao_test__wei_1" }, { "ziqiao_turn_reveal_also_deputy" } })
  lu.assertEquals(p.general, "ziqiao_test__wei_1")
  lu.assertEquals(p.deputyGeneral, "ziqiao_test__wei_2")

  local second = current.players[2]
  hidden(second, "ziqiao_test__wei_3", "ziqiao_test__wei_4", "wei")
  turnStart(second, { { "Cancel" } })
  lu.assertEquals(second.general, "anjiang")
  lu.assertEquals(second.deputyGeneral, "anjiang")
end

function Testmode_rules:testRobotTurnStartUsesRevealFallback()
  local current, robot = room(), room().players[2]
  hidden(robot, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  robot.serverplayer:setState(fk.Player_Robot)

  -- Let the engine receive the bot's real reply. Fix only the random fallback
  -- so the regression consistently exercises a legal reveal rather than Cancel.
  local fallbacks = {}
  local main = "revealMain:::ziqiao_test__wei_1"
  local deputy = "revealDeputy:::ziqiao_test__wei_2"
  local alsoDeputy = "ziqiao_turn_reveal_also_deputy"
  local pick = current.tableRandomPick
  current.tableRandomPick = function(self, candidates, count)
    if table.contains(candidates, main) or table.contains(candidates, alsoDeputy) then
      table.insert(fallbacks, table.simpleClone(candidates))
      return { candidates[1] }
    end
    return pick(self, candidates, count)
  end
  turnStart(robot)
  lu.assertEquals(fallbacks, { { main, deputy, "Cancel" }, { alsoDeputy, "Cancel" } })
  lu.assertEquals(robot.general, "ziqiao_test__wei_1")
  lu.assertEquals(robot.deputyGeneral, "ziqiao_test__wei_2")
end

function Testmode_rules:testRevealProhibitionIsRespectedByTheRealPrompt()
  local current, p = room(), room().players[1]
  hidden(p, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  FkTest.runInRoom(function()
    current:setPlayerMark(p, "RevealProhibited", { "m" })
  end)
  local captured
  local original = current.askToOptions
  current.askToOptions = function(self, target, params)
    if target == p and params.prompt == "#HegRevealGenerals" then captured = params end
    return original(self, target, params)
  end
  local attemptedReveal = false
  local reveal = p.revealGeneral
  p.revealGeneral = function(self, deputy)
    attemptedReveal = true
    return reveal(self, deputy)
  end
  turnStart(p, { "__cancel" })
  p.revealGeneral = reveal
  current.askToOptions = original
  lu.assertNotNil(captured)
  lu.assertEquals(captured.options, { "revealDeputy:::ziqiao_test__wei_2" })
  lu.assertFalse(attemptedReveal)
  lu.assertEquals(p.general, "anjiang")
  lu.assertEquals(p.deputyGeneral, "anjiang")

  -- Both positions prohibited: there is no actionable reveal request.
  hidden(p, "ziqiao_test__wei_1", "ziqiao_test__wei_2", "wei")
  FkTest.runInRoom(function()
    current:setPlayerMark(p, "RevealProhibited", { "m", "d" })
  end)
  local prohibited
  current.askToOptions = function(self, target, params)
    if target == p and params.prompt == "#HegRevealGenerals" then prohibited = params end
    return original(self, target, params)
  end
  turnStart(p, nil)
  current.askToOptions = original
  lu.assertNil(prohibited)
  lu.assertEquals(p.general, "anjiang")
  lu.assertEquals(p.deputyGeneral, "anjiang")
end

function Testmode_rules:testNativeLordConversionDoesNotPreemptZiqiaoAscension()
  local current, p = room(), room().players[1]
  -- The test general has a HanJin lord version but no upstream HegUtil mapping.
  lu.assertNil(H.lordGenerals[G.wei_normal.name])
  hidden(p, G.wei_normal.name, G.wei_deputy.name, "wei")
  FkTest.runInRoom(function()
    current:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun" })
    for index = 2, #current.players do
      current:setPlayerProperty(current.players[index], "kingdom", "shu")
    end
  end)
  local prompts = {}
  local original = current.askToOptions
  current.askToOptions = function(self, target, params)
    if target == p and params.prompt == "#HegRevealGenerals" then
      table.insert(prompts, table.simpleClone(params.options))
    end
    return original(self, target, params)
  end
  turnStart(p, { { "Cancel" } })
  current.askToOptions = original
  lu.assertEquals(prompts, { {
    A.ASCEND_ACCEPT, "ziqiao_turn_reveal:::" .. G.wei_normal.name, "ziqiao_turn_reveal_deputy:::" .. G.wei_deputy.name,
  } })
  lu.assertEquals(p.general, "anjiang")
  lu.assertFalse(A.has_lord(current, "wei"))
end

function Testmode_rules:testWolvesAreDisabledByDefault()
  local current = room()
  lu.assertFalse(Variants.enabled(current))
  lu.assertTrue(current:getSettings("old_battle_royal"))
  lu.assertFalse(table.find(current.logic.skill_table[fk.Damaged] or {}, function(skill)
    return skill:getSkeleton().name == "heg_rule"
  end) ~= nil)
  FkTest.runInRoom(function() H.enterBattleRoyalMode(current) end)
  lu.assertEquals(current:getBanner("@[:]BattleRoyalDummy"), "BattleRoyalMode")
  lu.assertFalse(current:hasSkill("#new_battle_royal_event&"))
  lu.assertNil(current:getBanner("@[:]new_battle_royal_event"))
end

function Testmode_rules:testWolvesCanBeEnabledExplicitly()
  support.clearRoom()
  local current = support.createRoom { mode = "ziqiao_free_mode", settings = { ziqiao_wolves = true } }
  lu.assertTrue(Variants.enabled(current))
  lu.assertFalse(current:getSettings("old_battle_royal"))
  lu.assertNotNil(table.find(current.logic.skill_table[fk.Damaged] or {}, function(skill)
    return skill:getSkeleton().name == "heg_rule"
  end))
  FkTest.runInRoom(function() H.enterBattleRoyalMode(current) end)
  lu.assertEquals(current:getBanner("@[:]BattleRoyalDummy"), "BattleRoyalMode")
  lu.assertTrue(current:hasSkill("#new_battle_royal_event&"))
end

function Testmode_rules:testDefaultOverridesLegacyNewBattleSetting()
  local current = room()
  current.settings._mode.old_battle_royal = false
  Variants.apply(current)
  lu.assertTrue(current:getSettings("old_battle_royal"))
end

return { name = "mode_rules" }
