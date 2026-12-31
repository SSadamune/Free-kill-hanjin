-- SP 技能与原生出牌请求、国战标记、交换武将和公共弃牌的交互。
local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local clientRoom = __dofile("../../../tests/support/client_room.lua")
local H = require "packages.hegemony.util"
local Bian = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.bian_common"
local Ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Wood = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local ReqPlay = require "ltk.core.request_type.play_card"
local ReqActive = require "ltk.core.request_type.active_skill"

Testziqiao_sp_interactions = { tearDown = rooms.clearRoom }
local suite = Testziqiao_sp_interactions

local function scenario(fn)
  local room = rooms.initBlankZiqiaoRoom { "wu", "wu", "jin", "han", "wei", "shu", "qun", "han" }
  local ok, err
  FkTest.runInRoom(function() ok, err = pcall(fn, room, table.unpack(room.players)) end)
  if not ok then error(err or "房间未完成结算", 0) end
end

local function install(room, player, code, kingdom)
  fixture.installDualGenerals(room, player, {
    main = "ziqiao_heg__" .. code, deputy = "ziqiao_test__" .. kingdom .. "_2", kingdom = kingdom,
  })
end

local function clearCards(room, player)
  local ids = player:getCardIds("he")
  if #ids > 0 then room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test") end
end

local function give(room, player, name, suit)
  local card = room:printCard(name or "ziqiao__jink", suit or Card.Heart, 8)
  room:obtainCard(player, card, false, fk.ReasonJustMove)
  return card.id
end

local function startPhase(room, player, phase)
  player.phase = phase
  room.logic:trigger(fk.EventPhaseStart, player, { phase = phase })
end

local function exchangeMain(room, owner, recipient)
  local name = owner.general
  assert(Exchange.exchange(room, { player = owner, isDeputy = false }, { player = recipient, isDeputy = false }))
  lu.assertEquals(recipient.general, name)
end

local function confirm(request)
  lu.assertTrue(request:feasible())
  local reply
  local notify = ClientInstance.notifyUI
  ClientInstance.notifyUI = function(client, name, data)
    if name == "ReplyToServer" then reply = data; return end
    return notify(client, name, data)
  end
  request.change = {} -- 客户端派发按钮事件时初始化界面变更表。
  local ok, err = pcall(request.update, request, "Button", "OK", "click", {})
  ClientInstance.notifyUI = notify
  request:_finish()
  if not ok then error(err, 0) end
  lu.assertNotNil(reply)
  return reply
end

function suite:testRunweiMenuConfirmsAndExecutesFourNativeActions()
  scenario(function(room, owner, ally, dying)
    install(room, owner, "wu078", "wu")
    H.addHegMark(owner, "yinyangfish", 1)
    H.addHegMark(owner, "companion", 2)
    H.addHegMark(owner, "vanguard", 1)
    fixture.withSkillRequests(room, "ziqiao__skill_wu078_1", {
      askToChoosePlayers = function() return { ally } end,
    }, function() startPhase(room, owner, Player.Start) end)
    owner.phase = Player.NotActive
    room:setCurrent(ally)
    ally.phase = Player.Play
    room:setPlayerProperty(ally, "hp", ally.maxHp - 1)
    clearCards(room, ally)
    local skill = Fk.skills[SP.RUNWEI_MARK_ATTACHED]
    lu.assertTrue(ally:hasSkill(skill.name, true, true))
    local function use(action)
      local reply
      clientRoom.run(room, function(clients)
        local player = clients[ally.seat]
        local request = ReqPlay:new(player)
        request:setup()
        lu.assertTrue(request:skillButtonValidity(skill.name))
        request:selectSkill(skill.name, { selected = true })
        lu.assertTrue(table.contains(skill:interaction(player).choices, action))
        request:updateInteraction(action)
        reply = confirm(request)
      end)
      lu.assertEquals(reply.interaction_data, action)
      room:handleUseCardReply(ally, reply, nil)
    end
    use("ziqiao_runwei_yinyang_draw")
    lu.assertEquals({ ally:getHandcardNum(), owner:getMark("@!!yinyangfish") }, { 1, 0 })
    use("ziqiao_runwei_companion_draw")
    lu.assertEquals({ ally:getHandcardNum(), owner:getMark("@!!companion") }, { 3, 1 })
    use("ziqiao_runwei_companion_peach")
    lu.assertEquals({ ally.hp, owner:getMark("@!!companion") }, { ally.maxHp, 0 })
    use("ziqiao_runwei_vanguard")
    lu.assertEquals({ ally:getHandcardNum(), owner:getMark("@!!vanguard") }, { 4, 0 })

    -- 濒死求【桃】走响应使用入口，没有出牌阶段的菜单选项。
    H.addHegMark(owner, "companion", 1)
    room:setPlayerProperty(dying, "hp", 1)
    FkTest.setNextReplies(ally, { FkTest.ReplyUseSkill(skill.name, { dying }, {}) })
    room:loseHp(dying, 1)
    lu.assertFalse(dying.dead)
    lu.assertEquals({ dying.hp, owner:getMark("@!!companion") }, { 1, 0 })
  end)
end

