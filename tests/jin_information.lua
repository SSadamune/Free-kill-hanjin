-- JIN003 昭然 / JIN007 识人：信息与隐藏选牌入口。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")

local ZHAORAN = "qiao__skill_jin003_1"
local SHIREN = "qiao__skill_jin007_1"

Testqiao_jin_information = {}
Testqiao_jin_information.tearDown = support.clearRoom

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function prepare(main, openRoom)
  local room = (openRoom or support.initQiaoRoom)()
  inRoom(function()
    skill_test.installBlankGenerals(room, { "jin", "shu", "wei" })
    for _, q in ipairs(room.players) do
      local ids = q:getCardIds("he")
      if #ids > 0 then
        room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
      end
    end
    skill_test.installDualGenerals(room, room.players[1], {
      main = main,
      deputy = "qiao_test__jin_2",
      kingdom = "jin",
    })
    room.current = room.players[1]
    room.players[1].phase = Player.Play
  end)
  return room
end

local function give(room, player, specs)
  local ids = {}
  inRoom(function()
    for _, spec in ipairs(specs) do
      local card = room:printCard(spec[1], spec[2] or Card.Spade, spec[3] or 1)
      room:obtainCard(player, card, false, fk.ReasonJustMove)
      table.insert(ids, card.id)
    end
  end)
  return ids
end

function Testqiao_jin_information:testZhaoranVisibilityAndLostLastSuit()
  local room = prepare("qiao_heg__jin003")
  local p, viewer = room.players[1], room.players[2]
  local heart = give(room, p, { { "jink", Card.Heart, 3 } })[1]

  FkTest.setNextReplies(p, { "1" })
  inRoom(function()
    room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Play })
  end)
  lu.assertTrue(p:getMark("qiao_jin003_1_open-phase") > 0)
  lu.assertTrue(viewer:cardVisible(heart))
  lu.assertEquals(p:getMark("@qiao_zhaoran-phase"), " ")

  -- 真实弃置最后一张红桃：只识别一次，选择摸一张。
  FkTest.setNextReplies(p, { { "qiao__skill_jin003_1-draw" } })
  inRoom(function()
    room:throwCard({ heart }, "test", p, p)
  end)
  lu.assertTrue(table.contains(p:getTableMark("qiao_jin003_1_lost_suits-phase"), Card.Heart))
  lu.assertEquals(p:getMark("@qiao_zhaoran-phase"), "♥")
end

