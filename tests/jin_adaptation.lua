-- JIN004/JIN013/JIN015 晋应变批次定向用例。
-- 规则依据：docs/rules/generals/jin004-jiachong.md、jin013-wangjun.md、
-- jin015-shibao.md 及 docs/rules/adaptation.md。测试只使用正式晋武将、真实请求与
-- 正式汉晋牌；不另建测试专用技能内容。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")

local TONGFA = "ziqiao__skill_jin004_1"
local CHENGLIU = "ziqiao__skill_jin013_1"
local QIANQU = "ziqiao__skill_jin015_1"

local function adaptation()
  return require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
end

Testziqiao_jin_adaptation = {}
Testziqiao_jin_adaptation.tearDown = support.clearRoom

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function clearCards(room, player, area)
  local ids = player:getCardIds(area or "he")
  if #ids > 0 then
    inRoom(function()
      room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
    end)
  end
end

local function resetCards(room)
  for _, p in ipairs(room.players) do clearCards(room, p) end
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

local function setHand(room, player, specs)
  clearCards(room, player)
  return give(room, player, specs)
end

local function addEquip(room, player, name)
  local id
  inRoom(function()
    local card = room:printCard(name, Card.Spade, 1)
    room:moveCardTo(card, Card.PlayerEquip, player, fk.ReasonJustMove, "test", nil, false)
    id = card.id
  end)
  return id
end

local function install(room, general)
  inRoom(function()
    skill_test.installDualGenerals(room, room.players[1], {
      main = general,
      deputy = "ziqiao_test__jin_2",
      kingdom = "jin",
    })
  end)
end

local function prepare(general)
  local room = support.initZiqiaoRoom()
  inRoom(function() skill_test.installBlankGenerals(room, { "jin", "jin", "wei" }) end)
  install(room, general)
  resetCards(room)
  return room
end

local function p1() return FkTest.room.players[1] end
local function p2() return FkTest.room.players[2] end
local function p3() return FkTest.room.players[3] end

--- 在真实 TurnStart 中执行 fn，令 room.current 为 player。
local function runTurnStart(room, player, fn)
  local fired = false
  local skel = fk.CreateSkill { name = "#ziqiao_jin_adaptation_turn_probe" }
  skel:addEffect(fk.TurnStart, {
    global = true,
    can_refresh = function(self, event, target, probe_player)
      return not fired and target == player and probe_player == player
    end,
    on_refresh = function()
      fired = true
      room:setCurrent(player)
      fn()
    end,
  })
  inRoom(function() room:addSkill(skel:createSkill()) end)
  inRoom(function()
    GameEvent.Turn:create(TurnData:new(player, "game_rule", { Player.Play })):exec()
  end)
end