local function spendLastFishWithPrelitShuanghuai(accept)
  scenario(function(room, owner)
    install(room, owner, "wu078", "wu")
    owner:hideGeneral(false)
    local name = "ziqiao__skill_wu078_2"
    room.callbacks.prelight(room, owner.id, { "", "prelight", name, "true" })
    lu.assertTrue(table.contains(owner.prelighted_skills, Fk.skills[name]))
    lu.assertFalse(owner:hasShownSkill(name))
    for _, kind in ipairs(SP.HEG_MARKS) do room:setPlayerMark(owner, "@!!" .. kind, 0) end
    H.addHegMark(owner, "yinyangfish", 1)
    room:setCurrent(owner)
    owner.phase = Player.Play
    local before = owner:getHandcardNum()
    FkTest.setNextReplies(owner, { accept and "1" or "" })
    room:handleUseCardReply(owner, FkTest.ReplyUseSkill("yinyangfish_skill&", {}, {}), nil)
    lu.assertEquals(SP.totalHegMarks(owner), 0)
    lu.assertEquals(owner.general, accept and "ziqiao_heg__wu078" or "anjiang")
    lu.assertEquals(owner:getHandcardNum() - before, accept and 2 or 1)
  end)
end

function suite:testPrelitShuanghuaiRevealsAndDrawsAfterSpendingLastFish()
  spendLastFishWithPrelitShuanghuai(true)
end

function suite:testPrelitShuanghuaiMayDeclineRevealing()
  spendLastFishWithPrelitShuanghuai(false)
end

function suite:testShuanghuaiDoesNotDrawWhenDianhouExpiresButCiRemains()
  scenario(function(room, owner)
    install(room, owner, "wu078", "wu")
    for _, kind in ipairs(SP.HEG_MARKS) do room:setPlayerMark(owner, SP.hegMarkKey(kind), 0) end
    Ci.save(room, owner, { "ziqiao_heg__jin004" })
    Dianhou.grant(room, owner)
    local hand = owner:getHandcardNum()

    room.logic:trigger(fk.TurnStart, owner, TurnData:new(owner, "game_rule", {}))

    lu.assertEquals(owner:getMark(Dianhou.mark), 0)
    lu.assertEquals(Ci.cards(owner), { "ziqiao_heg__jin004" })
    lu.assertEquals(owner:getHandcardNum(), hand)
    lu.assertEquals(SP.totalHegMarks(owner), 1)
  end)
end

function suite:testEmptyHandCannotUseWoodForShuanghuaiEffectDiscard()
  scenario(function(room, lord, owner)
    install(room, lord, "em_wu010", "wu")
    install(room, owner, "wu078", "wu")
    clearCards(room, owner)
    local wood = give(room, lord)
    lord:addToPile(Wood.pile, { wood }, true, Wood.source)
    local hp = owner.hp
    fixture.withSkillRequests(room, "ziqiao__skill_wu078_2", {
      askToChoice = function() error("失去体力是唯一合法选项") end,
    }, function() startPhase(room, owner, Player.Finish) end)
    lu.assertEquals({ owner.hp, owner:getMark("@!!companion") }, { hp - 1, 1 })
    lu.assertTrue(table.contains(lord:getPile(Wood.pile), wood))
  end)
end

function suite:testLanqieCardsFollowTheirGeneral()
  scenario(function(room, owner, ally)
    install(room, owner, "shuxxx", "shu")
    install(room, ally, "shu002", "shu")
    local id = give(room, owner)
    fixture.withSkillRequests(room, "ziqiao__skill_shuxxx_1", {
      askToSkillInvoke = function() return true end,
    }, function() room:throwCard({ id }, "test", owner, owner) end)
    lu.assertEquals(owner:getPile(SP.LANQIE_PILE), { id })
    exchangeMain(room, owner, ally)
    lu.assertEquals(owner:getPile(SP.LANQIE_PILE), {})
    lu.assertEquals(ally:getPile(SP.LANQIE_PILE), { id })
  end)
end

function suite:testAllHitLanqieStaysInvalidAcrossExchange()
  scenario(function(room, owner, ally)
    install(room, owner, "shuxxx", "shu")
    install(room, ally, "shu002", "shu")
    clearCards(room, owner)
    clearCards(room, ally)
    local id = give(room, owner)
    local name = "ziqiao__skill_shuxxx_1"
    fixture.withSkillRequests(room, name, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { ally } end,
      askToYiji = function() return {} end,
    }, function()
      room:throwCard({ id }, "test", owner, owner)
      room.logic:trigger(fk.TurnEnd, owner, {})
    end)
    lu.assertFalse(Fk.skills[name]:isEffectable(owner))
    exchangeMain(room, owner, ally)
    lu.assertFalse(Fk.skills[name]:isEffectable(ally))
    lu.assertEquals(owner:getMark(SP.LANQIE_INVALID), 0)
  end)
end

function suite:testYuepingStillExcludesPreviouslyChosenPlayerAfterExchange()
  scenario(function(room, owner, successor, chosen, other)
    install(room, owner, "han028", "han")
    install(room, successor, "han001", "han")
    local function rate(holder, firstTime)
      give(room, chosen)
      give(room, other)
      local asked = false
      fixture.withSkillRequests(room, "ziqiao__skill_han028_1", {
        askToSkillInvoke = function() return true end,
        askToChoosePlayers = function(self, who, params)
          asked = true
          lu.assertEquals(table.contains(params.targets, chosen), firstTime)
          return { firstTime and chosen or other }
        end,
      }, function() room.logic:trigger(fk.RoundEnd, holder, {}) end)
      lu.assertTrue(asked)
    end
    rate(owner, true)
    exchangeMain(room, owner, successor)
    rate(successor, false)
  end)
end

