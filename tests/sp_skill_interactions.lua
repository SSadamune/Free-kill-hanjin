-- SP 技能与原生出牌请求、国战标记、交换武将和公共弃牌的交互。
local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local clientRoom = __dofile("../../../tests/support/client_room.lua")
local H = require "packages.hegemony.util"
local SP = require "packages.qiao.pkg.qiao_sp.common"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local Wood = require "packages.qiao.pkg.qiao_bingqing.fa_sunce"
local ReqPlay = require "ltk.core.request_type.play_card"
local ReqActive = require "ltk.core.request_type.active_skill"

Testqiao_sp_interactions = { tearDown = rooms.clearRoom }
local suite = Testqiao_sp_interactions

local function scenario(fn)
  local room = rooms.initBlankQiaoRoom { "wu", "wu", "jin", "han", "wei", "shu", "qun", "han" }
  local ok, err
  FkTest.runInRoom(function() ok, err = pcall(fn, room, table.unpack(room.players)) end)
  if not ok then error(err or "房间未完成结算", 0) end
end

local function install(room, player, code, kingdom)
  fixture.installDualGenerals(room, player, {
    main = "qiao_heg__" .. code, deputy = "qiao_test__" .. kingdom .. "_2", kingdom = kingdom,
  })
end

local function clearCards(room, player)
  local ids = player:getCardIds("he")
  if #ids > 0 then room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test") end
end

local function give(room, player, name, suit)
  local card = room:printCard(name or "qiao__jink", suit or Card.Heart, 8)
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
  local ok, err = pcall(request.doOKButton, request)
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
    fixture.withSkillRequests(room, "qiao__skill_wu078_1", {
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
    use("qiao_runwei_yinyang_draw")
    lu.assertEquals({ ally:getHandcardNum(), owner:getMark("@!!yinyangfish") }, { 1, 0 })
    use("qiao_runwei_companion_draw")
    lu.assertEquals({ ally:getHandcardNum(), owner:getMark("@!!companion") }, { 3, 1 })
    use("qiao_runwei_companion_peach")
    lu.assertEquals({ ally.hp, owner:getMark("@!!companion") }, { ally.maxHp, 0 })
    use("qiao_runwei_vanguard")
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
    local name = "qiao__skill_wu078_2"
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
    lu.assertEquals(owner.general, accept and "qiao_heg__wu078" or "anjiang")
    lu.assertEquals(owner:getHandcardNum() - before, accept and 2 or 1)
  end)
end

function suite:testPrelitShuanghuaiRevealsAndDrawsAfterSpendingLastFish()
  spendLastFishWithPrelitShuanghuai(true)
end

function suite:testPrelitShuanghuaiMayDeclineRevealing()
  spendLastFishWithPrelitShuanghuai(false)
end

function suite:testEmptyHandCannotUseWoodForShuanghuaiEffectDiscard()
  scenario(function(room, lord, owner)
    install(room, lord, "em_wu010", "wu")
    install(room, owner, "wu078", "wu")
    clearCards(room, owner)
    local wood = give(room, lord)
    lord:addToPile(Wood.pile, { wood }, true, Wood.source)
    local hp = owner.hp
    fixture.withSkillRequests(room, "qiao__skill_wu078_2", {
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
    fixture.withSkillRequests(room, "qiao__skill_shuxxx_1", {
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
    local name = "qiao__skill_shuxxx_1"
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
      fixture.withSkillRequests(room, "qiao__skill_han028_1", {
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
    local skill = Fk.skills["qiao__skill_qun058_2"]
    local first = give(room, owner, "qiao__slash", Card.Spade)
    local second = give(room, ally, "qiao__slash", Card.Spade)
    FkTest.setNextReplies(owner, {
      { card = { skill = skill.name, subcards = { first } }, targets = { target.id }, interaction_data = "qiao__known_both" },
      "known_both_hand", "", "",
    })
    local checked = false
    local original = room.logic.trigger
    room.logic.trigger = function(self, event, player, data, refresh)
      local result, triggered = original(self, event, player, data, refresh)
      if event == fk.CardUseFinished and not refresh and player == owner and data.card.skillName == skill.name then
        lu.assertEquals(owner:getMark(SP.GUISHU_LAST), "qiao__known_both")
        exchangeMain(room, owner, ally)
        skill.interaction.data = "qiao__known_both"
        lu.assertNil(skill:viewAs(ally, { second }))
        skill.interaction.data = "qiao__befriend_attacking"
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
    fixture.withSkillRequests(room, "qiao__skill_jin088_1", {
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
    local name = "qiao__skill_jin058_2"
    room:handleAddLoseSkills(owner, name, nil, true, false)
    clearCards(room, owner)
    local blade = give(room, lord, "qiao__blade", Card.Spade)
    local basic = give(room, lord)
    lord:addToPile(Wood.pile, { blade, basic }, true, Wood.source)
    local picker = Fk.skills["#qiao__skill_jin058_2_select"]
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
  local armor = room:printCard("qiao__peace_spell", Card.Heart, 3)
  room:moveCardIntoEquip(target, armor.id, "test", true)
  clearCards(room, source)
  local blade = room:printCard("qiao__blade", Card.Spade, 5)
  room:moveCardIntoEquip(source, blade.id, "test", true)
  room:setCurrent(source)
  local played = false
  local original = room.logic.trigger
  room.logic.trigger = function(self, event, player, data, refresh)
    local result, triggered = original(self, event, player, data, refresh)
    if event == fk.EventPhaseStart and not refresh and player == source and source.phase == Player.Play and not played then
      played = true
      local hp = target.hp
      room:useVirtualCard("qiao__fire__slash", nil, source, target, "test", true)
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
    fixture.withSkillRequests(room, "qiao__skill_shu018a_2", {
      askToChooseCards = function() return { source:getCardIds("e")[1] } end,
    }, function() weapon = playTurnWithPreventedSlash(room, source, target) end)
    lu.assertTrue(table.contains(target:getCardIds("e"), weapon))
  end)
end

function suite:testPreventedFireSlashDoesNotSpendFirstDamageForZhukou()
  scenario(function(room, source, target, other)
    install(room, source, "wu088", "wu")
    local asked = false
    fixture.withSkillRequests(room, "qiao__skill_wu088_1", {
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

return { name = "qiao_sp_interactions" }