-- 通法的令牌在 AfterCardUseDeclared 才登记，晚于公共应变 prepare。
function Testziqiao_jin_adaptation:testLateIgnoreTokenAfterPrepareIsReadByResolve()
  local room = prepare("ziqiao_heg__jin004")
  local user = p2()
  local data = UseCardData:new {
    from = user,
    tos = { p3() },
    card = Fk:cloneCard("ziqiao_test__blank_basic"),
    extra_data = {},
  }
  adaptation().setCardEntries(data.card, {
    { id = "late_token", condition = "canqu", effect = "draw" },
  })
  inRoom(function() user.hp = 2 end)
  local before = #user:getCardIds("h")
  inRoom(function()
    adaptation().prepare(room, data)
    -- 模拟通法在 prepare 之后、resolve 之前登记。
    adaptation().grantIgnore(data, TONGFA, "late_token")
    adaptation().resolve(room, data)
  end)
  lu.assertEquals(#user:getCardIds("h"), before + 1)
  lu.assertEquals(adaptation().getResult(data).entries[1].ignored_by, TONGFA)
end

-- 通法：同势力使用者交给贾充一张牌，令牌只令本次一个未满足条目成立。
local function checkTongfaFromAnotherPlayer(shown, fromEquip)
  local room = prepare("ziqiao_heg__jin004")
  local jiaChong, user, target = p1(), p2(), p3()
  local gift = fromEquip and addEquip(room, user, "ziqiao__crossbow") or give(room, user, { { "ziqiao__peach" } })[1]
  inRoom(function()
    user.hp = 2
    if not shown then
      jiaChong:hideGeneral(false)
      jiaChong:prelightSkill(TONGFA, true)
    end
  end)
  local usedCard = Fk:cloneCard("ziqiao__slash")
  adaptation().setCardEntries(usedCard, {
    { id = "tongfa_canqu", condition = "canqu", effect = "draw" },
  })

  local payer
  skill_test.withSkillRequests(room, TONGFA, {
    askToCards = function(self, who)
      payer = who.id
      return { gift }
    end,
  }, function()
    runTurnStart(room, user, function()
      room:useCard { from = user, tos = { target }, card = usedCard }
    end)
  end)

  -- 交牌后令牌令残躯摸一张。贾充暗置时则保留原有手牌。
  lu.assertEquals(#user:getCardIds("h"), 1)
  lu.assertEquals(payer, shown and user.id or nil)
  lu.assertEquals(table.contains(jiaChong:getCardIds("h"), gift), shown)
  if shown then
    local assertMoveViews = __dofile("../../../tests/support/move_visibility.lua")
    assertMoveViews(gift, fromEquip and Card.PlayerEquip or Card.PlayerHand, Card.PlayerHand,
      fromEquip and room.players or { user, jiaChong })
  end
  lu.assertEquals(user:usedSkillTimes(TONGFA, Player.HistoryGame), shown and 1 or 0)
  lu.assertEquals(jiaChong:usedSkillTimes(TONGFA, Player.HistoryGame), 0)
  lu.assertEquals(jiaChong:hasShownSkill(TONGFA), shown)
end

function Testziqiao_jin_adaptation:testTongfaPaysThenOneEntryTriggers()
  checkTongfaFromAnotherPlayer(true)
end

function Testziqiao_jin_adaptation:testTongfaEquipmentPaymentVisibleToAll()
  checkTongfaFromAnotherPlayer(true, true)
end

function Testziqiao_jin_adaptation:testTongfaOtherUserCannotRevealJiaChong()
  checkTongfaFromAnotherPlayer(false)
end

function Testziqiao_jin_adaptation:testTongfaOwnerCanRevealByPayingForOwnUse()
  local room = prepare("ziqiao_heg__jin004")
  local jiaChong, target = p1(), p3()
  local cost = give(room, jiaChong, { { "ziqiao__peach" } })[1]
  inRoom(function()
    jiaChong:hideGeneral(false)
    jiaChong:prelightSkill(TONGFA, true)
    jiaChong.hp = 2
  end)
  local usedCard = Fk:cloneCard("ziqiao__slash")
  adaptation().setCardEntries(usedCard, {
    { id = "tongfa_self_canqu", condition = "canqu", effect = "draw" },
  })

  FkTest.setNextReplies(jiaChong, { FkTest.ReplyDiscard({ cost }) })
  runTurnStart(room, jiaChong, function()
    room:useCard { from = jiaChong, tos = { target }, card = usedCard }
  end)

  lu.assertEquals(room:getCardArea(cost), Card.DiscardPile)
  lu.assertEquals(#jiaChong:getCardIds("h"), 1)
  lu.assertEquals(jiaChong:usedSkillTimes(TONGFA, Player.HistoryGame), 1)
  lu.assertTrue(jiaChong:hasShownSkill(TONGFA))
end

-- 乘流：伤害牌在本次使用中附富甲条目并改为雷电伤害，结算后可横置实际受伤者。
function Testziqiao_jin_adaptation:testChengliuThunderAndChainActualVictim()
  local room = prepare("ziqiao_heg__jin013")
  local wangJun, target = p1(), p2()
  local slash = setHand(room, wangJun, { { "ziqiao__slash" } })[1]
  local damageType
  local skel = fk.CreateSkill { name = "#ziqiao_jin013_damage_probe" }
  skel:addEffect(fk.DamageCaused, {
    global = true,
    can_refresh = function(self, event, target_player, player)
      return target_player == player and damageType == nil
    end,
    on_refresh = function(self, event, target_player, player, data)
      damageType = data.damageType
    end,
  })
  inRoom(function() room:addSkill(skel:createSkill()) end)

  FkTest.setNextReplies(wangJun, { FkTest.ReplyChoosePlayer({ target }) })
  runTurnStart(room, wangJun, function()
    room:useCard { from = wangJun, tos = { target }, card = Fk:getCardById(slash) }
  end)

  lu.assertEquals(damageType, fk.ThunderDamage)
  lu.assertTrue(target.chained)
end

-- 乘流：富甲不成立时仍能横置实际受伤者；雷伤不因后续可选技能未触发而误加。
function Testziqiao_jin_adaptation:testChengliuChainWithoutFujia()
  local room = prepare("ziqiao_heg__jin013")
  local wangJun, target = p1(), p2()
  local slash = setHand(room, wangJun, { { "ziqiao__slash" } })[1]
  give(room, target, { { "ziqiao__peach" }, { "ziqiao__peach" } })
  local damageType
  local skel = fk.CreateSkill { name = "#ziqiao_jin013_no_fujia_probe" }
  skel:addEffect(fk.DamageCaused, {
    global = true,
    can_refresh = function(self, event, target_player, player)
      return target_player == player and damageType == nil
    end,
    on_refresh = function(self, event, target_player, player, data)
      damageType = data.damageType
    end,
  })
  inRoom(function() room:addSkill(skel:createSkill()) end)

  FkTest.setNextReplies(wangJun, { FkTest.ReplyChoosePlayer({ target }) })
  runTurnStart(room, wangJun, function()
    room:useCard { from = wangJun, tos = { target }, card = Fk:getCardById(slash) }
  end)

  lu.assertEquals(damageType, fk.NormalDamage)
  lu.assertTrue(target.chained)
end

local function qianquReply(room, player, params, slash, target)
  local reply
  client_room.run(room, function(clients)
    local board = Fk:getBoardGame(room:getSettings("gameMode"))
    local client = board.client_klass:new(ClientInstance.client)
    local handler = client.request_handlers.AskForUseCard:new(clients[player.seat], {
      params.skill_name, params.pattern, params.prompt, params.cancelable, params.extra_data,
    })
    handler.change = {}
    local notify = ClientInstance.notifyUI
    ClientInstance.notifyUI = function(_, command, data)
      if command == "ReplyToServer" then reply = data end
    end
    local ok, err = pcall(function()
      handler:setup()
      local buttons = handler.scene:getAllItems("Button")
      if slash then
        lu.assertEquals(handler.selected_card.id, slash)
        lu.assertEquals(handler.selected_targets, {})
        lu.assertFalse(buttons.OK.enabled)
        lu.assertTrue(handler:targetValidity(target.id))
        handler:update("Photo", target.id, "click", { selected = true })
        lu.assertTrue(buttons.OK.enabled)
        handler:update("Button", "OK", "click", {})
      else
        lu.assertNil(handler.selected_card)
        lu.assertEquals(handler.selected_targets, {})
        lu.assertFalse(buttons.OK.enabled)
        for _, id in ipairs(player:getCardIds("h")) do lu.assertFalse(handler:cardValidity(id)) end
        lu.assertFalse(handler:targetValidity(target.id))
        lu.assertTrue(buttons.Cancel.enabled)
        handler:update("Button", "Cancel", "click", {})
      end
      handler:_finish()
    end)
    ClientInstance.notifyUI = notify
    assert(ok, err)
  end)
  return assert(reply, "前驱的用牌界面必须回包")
end

-- 〖前驱〗在自己的准备阶段直接选择【杀】和目标，助战与伤害收益照常结算。
function Testziqiao_jin_adaptation:testQianquUsesRealSlashAndRewardsCurrentTurn()
  local room = prepare("ziqiao_heg__jin015")
  local shiBao, helper, target = p1(), p2(), p3()
  local slash = setHand(room, shiBao, { { "ziqiao__slash" } })[1]
  local helpCard = give(room, helper, { { "ziqiao__jink" } })[1]
  local equip = addEquip(room, target, "jueying")
  local hp = target.hp
  local requests = 0

  FkTest.setNextReplies(helper, { FkTest.ReplyDiscard({ helpCard }) })
  skill_test.withSkillRequests(room, "#ziqiao_adaptation_rule", {
    askToChooseCard = function() return equip end,
  }, function()
    skill_test.withSkillRequests(room, QIANQU, {
      askToSkillInvoke = function() error("前驱应在用杀请求中确认") end,
      askToUseCard = function(self, player, params, original)
        requests = requests + 1
        lu.assertIs(player, shiBao)
        local reply = qianquReply(room, player, params, slash, target)
        lu.assertEquals(reply.card, slash)
        lu.assertEquals(reply.targets, { target.id })
        FkTest.setNextReplies(player, { reply })
        return original(self, player, params)
      end,
    }, function()
      inRoom(function()
        lu.assertFalse(shiBao:inMyAttackRange(target))
        room:setCurrent(shiBao)
        shiBao.phase = Player.Start
        room.logic:trigger(fk.EventPhaseStart, shiBao, { phase = Player.Start })
      end)
    end)
  end)

  lu.assertEquals(requests, 1)
  lu.assertEquals(shiBao:usedSkillTimes(QIANQU, Player.HistoryTurn), 1)
  lu.assertEquals(target.hp, hp - 1)
  lu.assertEquals(room:getCardArea(equip), Card.DiscardPile)
  lu.assertTrue(table.contains(shiBao:getCardIds("h"), slash))
  lu.assertEquals(#shiBao:getCardIds("h"), 2)
end

function Testziqiao_jin_adaptation:testQianquWithoutSlashCanCancelWithoutInvoking()
  local room = prepare("ziqiao_heg__jin015")
  local shiBao, target = p1(), p2()
  local hand = setHand(room, shiBao, { { "ziqiao__iron_chain" }, { "ziqiao__snatch" } })
  local requests = 0
  skill_test.withSkillRequests(room, QIANQU, {
    askToSkillInvoke = function() error("前驱应在用杀请求中确认") end,
    askToUseCard = function(self, player, params, original)
      requests = requests + 1
      local reply = qianquReply(room, player, params, nil, target)
      lu.assertEquals(reply, "__cancel")
      FkTest.setNextReplies(player, { reply })
      return original(self, player, params)
    end,
  }, function()
    inRoom(function()
      room:setCurrent(shiBao)
      shiBao.phase = Player.Start
      room.logic:trigger(fk.EventPhaseStart, shiBao, { phase = Player.Start })
    end)
  end)
  lu.assertEquals(requests, 1)
  lu.assertEquals(shiBao:usedSkillTimes(QIANQU, Player.HistoryTurn), 0)
  lu.assertEquals(shiBao:getCardIds("h"), hand)
end

function Testziqiao_jin_adaptation:testQianquFinishesAfterDuanchang()
  local room = prepare("ziqiao_heg__jin015")
  local source, receiver, victim = p1(), p2(), p3()
  inRoom(function()
    skill_test.installDualGenerals(room, victim, {
      main = "ziqiao_heg__qun012", deputy = "ziqiao_test__qun_2", kingdom = "qun", hp = 1,
    })
  end)
  local slash = setHand(room, source, { { "ziqiao__slash" } })[1]
  FkTest.setNextReplies(source, { FkTest.ReplyCard(Fk:getCardById(slash), { victim }) })
  local before = receiver:getHandcardNum()
  skill_test.withSkillRequests(room, "ziqiao__skill_qun012_2", {
    askToChoice = function() return "ziqiao_heg__jin015" end,
  }, function()
    inRoom(function()
      room:setCurrent(receiver)
      receiver.phase = Player.Start
      room.logic:trigger(fk.EventPhaseStart, receiver, { phase = Player.Start })
    end)
  end)
  lu.assertTrue(victim.dead)
  lu.assertFalse(source:hasSkill(QIANQU))
  lu.assertTrue(table.contains(receiver:getCardIds("h"), slash))
  lu.assertEquals(receiver:getHandcardNum(), before + 2)
end

-- 139：〖前驱〗后半段 CardUseFinished 提示与战报显示“前驱”，普通应变牌仍用“汉晋应变”。
function Testziqiao_jin_adaptation:testQianquFollowupShowsQianquWhileNormalAdaptationKeepsSource()
  local room = prepare("ziqiao_heg__jin015")
  local shiBao, helper, target = p1(), p2(), p3()
  local slash = setHand(room, shiBao, { { "ziqiao__slash" } })[1]
  local helpCard = give(room, helper, { { "ziqiao__jink" } })[1]
  local equip = addEquip(room, target, "jueying")
  local invokedLabels = {}
  local triggerChoices = {}

  local probeSkel = fk.CreateSkill { name = "#ziqiao_jin015_order_probe" }
  probeSkel:addEffect(fk.CardUseFinished, {
    can_trigger = function(self, event, target_player, player)
      return target_player == player and player == shiBao
    end,
    on_cost = Util.FalseFunc,
    on_use = Util.TrueFunc,
  })
  Fk:loadTranslationTable { ["#ziqiao_jin015_order_probe"] = "顺序探针" }

  local origNotifySkill = room.notifySkillInvoked
  room.notifySkillInvoked = function(self, player, skill_name, ...)
    table.insert(invokedLabels, Fk:translate(skill_name))
    return origNotifySkill(self, player, skill_name, ...)
  end
  local origAskChoice = room.askToChoice
  room.askToChoice = function(self, player, params)
    if params.skill_name == "trigger" then
      for _, c in ipairs(params.choices or {}) do
        table.insert(triggerChoices, Fk:translate(c))
      end
      return params.choices[1]
    end
    return origAskChoice(self, player, params)
  end

  local ok, err = pcall(function()
    inRoom(function() room:handleAddLoseSkills(shiBao, "#ziqiao_jin015_order_probe", nil, false) end)
    FkTest.setNextReplies(helper, { FkTest.ReplyDiscard({ helpCard }) })
    skill_test.withSkillRequests(room, "#ziqiao_adaptation_rule", {
      askToChooseCard = function(_, _, params)
        lu.assertEquals(Fk:translate(params.skill_name), "汉晋应变")
        return equip
      end,
    }, function()
      FkTest.setNextReplies(shiBao, { FkTest.ReplyCard(Fk:getCardById(slash), { target }) })
      inRoom(function()
        room:setCurrent(shiBao)
        shiBao.phase = Player.Start
        room.logic:trigger(fk.EventPhaseStart, shiBao, { phase = Player.Start })
      end)
    end)

    -- 普通印刷应变牌（空巢闪摸牌）来源名仍为“汉晋应变”，不会误显为“前驱”。
    local adaptCard = Fk:cloneCard("ziqiao__jink")
    adaptation().setCardEntries(adaptCard, {
      { id = "normal_kongchao_probe", condition = "kongchao", effect = "draw" },
    })
    inRoom(function()
      target:throwAllCards("h")
      room:useCard { from = shiBao, tos = { target }, card = Fk:cloneCard("ziqiao__archery_attack") }
    end)
  end)
  room.notifySkillInvoked = origNotifySkill
  room.askToChoice = origAskChoice
  assert(ok, err)

  lu.assertFalse(table.contains(invokedLabels, "晋应变结算"))
  lu.assertFalse(table.contains(triggerChoices, "晋应变结算"))
  lu.assertTrue(table.contains(invokedLabels, "前驱"))
  lu.assertTrue(table.contains(triggerChoices, "前驱"))
  lu.assertEquals(Fk:translate("#ziqiao_adaptation_rule"), "汉晋应变")
end

return { name = "ziqiao_jin_adaptation" }