function suite:testGuishuLastCardFollowsGeneralWithinSameTurn()
  scenario(function(room, owner, ally, target)
    install(room, owner, "qun058", "qun")
    install(room, ally, "qun047", "qun")
    clearCards(room, owner)
    clearCards(room, ally)
    give(room, target)
    local skill = Fk.skills["ziqiao__skill_qun058_2"]
    local first = give(room, owner, "ziqiao__slash", Card.Spade)
    local second = give(room, ally, "ziqiao__slash", Card.Spade)
    FkTest.setNextReplies(owner, {
      { card = { skill = skill.name, subcards = { first } }, targets = { target.id }, interaction_data = "ziqiao__known_both" },
      "known_both_hand", "", "",
    })
    local checked = false
    local original = room.logic.trigger
    room.logic.trigger = function(self, event, player, data, refresh)
      local result, triggered = original(self, event, player, data, refresh)
      if event == fk.CardUseFinished and not refresh and player == owner and data.card.skillName == skill.name then
        lu.assertEquals(owner:getMark(SP.GUISHU_LAST), "ziqiao__known_both")
        exchangeMain(room, owner, ally)
        skill.interaction.data = "ziqiao__known_both"
        lu.assertNil(skill:viewAs(ally, { second }))
        skill.interaction.data = "ziqiao__befriend_attacking"
        lu.assertNotNil(skill:viewAs(ally, { second }))
        checked = true
      end
      return result, triggered
    end
    room:setCurrent(owner)
    GameEvent.Turn:create(TurnData:new(owner, "game_rule", { Player.Play })):exec()
    room.logic.trigger = original
    lu.assertTrue(checked)
  end)
end

function suite:testQimeiDoesNotSpendTriggerOnEqualHandExchange()
  scenario(function(room, owner, partner)
    install(room, owner, "jin088", "jin")
    clearCards(room, owner)
    clearCards(room, partner)
    local a, b = give(room, owner), give(room, partner)
    fixture.withSkillRequests(room, "ziqiao__skill_jin088_1", {
      askToChoosePlayers = function() return { partner } end,
    }, function() startPhase(room, owner, Player.Start) end)
    lu.assertEquals(owner:getMark(SP.QIMEI_PARTNER), partner.id)
    room:moveCards(
      { ids = { a }, from = owner, to = partner, toArea = Card.PlayerHand, moveReason = fk.ReasonExchange, skillName = "test" },
      { ids = { b }, from = partner, to = owner, toArea = Card.PlayerHand, moveReason = fk.ReasonExchange, skillName = "test" })
    lu.assertEquals({ owner:getHandcardNum(), partner:getHandcardNum(), owner:getMark(SP.QIMEI_HAND_DONE) }, { 1, 1, 0 })
    give(room, owner)
    give(room, partner)
    lu.assertEquals({ owner:getHandcardNum(), partner:getHandcardNum(), owner:getMark(SP.QIMEI_HAND_DONE) }, { 3, 2, 1 })
  end)
end

function suite:testLimengCanSelectAndPaySharedNonBasicCard()
  scenario(function(room, lord, owner)
    install(room, lord, "em_wu010", "wu")
    local name = "ziqiao__skill_jin058_2"
    room:handleAddLoseSkills(owner, name, nil, true, false)
    clearCards(room, owner)
    local blade = give(room, lord, "ziqiao__blade", Card.Spade)
    local basic = give(room, lord)
    lord:addToPile(Wood.pile, { blade, basic }, true, Wood.source)
    local picker = Fk.skills["#ziqiao__skill_jin058_2_select"]
    local reply
    clientRoom.run(room, function(clients)
      local request = ReqActive:new(clients[owner.seat], { picker.name, "", true, {} })
      request:setup()
      lu.assertTrue(table.contains(request.expanded_piles["_extra"] or {}, blade))
      lu.assertTrue(request:cardValidity(blade))
      lu.assertFalse(request:cardValidity(basic))
      request:selectCard(blade, { selected = true })
      for _, target in ipairs({ lord, owner }) do
        lu.assertTrue(request:targetValidity(target.id))
        request:selectTarget(target.id, { selected = true })
      end
      reply = confirm(request)
    end)
    local hpLord, hpOwner = lord.hp, owner.hp
    FkTest.setNextReplies(owner, { reply })
    startPhase(room, owner, Player.Finish)
    lu.assertEquals(room:getCardArea(blade), Card.DiscardPile)
    lu.assertTrue(table.contains(lord:getPile(Wood.pile), basic))
    lu.assertEquals({ lord.hp, owner.hp }, { hpLord - 1, hpOwner - 1 })
  end)
end

-- 通过真正的回合和火【杀】留下伤害事件，检查被防止的伤害对后续技能的影响。
local function playTurnWithPreventedSlash(room, source, target, afterSlash)
  local armor = room:printCard("ziqiao__peace_spell", Card.Heart, 3)
  room:moveCardIntoEquip(target, armor.id, "test", true)
  clearCards(room, source)
  local blade = room:printCard("ziqiao__blade", Card.Spade, 5)
  room:moveCardIntoEquip(source, blade.id, "test", true)
  room:setCurrent(source)
  local played = false
  local original = room.logic.trigger
  room.logic.trigger = function(self, event, player, data, refresh)
    local result, triggered = original(self, event, player, data, refresh)
    if event == fk.EventPhaseStart and not refresh and player == source and source.phase == Player.Play and not played then
      played = true
      local hp = target.hp
      room:useVirtualCard("ziqiao__fire__slash", nil, source, target, "test", true)
      lu.assertEquals(target.hp, hp)
      if afterSlash then afterSlash() end
    end
    return result, triggered
  end
  FkTest.setNextReplies(source, { "" })
  GameEvent.Turn:create(TurnData:new(source, "game_rule", { Player.Play, Player.Finish })):exec()
  room.logic.trigger = original
  lu.assertTrue(played)
  return blade.id
end

function suite:testPreventedFireSlashDoesNotBlockLiuzhu()
  scenario(function(room, source, target)
    install(room, target, "shu018a", "shu")
    local weapon
    fixture.withSkillRequests(room, "ziqiao__skill_shu018a_2", {
      askToChooseCards = function() return { source:getCardIds("e")[1] } end,
    }, function() weapon = playTurnWithPreventedSlash(room, source, target) end)
    lu.assertTrue(table.contains(target:getCardIds("e"), weapon))
  end)