function Testqiao_jin_information:testZhaoranNoInvokeLogWithoutNewSuit()
  local room = prepare("qiao_heg__jin003")
  local p = room.players[1]
  local ids = give(room, p, {
    { "qiao__jink", Card.Heart, 2 }, { "qiao__jink", Card.Heart, 3 },
    { "qiao__jink", Card.Diamond, 4 },
  })
  local invokes, sendLog = 0, room.sendLog
  function room:sendLog(log, ...)
    if log.from == p.id and log.type:startsWith("#InvokeSkill")
      and type(log.arg) == "string" and Fk:translate(log.arg) == "昭然" then
      invokes = invokes + 1
    end
    return sendLog(self, log, ...)
  end

  FkTest.setNextReplies(p, { "1" })
  inRoom(function()
    room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Play })
  end)
  lu.assertEquals(invokes, 1)

  -- 尚有红桃手牌，X 为 0。
  inRoom(function() room:throwCard({ ids[1] }, "test", p, p) end)
  lu.assertEquals(invokes, 1)

  -- 同时失去两种花色的最后手牌，一次播报、两次选择。
  local choices = 0
  skill_test.withSkillRequests(room, ZHAORAN, {
    askToChoice = function(_, who, params)
      lu.assertEquals(#who:getTableMark("qiao_jin003_1_lost_suits-phase"), 2)
      lu.assertEquals(#who:getCardIds(Player.Hand), choices)
      lu.assertFalse(params.cancelable)
      choices = choices + 1
      return ZHAORAN .. "-draw"
    end,
  }, function()
    inRoom(function() room:throwCard({ ids[2], ids[3] }, "test", p, p) end)
  end)
  lu.assertEquals(choices, 2)
  lu.assertEquals(invokes, 2)

  -- 即使摸回了红桃，再次失去所有红桃手牌时也不再播报。
  give(room, p, { { "qiao__jink", Card.Heart, 5 } })
  local hearts = table.filter(p:getCardIds(Player.Hand), function(id)
    return Fk:getCardById(id).suit == Card.Heart
  end)
  inRoom(function() room:throwCard(hearts, "test", p, p) end)
  lu.assertEquals(invokes, 2)
end

function Testqiao_jin_information:testSnatchTakesOpenHandCardAfterZhaoranSkillLoss()
  local room = prepare("qiao_heg__jin003")
  local source, receiver, viewer = table.unpack(room.players, 1, 3)
  local peach = give(room, source, { { "qiao__peach", Card.Heart }, { "qiao__jink", Card.Heart } })[1]
  FkTest.setNextReplies(source, { "1" })
  inRoom(function()
    room.logic:trigger(fk.EventPhaseStart, source, { phase = Player.Play })
    room:handleAddLoseSkills(source, "-" .. ZHAORAN, nil, false, true)
  end)
  lu.assertFalse(source:hasSkill(ZHAORAN))
  lu.assertTrue(viewer:cardVisible(peach))
  skill_test.withSkillRequests(room, "snatch_skill", {
    askToChooseCard = function() return peach end,
  }, function()
    inRoom(function()
      room:useCard { from = receiver, tos = { source }, card = Fk:cloneCard("qiao__snatch") }
    end)
  end)
  lu.assertEquals(room:getCardOwner(peach).id, receiver.id)
  local assertMoveViews = __dofile("../../../tests/support/move_visibility.lua")
  assertMoveViews(peach, Card.PlayerHand, Card.PlayerHand, room.players)
  lu.assertFalse(viewer:cardVisible(peach))
end

function Testqiao_jin_information:testShirenHiddenPickThenDeclareAndRevealOne()
  local room = prepare("qiao_heg__jin007", support.initQiaoRoomWithClientFirst)
  local p, p2, p3, p4 = table.unpack(room.players, 1, 4)
  local c2 = give(room, p2, { { "jink", Card.Heart, 4 } })[1]
  local c3 = give(room, p3, { { "peach", Card.Heart, 5 } })[1]
  local c4 = give(room, p4, { { "duel", Card.Spade, 6 } })[1]
  local declarations = {}
  local sendLog = room.sendLog
  room.sendLog = function(self, log)
    if log.type == "#qiao__skill_jin007_1-declared" then
      table.insert(declarations, log)
    end
    return sendLog(self, log)
  end

  give(room, p2, { { "slash", Card.Club, 6 } })
  give(room, p3, { { "slash", Card.Diamond, 7 } })
  give(room, p4, { { "slash", Card.Heart, 8 } })
  local order = {}
  local ask = room.askToChooseCard
  room.askToChooseCard = function(self, player, params)
    if params.skill_name ~= SHIREN then return ask(self, player, params) end
    lu.assertEquals(#declarations, 0)
    lu.assertEquals(params.prompt, "#qiao__skill_jin007_1-card:::" .. params.target.seat)
    table.insert(order, params.target.id)
    return ask(self, player, params)
  end
  FkTest.setNextReplies(p, {
    FkTest.ReplyChoosePlayer({ p2, p3, p4 }),
    c2, c3, c4,
    FkTest.ReplyChoosePlayer({ p2 }),
  })
  FkTest.setNextReplies(p2, { { "qiao__slash" } })
  FkTest.setNextReplies(p3, { { "qiao__peach" } })
  FkTest.setNextReplies(p4, { { "qiao__duel" } })
  local ownerPrompts = {}
  for owner, id in pairs({ [p2] = c2, [p3] = c3, [p4] = c4 }) do
    FkTest.setRoomBreakpoint(owner, "CustomDialog", function(payload)
      local model = payload.component.model.prop
      lu.assertEquals(model.prompt, "#qiao__skill_jin007_1-declare:::" .. Fk:getCardById(id, true):toLogString())
      lu.assertTrue(table.contains(model.choices, "qiao__xuehai_mowangzun"))
      lu.assertFalse(table.contains(model.choices, "xuehai_mowangzun"))
      lu.assertEquals(Fk:translate("qiao__xuehai_mowangzun"), "血海魔王樽")
      ownerPrompts[owner.id] = true
      return false
    end)
  end
  FkTest.setRoomBreakpoint(p, "AskForUseActiveSkill", function(data)
    return data[2] == "#qiao__skill_jin007_1-reveal"
  end)
  inRoom(function()
    p.phase = Player.Start
    room.current = p
    room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start })
  end)

  lu.assertEquals(#declarations, 3)
  lu.assertEquals(ownerPrompts, { [p2.id] = true, [p3.id] = true, [p4.id] = true })
  lu.assertEquals({ declarations[1].from, declarations[1].arg }, { p2.id, "qiao__slash" })
  lu.assertEquals({ declarations[2].from, declarations[2].arg }, { p3.id, "qiao__peach" })
  lu.assertNil(declarations[1].card)
  lu.assertNil(declarations[2].card)
  lu.assertFalse(p:cardVisible(c2))
  lu.assertFalse(p:cardVisible(c3))
  lu.assertFalse(p:cardVisible(c4))
  FkTest.runInClient(function()
    local handler = ClientInstance.current_request_handler
    lu.assertEquals(handler.skill_name, "choose_players_skill")
    local tips = require "ltk.client.util"
    lu.assertEquals(tips:getTargetTip(p2.id), { { content = Fk:translate("slash"), type = "normal" } })
    lu.assertEquals(tips:getTargetTip(p3.id), { { content = Fk:translate("peach"), type = "normal" } })
    lu.assertEquals(tips:getTargetTip(p.id), {})
  end)
  FkTest.resumeRoom()
  room.sendLog, room.askToChooseCard = sendLog, ask
  lu.assertEquals(order, { p2.id, p3.id, p4.id })

  -- p2 实际为闪、声明杀：不同，获得其余被选择的 p3 牌。
  lu.assertItemsEquals(p:getCardIds("h"), { c2, c3, c4 })
  lu.assertFalse(table.contains(p2:getCardIds("h"), c2))
  lu.assertFalse(table.contains(p3:getCardIds("h"), c3))
  lu.assertFalse(table.contains(p4:getCardIds("h"), c4))
end

local function prepareHiddenWang(hideDeputy)
  local room = prepare("qiao_heg__jin007", support.initQiaoRoomWithClientFirst)
  local wang, jin = room.players[1], room.players[2]
  inRoom(function()
    skill_test.installDualGenerals(room, jin, {
      main = "qiao_test__jin_1", deputy = "qiao_test__jin_2", kingdom = "jin",
    })
    wang:hideGeneral(false)
    if hideDeputy then
      wang:hideGeneral(true)
      room:setPlayerProperty(wang, "kingdom", "unknown")
    end
    wang:prelightSkill(SHIREN, true)
  end)
  lu.assertEquals(jin.kingdom, "jin")
  return room, wang, jin
end

function Testqiao_jin_information:testShirenKeepsTargetChosenBeforeRevealingWang()
  local room, wang, jin = prepareHiddenWang(true)
  local client = __dofile("../../../tests/support/client_room.lua")
  local card = give(room, jin, { { "qiao__jink", Card.Heart, 4 } })[1]
  local picked, declared, finished
  FkTest.setRoomBreakpoint(wang, "AskForUseActiveSkill", function(data)
    if data[2] == "#qiao__skill_jin007_1-invoke" then
      lu.assertEquals(wang.kingdom, "unknown")
      lu.assertEquals(wang.general, "anjiang")
      lu.assertEquals(data[4].targets, { jin.id })
      local reply = client.confirmSelection(room, wang, {
        skill_name = data[1], prompt = data[2], cancelable = data[3], extra_data = data[4],
      }, {}, { jin })
      FkTest.setNextReplies(wang, { reply })
      picked = true
    elseif data[2] == "#qiao__skill_jin007_1-reveal" then
      FkTest.setNextReplies(wang, { FkTest.ReplyChoosePlayer({ jin }) })
    end
    return false
  end)
  FkTest.setRoomBreakpoint(jin, "CustomDialog", function(data)
    if data.component.model.prop.prompt:startsWith("#qiao__skill_jin007_1-declare") then
      lu.assertEquals(wang.general, "qiao_heg__jin007")
      lu.assertEquals(wang.kingdom, jin.kingdom)
      FkTest.setNextReplies(jin, { { "qiao__jink" } })
      declared = true
    end
    return false
  end)
  inRoom(function()
    wang.phase = Player.Start
    room.logic:trigger(fk.EventPhaseStart, wang, { phase = Player.Start })
    finished = true
  end)
  lu.assertTrue(finished)
  lu.assertTrue(picked, "双暗时可选择唯一有手牌的晋角色")
  lu.assertTrue(declared, "亮将成为同势力后仍须声明并结算")
  lu.assertTableContains(wang:getCardIds("h"), card)
  lu.assertFalse(table.contains(jin:getCardIds("h"), card))
end

function Testqiao_jin_information:testShirenUsesCurrentKingdomWithRevealedDeputy()
  local room, wang, jin = prepareHiddenWang(false)
  local hidden = room.players[3]
  local targets
  inRoom(function()
    hidden:hideGeneral(false)
    hidden:hideGeneral(true)
    room:setPlayerProperty(hidden, "kingdom", "unknown")
  end)
  give(room, jin, { { "qiao__peach" } })
  give(room, hidden, { { "qiao__jink" } })
  lu.assertEquals(wang.kingdom, "jin")
  FkTest.setRoomBreakpoint(wang, "AskForUseActiveSkill", function(data)
    if data[2] == "#qiao__skill_jin007_1-invoke" then
      targets = data[4].targets
      FkTest.setNextReplies(wang, { "" })
    end
    return false
  end)
  inRoom(function()
    wang.phase = Player.Start
    room.logic:trigger(fk.EventPhaseStart, wang, { phase = Player.Start })
  end)
  lu.assertEquals(targets, { hidden.id }, "已定晋时排除晋队友，保留未定势力角色")
  lu.assertEquals(wang.general, "anjiang", "取消选人不亮将")
end

function Testqiao_jin_information:testShirenMatchingHanjinEquipmentLeavesOtherOwnersCard()
  local room = prepare("qiao_heg__jin007")
  local wang, owner, other = table.unpack(room.players, 1, 3)
  local equipment = give(room, owner, { { "qiao__xuehai_mowangzun", Card.Spade, 6 } })[1]
  local peach = give(room, other, { { "peach", Card.Heart, 5 } })[1]
  FkTest.setNextReplies(wang, {
    FkTest.ReplyChoosePlayer({ owner, other }),
    FkTest.ReplyChoosePlayer({ owner }),
  })
  FkTest.setNextReplies(owner, { { "qiao__xuehai_mowangzun" } })
  FkTest.setNextReplies(other, { { "qiao__slash" } })
  inRoom(function()
    wang.phase = Player.Start
    room.logic:trigger(fk.EventPhaseStart, wang, { phase = Player.Start })
  end)
  lu.assertEquals(wang:getCardIds("h"), { equipment })
  lu.assertEquals(other:getCardIds("h"), { peach })
end

function Testqiao_jin_information:testZhaoranLogsInitialOpenHandWithoutExposingPostPhaseDraws()
  local client_room = __dofile("../../../tests/support/client_room.lua")
  local QiaoClient = require "packages.qiao.pkg.qiao_mode.client"
  local room = prepare("qiao_heg__jin003")
  local p, viewer = room.players[1], room.players[2]
  local ids = give(room, p, { { "qiao__slash", Card.Spade, 7 }, { "qiao__peach", Card.Heart, 9 } })
  local slashId, peachId = ids[1], ids[2]

  local logs, shownFired = {}, false
  local sendLog = room.sendLog
  room.sendLog = function(self, log)
    table.insert(logs, table.simpleClone(log))
    return sendLog(self, log)
  end
  local probe = fk.CreateSkill { name = "#qiao_test_no_card_shown" }
  probe:addEffect(fk.CardShown, {
    global = true,
    can_refresh = function() return true end,
    on_refresh = function() shownFired = true end,
  })
  inRoom(function() room:addSkill(probe:createSkill()) end)

  -- 发动昭然公开手牌后立即把杀打出：另一席仍可从战报回看当时公开的杀与桃，且不触发 CardShown。
  FkTest.setNextReplies(p, { "1" })
  FkTest.setNextReplies(viewer, { "__cancel" })
  inRoom(function()
    room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Play })
    room:useCard { from = p, tos = { viewer }, card = Fk:getCardById(slashId) }
  end)
  lu.assertFalse(shownFired, "昭然为持续可见而非展示，不得触发 CardShown")

  local openLog = table.find(logs, function(l) return l.type == "#qiao__skill_jin003_1-open" end)
  lu.assertNotNil(openLog, "昭然开启时应向战报记录当时公开的手牌")
  lu.assertEquals(openLog.from, p.id)
  lu.assertEquals(openLog.card, { slashId, peachId })

  client_room.run(room, function(clients)
    local client = QiaoClient:new(ClientInstance.client)
    client.players = clients
    local savedSelf = Self
    Self = clients[2]
    local ok, err = pcall(function()
      local rendered = client:parseMsg(openLog)
      lu.assertStrContains(rendered, Fk:getCardById(slashId, true):toLogString())
      lu.assertStrContains(rendered, Fk:getCardById(peachId, true):toLogString())
    end)
    Self = savedSelf
    if not ok then error(err, 0) end
  end)

  -- 出牌阶段结束后新获得的暗牌不得泄露给另一席。
  local postPhaseId
  inRoom(function()
    room:clearHistory(Player.HistoryPhase)
    p.phase = Player.Discard
    local c = room:printCard("qiao__duel", Card.Club, 10)
    room:obtainCard(p, c, false, fk.ReasonDraw)
    postPhaseId = c.id
  end)
  room.sendLog = sendLog
  lu.assertFalse(viewer:cardVisible(postPhaseId))
  lu.assertFalse(table.contains(openLog.card, postPhaseId))
end

function Testqiao_jin_information:testWuduOpenOptionLogsOpenedHand()
  local room = prepare("qiao_heg__jin018")
  local chen, target = room.players[1], room.players[2]
  local cost = give(room, chen, { { "qiao__jink", Card.Diamond, 2 } })[1]
  local secret = give(room, target, { { "qiao__peach", Card.Heart, 6 } })[1]
  local openLogs = {}
  local sendLog = room.sendLog
  room.sendLog = function(self, log)
    if log.type == "#qiao__skill_jin018_2-opened" then table.insert(openLogs, table.simpleClone(log)) end
    return sendLog(self, log)
  end
  FkTest.setNextReplies(target, { { "#qiao__skill_jin018_2-open" } })
  inRoom(function()
    Fk.skills["qiao__skill_jin018_2"]:onUse(room, { from = chen, tos = { target }, cards = { cost } })
  end)
  room.sendLog = sendLog
  lu.assertEquals(#openLogs, 1)
  lu.assertEquals(openLogs[1].from, target.id)
  lu.assertEquals(openLogs[1].card, { secret })
  lu.assertTrue(chen:cardVisible(secret))
end

return { name = "qiao_jin_information" }