end

function suite:testPreventedFireSlashDoesNotSpendFirstDamageForZhukou()
  scenario(function(room, source, target, other)
    install(room, source, "wu088", "wu")
    local asked = false
    fixture.withSkillRequests(room, "ziqiao__skill_wu088_1", {
      askToSkillInvoke = function() asked = true; return true end,
    }, function()
      playTurnWithPreventedSlash(room, source, target, function()
        lu.assertFalse(asked)
        room:damage { from = source, to = other, damage = 1, skillName = "test" }
      end)
    end)
    lu.assertTrue(asked)
  end)
end

local function playRequest(room, player)
  local board = Fk:getBoardGame(room:getSettings("gameMode"))
  local client = board.client_klass:new(ClientInstance.client)
  return client.request_handlers.PlayCard:new(player)
end

local function selectSlash(room, owner, target, id, expectsQuezuPrompt)
  local reply
  clientRoom.run(room, function(clients)
    local request = playRequest(room, clients[owner.seat])
    request:setup()
    lu.assertTrue(request:cardValidity(id))
    request:selectCard(id, { selected = true })
    request:selectTarget(target.id, { selected = true })
    if expectsQuezuPrompt ~= nil then
      request.change = {}
      request:updatePrompt()
      lu.assertEquals(request.prompt == "#ziqiao__slash_quezu", expectsQuezuPrompt)
    end
    reply = confirm(request)
  end)
  return room:handleUseCardReply(owner, reply, nil)
end

local function giveGujunSlash(room, owner)
  local card = assert(table.find(Fk.cards, function(c)
    return c.name == "ziqiao__thunder__slash" and c.suit == Card.Spade and c.number == 9
  end))
  room:obtainCard(owner, card.id, false, fk.ReasonJustMove)
  return card.id
end

local function playQuezuSlash(previousUses, accept, targetBypass)
  scenario(function(room, owner, target)
    install(room, owner, "jin046", "jin")
    room:setCurrent(owner)
    owner.phase = Player.Play
    for _, p in ipairs(room.players) do clearCards(room, p) end
    local id = giveGujunSlash(room, owner)
    local adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    lu.assertFalse(adaptation.conditionSatisfied(room, owner, "gujun"))
    lu.assertTrue(adaptation.conditionSatisfied(room, owner, "fujia"))
    if previousUses > 0 then owner:addCardUseHistory("slash", previousUses) end
    if targetBypass then room:setPlayerMark(target, MarkEnum.BypassTimesLimitTo, 1) end
    local hp, prompts = target.hp, 0
    local required = previousUses == 1 and not targetBypass
    local invoked = required or accept
    FkTest.setNextReplies(target, { "__cancel" })
    fixture.withSkillRequests(room, "ziqiao__skill_jin046_1", {
      askToSkillInvoke = function() prompts = prompts + 1; return accept end,
    }, function() room:useCard(selectSlash(room, owner, target, id, required)) end)
    lu.assertEquals(prompts, required and 0 or 1)
    lu.assertEquals(owner:usedSkillTimes("ziqiao__skill_jin046_1", Player.HistoryTurn), invoked and 1 or 0)
    lu.assertEquals(target.hp, hp - 1)
    lu.assertEquals(room:getCardArea(id), Card.DiscardPile)
    lu.assertEquals(owner:usedCardTimes("slash", Player.HistoryPhase), previousUses + (invoked and 0 or 1))
  end)
end

function suite:testOverLimitSlashConfirmsQuezuWithoutAnotherQuestion()
  playQuezuSlash(1, false)
end

function suite:testQuezuConfirmsGrantedConvertedSlashOnce()
  scenario(function(room, owner, target)
    install(room, owner, "jin046", "jin")
    room:setCurrent(owner)
    owner.phase = Player.Play
    for _, p in ipairs(room.players) do clearCards(room, p) end
    local material = give(room, owner)
    give(room, owner)
    owner:addCardUseHistory("slash", 1)
    local adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    local skill = fk.CreateSkill { name = "ziqiao_test_granted_slash" }
    skill:addEffect("viewas", {
      filter_pattern = { min_num = 1, max_num = 1, pattern = "." },
      view_as = function(self, player, cards)
        if #cards ~= 1 then return end
        local card = Fk:cloneCard("ziqiao__fire__slash")
        card.skillName = self.name
        card:addSubcards(cards)
        adaptation.setCardEntries(card, { { condition = "gujun", effect = "ignore_times" } })
        return card
      end,
    })
    Fk:addSkill(skill:createSkill())
    room:handleAddLoseSkills(owner, skill.name, nil, false, true)
    local hp, prompts, reply = target.hp, 0
    clientRoom.run(room, function(clients)
      local request = playRequest(room, clients[owner.seat])
      request:setup()
      lu.assertTrue(request:skillButtonValidity(skill.name))
      request:selectSkill(skill.name, { selected = true })
      lu.assertTrue(request:cardValidity(material))
      request:selectCard(material, { selected = true })
      lu.assertEquals(request:getUsingCard().name, "ziqiao__fire__slash")
      lu.assertTrue(request:targetValidity(target.id))
      request:selectTarget(target.id, { selected = true })
      request.change = {}
      request:updatePrompt()
      lu.assertEquals(request.prompt, "#ziqiao__slash_quezu")
      reply = confirm(request)
    end)
    FkTest.setNextReplies(target, { "__cancel" })
    fixture.withSkillRequests(room, "ziqiao__skill_jin046_1", {
      askToSkillInvoke = function() prompts = prompts + 1; return false end,
    }, function() room:handleUseCardReply(owner, reply) end)
    lu.assertEquals(prompts, 0)
    lu.assertEquals(owner:usedSkillTimes("ziqiao__skill_jin046_1", Player.HistoryTurn), 1)
    lu.assertEquals(owner:usedCardTimes("slash", Player.HistoryPhase), 1)
    lu.assertEquals(target.hp, hp - 1)
    lu.assertEquals(room:getCardArea(material), Card.DiscardPile)
  end)
end

local function playBoluSlash(tangHp, spentSlash)
  scenario(function(room, tang, target, xun)
    local adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    install(room, tang, "jin046", "jin")
    install(room, xun, "jin020", "jin")
    for _, player in ipairs(room.players) do clearCards(room, player) end
    local thunder = giveGujunSlash(room, tang)
    local slash = give(room, tang, "ziqiao__slash", Card.Club)
    local heart = give(room, xun, "ziqiao__jink", Card.Heart)
    room:setCurrent(xun)
    xun.phase = Player.Play
    room:handleUseCardReply(xun, FkTest.ReplyUseSkill("ziqiao__skill_jin020_2", { tang }, { heart }), nil)
    lu.assertEquals(adaptation.boluCondition(tang), "canqu")

    xun.phase = Player.NotActive
    room:setCurrent(tang)
    tang.phase = Player.Play
    room:setPlayerProperty(tang, "hp", tangHp)
    if spentSlash then
      FkTest.setNextReplies(target, { "__cancel" })
      room:useCard(selectSlash(room, tang, target, slash))
    end
    lu.assertEquals(adaptation.boluCondition(tang), "canqu")
    lu.assertFalse(adaptation.conditionSatisfied(room, tang, "gujun"))
    lu.assertEquals(adaptation.conditionSatisfied(room, tang, "canqu"), tangHp == 1)
    lu.assertTrue(adaptation.conditionSatisfied(room, tang, "fujia"))

    local hp, prompts = target.hp, 0
    local required = spentSlash and tangHp > 1
    if required then
      clientRoom.run(room, function(clients)
        local request = ReqPlay:new(clients[tang.seat])
        request:setup()
        request:selectCard(thunder, { selected = true })
        request:selectTarget(target.id, { selected = true })
        lu.assertTrue(request:feasible())
        request:selectCard(thunder, { selected = false })
        lu.assertFalse(request:feasible())
        request:_finish()
      end)
      lu.assertEquals(room:getCardArea(thunder), Card.PlayerHand)
      lu.assertEquals(tang:usedSkillTimes("ziqiao__skill_jin046_1", Player.HistoryTurn), 0)
      lu.assertEquals(adaptation.boluCondition(tang), "canqu")
    end
    FkTest.setNextReplies(target, { "__cancel" })
    fixture.withSkillRequests(room, "ziqiao__skill_jin020_1", {
      askToSkillInvoke = function() return false end,
    }, function()
      fixture.withSkillRequests(room, "ziqiao__skill_jin046_1", {
        askToSkillInvoke = function() prompts = prompts + 1; return false end,
      }, function()
        local use = selectSlash(room, tang, target, thunder, required)
        lu.assertEquals(adaptation.boluCondition(tang), "canqu")
        room:useCard(use)
      end)
    end)
    lu.assertEquals(prompts, (not spentSlash and tangHp > 1) and 1 or 0)
    lu.assertEquals(tang:usedSkillTimes("ziqiao__skill_jin046_1", Player.HistoryTurn), required and 1 or 0)
    lu.assertEquals(target.hp, hp - 1)
    lu.assertEquals(room:getCardArea(thunder), Card.DiscardPile)
    lu.assertEquals(tang:usedCardTimes("slash", Player.HistoryPhase), 1)
    lu.assertNil(adaptation.boluCondition(tang))
  end)
end

function suite:testBoluOverLimitSlashConfirmsQuezu()
  playBoluSlash(2, true)
end

function suite:testBoluNaturalCanquBypassesWithoutQuezu()
  playBoluSlash(1, true)
end

function suite:testBoluOrdinarySlashCanDeclineQuezu()
  playBoluSlash(2, false)
end

function suite:testQuezuRefusalPreservesOrdinarySlash()
  playQuezuSlash(0, false)
end

function suite:testQuezuRefusalPreservesTargetBypass()
  playQuezuSlash(1, false, true)
end

function suite:testQuezuAcceptancePreservesOrdinarySlashQuota()
  playQuezuSlash(0, true)
end

local HEYI, ZHIHENG, ALLIANCE = "ziqiao__skill_wu054_1", "ziqiao__skill_wu001_1", "ziqiao__alliance"

local function zhangwenPair(room, owner)
  fixture.installDualGenerals(room, owner, {
    main = "ziqiao_heg__wu001", deputy = "ziqiao_heg__wu054", kingdom = "wu",
  })
  room:setCurrent(owner)
  owner.phase = Player.Play
  clearCards(room, owner)
end

function suite:testBorrowedHuaxingAfterChangingLiuFurenToZhangWen()
  scenario(function(room, owner)
    fixture.installDualGenerals(room, owner, {
      main = "ziqiao_heg__qun009", deputy = "ziqiao_heg__qun234", kingdom = "qun",
    })
    room:setCurrent(owner)
    owner.phase = Player.Play
    room.disabled_generals = {}
    room:setBanner("all_kingdoms", { "han", "wei", "shu", "wu", "qun", "jin" })
    local zhangwen, huaxing = "ziqiao_heg__wu054", Bian.ZUOCI_SKILL
    room.general_pile = { zhangwen, "ziqiao_heg__shu001", "ziqiao_heg__wei001" }
    local dialogs = 0
    fixture.withSkillRequests(room, huaxing, {
      askToCustomDialog = function(_, who, params)
        dialogs = dialogs + 1
        local souls = params.component.prop.candidates
        lu.assertEquals(#souls, 3)
        if dialogs == 1 then
          lu.assertTrue(table.contains(souls, zhangwen))
          return { general = zhangwen, action = "#ziqiao__skill_qun009_1-opt-change" }
        end
        lu.assertFalse(table.contains(souls, zhangwen))
        return { general = souls[1], action = "#ziqiao__skill_qun009_1-opt-remove" }
      end,
    }, function()
      room:handleUseCardReply(owner, FkTest.ReplyUseSkill(huaxing, {}, {}))
      lu.assertEquals(owner.deputyGeneral, zhangwen)
      lu.assertTrue(owner:hasShownSkill(HEYI))
      lu.assertEquals(#Bian.zuociSouls(room, owner), 2)
      lu.assertFalse(Fk.skills[HEYI]:canUse(owner), "无剩余武将牌时不可重用化形")
      room.general_pile = { "ziqiao_heg__han001", "ziqiao_heg__jin001" }
      lu.assertTrue(Fk.skills[HEYI]:canUse(owner))
      room:handleUseCardReply(owner, FkTest.ReplyUseSkill(huaxing, {}, {}))
      lu.assertEquals(dialogs, 1, "普通回包不可重复化形")
      FkTest.setNextReplies(owner, { { huaxing }, "" })
      room:handleUseCardReply(owner, FkTest.ReplyUseSkill(HEYI, {}, {}))
      lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryPhase), 0, "取消借用应保留合纵")
      lu.assertEquals(owner:usedEffectTimes(huaxing, Player.HistoryPhase), 1)

      -- 从原生选择器确认。第一次回包前清空将池，服务端还应复核其他条件。
      local pile = room.general_pile
      local expired = true
      FkTest.setRoomBreakpoint(owner, "AskForUseActiveSkill", function(data)
        if data[1] ~= huaxing then return false end
        local reply = clientRoom.confirmSelection(room, owner, {
          skill_name = data[1], prompt = data[2], cancelable = data[3], extra_data = data[4],
        }, {}, {})
        FkTest.setNextReplies(owner, { reply })
        if expired then room.general_pile = {} end
        return false
      end)
      local function reuse()
        room.logic:trigger(fk.StartPlayCard, owner, {})
        FkTest.setNextReplies(owner, { { huaxing } })
        room:handleUseCardReply(owner, FkTest.ReplyUseSkill(HEYI, {}, {}))
      end
      reuse()
      lu.assertEquals(#room.general_pile, 0)
      lu.assertEquals(dialogs, 1)
      lu.assertEquals(owner:usedEffectTimes(huaxing, Player.HistoryGame), 1)
      lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryPhase), 0)
      room.general_pile, expired = pile, false
      reuse()
      lu.assertEquals(dialogs, 2, "合异借合纵次数应进入第二次化形选魂")
      lu.assertEquals(#room.general_pile, 1)
      lu.assertEquals(#Bian.zuociSouls(room, owner), 2)
      lu.assertEquals(owner:usedEffectTimes(huaxing, Player.HistoryGame), 2)
      lu.assertEquals(owner:usedEffectTimes(huaxing, Player.HistoryPhase), 1)
      lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryPhase), 1)
      lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryGame), 0)
      lu.assertFalse(Fk.skills[HEYI]:canUse(owner))
      room:handleUseCardReply(owner, FkTest.ReplyUseSkill(huaxing, {}, {}))
      lu.assertEquals(dialogs, 2, "将池还有牌也不能第三次主动化形")
    end)
  end)
end

function suite:testTriggeredHuaxingLeavesItsPlayUseAvailableToHeyi()
  scenario(function(room, owner, foe)
    fixture.installDualGenerals(room, owner, {
      main = "ziqiao_heg__qun009", deputy = "ziqiao_heg__wu054", kingdom = "qun",
    })
    room:setCurrent(owner)
    owner.phase = Player.Play
    room.disabled_generals = {}
    room:setBanner("all_kingdoms", { "han", "wei", "shu", "wu", "qun", "jin" })
    room.general_pile = { "ziqiao_heg__shu001", "ziqiao_heg__wei001", "ziqiao_heg__jin001", "ziqiao_heg__han001" }
    fixture.withSkillRequests(room, Bian.ZUOCI_SKILL, {
      askToSkillInvoke = function() return true end,
      askToCustomDialog = function(_, _, params)
        return { general = params.component.prop.candidates[1], action = "#ziqiao__skill_qun009_1-opt-remove" }
      end,
    }, function()
      room:damage { from = foe, to = owner, damage = 1, skillName = "test" }
    end)
    lu.assertEquals(#Bian.zuociSouls(room, owner), 2)
    lu.assertTrue(Fk.skills[Bian.ZUOCI_SKILL]:canUse(owner))
    local _, donors, reusables = Fk.skills[HEYI]:getSkeleton().ziqiaoBorrowOptions(owner)
    lu.assertTrue(table.contains(donors, Bian.ZUOCI_SKILL), "受伤触发化形不应占用主动次数")
    lu.assertFalse(table.contains(reusables, Bian.ZUOCI_SKILL))
    local red = give(room, owner)
    FkTest.setNextReplies(owner, {
      { ALLIANCE }, { Bian.ZUOCI_SKILL }, FkTest.ReplyUseSkill(ALLIANCE, { foe }, { red }),
    })
    room:handleUseCardReply(owner, FkTest.ReplyUseSkill(HEYI, {}, {}))
    lu.assertTrue(table.contains(foe:getCardIds("h"), red))
    lu.assertEquals(owner:usedEffectTimes(Bian.ZUOCI_SKILL, Player.HistoryPhase), 1)
    lu.assertEquals(owner:usedEffectTimes(Bian.ZUOCI_SKILL, Player.HistoryGame), 0)
    lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryPhase), 0)
    lu.assertFalse(Fk.skills[Bian.ZUOCI_SKILL]:canUse(owner))
  end)
end

function suite:testBorrowedZhihengRecordsBothNativeUsesOnSunquan()
  scenario(function(room, owner, ally)
    zhangwenPair(room, owner)
    local one, two = give(room, owner), give(room, owner)
    local before = room.logic.current_event_id
    room:handleUseCardReply(owner, FkTest.ReplyUseSkill(ZHIHENG, {}, { one }))
    FkTest.setNextReplies(owner, { { ZHIHENG }, FkTest.ReplyUseSkill(ZHIHENG, {}, { two }) })
    room:handleUseCardReply(owner, FkTest.ReplyUseSkill(HEYI, {}, {}))
    local events = room.logic:getEventsByRule(GameEvent.SkillEffect, 3, function(e)
      return e.data.who == owner and e.data.skill.name == ZHIHENG
    end, before)
    lu.assertEquals(#events, 2)
    lu.assertEquals({ room:getCardArea(one), room:getCardArea(two) }, { Card.DiscardPile, Card.DiscardPile })
    lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryPhase), 1)
    lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryGame), 0)
    exchangeMain(room, owner, ally)
    lu.assertEquals(ally:usedEffectTimes(ZHIHENG, Player.HistoryGame), 2)
    lu.assertEquals(ally:usedEffectTimes(ZHIHENG, Player.HistoryPhase), 1)
    lu.assertEquals(owner:usedEffectTimes(ZHIHENG, Player.HistoryGame), 0)
  end)
end

function suite:testBorrowingUnusedZhihengLeavesOrdinaryAllianceAvailable()
  scenario(function(room, owner, ally, target)
    zhangwenPair(room, owner)
    local one, two = give(room, owner), give(room, owner)
    FkTest.setNextReplies(owner, { { ALLIANCE }, { ZHIHENG }, FkTest.ReplyUseSkill(ALLIANCE, { target }, { one }) })
    room:handleUseCardReply(owner, FkTest.ReplyUseSkill(HEYI, {}, {}))
    lu.assertTrue(table.contains(target:getCardIds("h"), one))
    lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryGame), 1)
    lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryPhase), 0)
    room:handleUseCardReply(owner, FkTest.ReplyUseSkill(ALLIANCE, { target }, { two }))
    lu.assertTrue(table.contains(target:getCardIds("h"), two))
    lu.assertEquals(owner:usedSkillTimes(ALLIANCE, Player.HistoryPhase), 1)
    exchangeMain(room, owner, ally)
    lu.assertEquals(ally:usedEffectTimes(ZHIHENG, Player.HistoryPhase), 1)
    lu.assertEquals(ally:usedEffectTimes(ZHIHENG, Player.HistoryGame), 0)
  end)
end

function suite:testYinbingTransferringZePreservesItsProtectedTarget()
  scenario(function(room, owner, ally, target, other)
    local function statusOf(who, id)
      return table.find(SkillStatus.forPlayer(who, true), function(item) return item.id == id end)
    end
    install(room, owner, "wu041", "wu")
    room:setPlayerProperty(owner, "hp", 3)
    fixture.withSkillRequests(room, "ziqiao__skill_wu041_1", {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { target } end,
    }, function() startPhase(room, owner, Player.Finish) end)
    local ze = table.simpleClone(owner:getPile("ziqiao_sp_ze"))
    lu.assertEquals(#ze, 2)
    local targetSeat = Fk:translate("seat#" .. target.seat)
    local ownerSeat = Fk:translate("seat#" .. owner.seat)
    local allySeat = Fk:translate("seat#" .. ally.seat)
    lu.assertEquals(statusOf(owner, SP.ZE_PILE).title, "帻")
    lu.assertEquals(statusOf(owner, SP.ZE_PILE).value, "2")
    lu.assertEquals(statusOf(owner, SP.ZE_PILE).description, ("〖引兵〗保护%s，剩余2张“帻”。"):format(targetSeat))
    lu.assertEquals(statusOf(target, SP.YINBING_PROTECTED).title, "引兵保护")
    lu.assertEquals(statusOf(target, SP.YINBING_PROTECTED).value, "")
    lu.assertEquals(statusOf(target, SP.YINBING_PROTECTED).description, ("被%s的〖引兵〗保护，剩余2张“帻”。"):format(ownerSeat))
    lu.assertNil(statusOf(ally, SP.ZE_PILE))

    exchangeMain(room, owner, ally)
    lu.assertEquals(ally:getPile("ziqiao_sp_ze"), ze)
    lu.assertEquals(owner:getPile("ziqiao_sp_ze"), {})
    lu.assertNil(statusOf(owner, SP.ZE_PILE), "交出祖茂后原持有者不再显示保护目标状态")
    lu.assertEquals(statusOf(ally, SP.ZE_PILE).title, "帻")
    lu.assertEquals(statusOf(ally, SP.ZE_PILE).value, "2")
    lu.assertEquals(statusOf(ally, SP.ZE_PILE).description, ("〖引兵〗保护%s，剩余2张“帻”。"):format(targetSeat))
    lu.assertEquals(statusOf(target, SP.YINBING_PROTECTED).title, "引兵保护")
    lu.assertEquals(statusOf(target, SP.YINBING_PROTECTED).description, ("被%s的〖引兵〗保护，剩余2张“帻”。"):format(allySeat))

    local hp, otherHp = target.hp, other.hp
    room:damage { to = other, damage = 1 }
    lu.assertEquals(other.hp, otherHp - 1)
    lu.assertEquals(#ally:getPile("ziqiao_sp_ze"), 2)
    fixture.withSkillRequests(room, "ziqiao__skill_wu041_1", {
      askToChooseCard = function(_, who)
        lu.assertIs(who, ally)
        return ze[2]
      end,
    }, function() room:damage { to = target, damage = 1 } end)
    lu.assertEquals(target.hp, hp)
    lu.assertEquals(ally:getPile("ziqiao_sp_ze"), { ze[1] })
    lu.assertEquals(room:getCardArea(ze[2]), Card.DiscardPile)
    lu.assertEquals(statusOf(ally, SP.ZE_PILE).value, "1")
    lu.assertEquals(statusOf(ally, SP.ZE_PILE).description, ("〖引兵〗保护%s，剩余1张“帻”。"):format(targetSeat))
    lu.assertEquals(statusOf(target, SP.YINBING_PROTECTED).description, ("被%s的〖引兵〗保护，剩余1张“帻”。"):format(allySeat))

    -- 持帻者临时移出游戏时暂停显示，归位后自动恢复
    room:setPlayerMark(ally, MarkEnum.PlayerRemoved, 1)
    room.logic:trigger(H.PlayerRemoved, ally, { who = ally })
    lu.assertNil(statusOf(ally, SP.ZE_PILE))
    lu.assertNil(statusOf(target, SP.YINBING_PROTECTED))
    room:setPlayerMark(ally, MarkEnum.PlayerRemoved, 0)
    room.logic:trigger(H.PlayerRemoved, ally, { who = ally })
    lu.assertEquals(statusOf(ally, SP.ZE_PILE).value, "1")
    lu.assertEquals(statusOf(ally, SP.ZE_PILE).description, ("〖引兵〗保护%s，剩余1张“帻”。"):format(targetSeat))
    lu.assertEquals(statusOf(target, SP.YINBING_PROTECTED).description, ("被%s的〖引兵〗保护，剩余1张“帻”。"):format(allySeat))
  end)
end

local function changePresence(room, player, removed)
  room:setPlayerMark(player, MarkEnum.PlayerRemoved, removed and 1 or 0)
  room.logic:trigger(H.PlayerRemoved, player, { who = player })
end

local function grantRunwei(room, owner, ally)
  install(room, owner, "wu078", "wu")
  H.addHegMark(owner, "yinyangfish", 1)
  fixture.withSkillRequests(room, "ziqiao__skill_wu078_1", {
    askToChoosePlayers = function() return { ally } end,
  }, function() startPhase(room, owner, Player.Start) end)
end

function suite:testRunweiResumesAfterRecipientOrOwnerReturns()
  scenario(function(room, owner, ally)
    grantRunwei(room, owner, ally)
    for _, absent in ipairs({ ally, owner }) do
      changePresence(room, absent, true)
      lu.assertEquals(ally:getTableMark(SP.RUNWEI_OWNERS), { owner.id })
      lu.assertEquals(#SP.runweiSources(room, ally), 0)
      lu.assertFalse(ally:hasSkill(SP.RUNWEI_MARK_ATTACHED, true, true))
      changePresence(room, absent, false)
      lu.assertEquals(table.map(SP.runweiSources(room, ally), Util.IdMapper), { owner.id })
      lu.assertTrue(ally:hasSkill(SP.RUNWEI_MARK_ATTACHED, true, true))
    end
    room:setCurrent(ally)
    ally.phase = Player.Play
    local before = ally:getHandcardNum()
    local reply = FkTest.ReplyUseSkill(SP.RUNWEI_MARK_ATTACHED, {}, {})
    reply.interaction_data = "ziqiao_runwei_yinyang_draw"
    room:handleUseCardReply(ally, reply)
    lu.assertEquals({ ally:getHandcardNum(), owner:getMark("@!!yinyangfish") }, { before + 1, 0 })
  end)
end

function suite:testRunweiExpiresWhileRecipientIsAbsent()
  scenario(function(room, owner, ally)
    grantRunwei(room, owner, ally)
    changePresence(room, ally, true)
    room.logic:trigger(fk.TurnStart, owner, { who = owner })
    changePresence(room, ally, false)
    lu.assertEquals(ally:getTableMark(SP.RUNWEI_OWNERS), {})
    lu.assertFalse(ally:hasSkill(SP.RUNWEI_MARK_ATTACHED, true, true))
  end)
end

function suite:testStandardRoomDoesNotInstallSPDeclarationListener()
  local room = rooms.createRoom { mode = "aaa_role_mode", realSelection = true,
    settings = { generalNum = 2, enableDeputy = false } }
  local player, count = room.players[1], nil
  FkTest.runInRoom(function()
    room.logic:trigger(fk.AfterCardUseDeclared, player, { from = player, card = Fk:cloneCard("slash") })
    count = player:getMark(SP.TURN_USE_COUNT)
  end)
  lu.assertFalse(room:hasSkill("ziqiao__sp_rules"))
  lu.assertEquals(count, 0)
end

function suite:testHanjinRoomInstallsSPDeclarationListenerOnce()
  scenario(function(room, owner, ally)
    lu.assertTrue(room:hasSkill("ziqiao__sp_rules"))
    local n = owner:getMark(SP.TURN_USE_COUNT)
    room.logic:trigger(fk.AfterCardUseDeclared, owner, { from = owner, card = Fk:cloneCard("slash") })
    lu.assertEquals(owner:getMark(SP.TURN_USE_COUNT), n + 1)
    lu.assertEquals(ally:getMark(SP.TURN_USE_COUNT), 0)
  end)
end

return { name = "ziqiao_sp_interactions" }
