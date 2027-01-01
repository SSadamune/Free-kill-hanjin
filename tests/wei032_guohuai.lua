-- WEI032 郭淮：精策事件计数、疲攻给牌、屏御请求窗口静态主流程。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local DATA = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.data.zhen_shi_wei"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"

local JINGCE = "ziqiao__skill_wei032_1"
local PIGONG = "ziqiao__skill_wei032_2"
local PINGYU = "ziqiao__skill_wei032_3"

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function p(n) return FkTest.room.players[n] end

local function give(player, name, suit, number)
  local id
  inRoom(function()
    local card = FkTest.room:printCard(name, suit or Card.Spade, number or 7)
    FkTest.room:obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end

Testziqiao_wei032_guohuai = {
  setup = function()
    Fk.currentResponsePattern = nil
    local room = support.initZiqiaoRoom()
    inRoom(function() skill_test.installBlankGenerals(room, "han") end)
  end,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_wei032_guohuai:testDataFragment()
  local general = DATA.generals[1]
  lu.assertEquals(general.id, "ziqiao_heg__wei032")
  lu.assertNotNil(Fk.generals["ziqiao_heg__wei032"], "正式将池尚未合入 WEI032")
  lu.assertEquals(general.mainHpAdjust, -1)
  lu.assertEquals(general.skills[2].tags[1], "MainPlace")
  lu.assertEquals(general.skills[3].tags[1], "DeputyPlace")
end

function Testziqiao_wei032_guohuai:testJingCeCountsUseAndResponseEvents()
  local me = p(1)
  inRoom(function()
    FkTest.room:handleAddLoseSkills(me, JINGCE, nil, false, true)
    FkTest.room.logic:trigger(fk.AfterCardUseDeclared, me, { card = Fk:cloneCard("slash") })
    FkTest.room.logic:trigger(fk.CardResponding, me, { card = Fk:cloneCard("jink") })
    me.hp = 1
  end)
  local before = #me:getCardIds("h")
  skill_test.withSkillRequests(FkTest.room, JINGCE, {
    askToSkillInvoke = function(self, who, params, original)
      if params.skill_name == JINGCE then return true end
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      FkTest.room.logic:trigger(fk.TurnEnd, me, TurnData:new(me, "game_rule", { Player.Start }))
    end)
  end)
  lu.assertEquals(#me:getCardIds("h"), before + 1, "事件数大于体力值摸1，不按材料张数")
end

function Testziqiao_wei032_guohuai:testJingCeReadsPublicHistoryBeforeAcquisition()
  local me, target = p(1), p(2)
  local slash = give(me, "ziqiao__slash", Card.Spade, 2)
  inRoom(function()
    FkTest.room.current = me
    me.phase = Player.Play
    FkTest.room:useCard {
      from = me, tos = { target }, card = Fk:getCardById(slash),
    }
    me.hp = 1
    FkTest.room:handleAddLoseSkills(me, JINGCE, nil, false, true)
  end)
  local before = #me:getCardIds("h")
  skill_test.withSkillRequests(FkTest.room, JINGCE, {
    askToSkillInvoke = function(self, who, params, original)
      if params.skill_name == JINGCE then return true end
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      FkTest.room.logic:trigger(fk.TurnEnd, me, TurnData:new(me, "game_rule", { Player.Start }))
    end)
  end)
  lu.assertEquals(#me:getCardIds("h"), before + 2,
    "取得精策前的本回合使用也应计入；等于体力值时摸2")
end

local function checkPingYuAgainstSlash(fromMark, diagramSuit)
  local room, guohuai, target, source = FkTest.room, p(1), p(2), p(3)
  local jink
  if not fromMark and not diagramSuit then jink = give(guohuai, "ziqiao__jink", Card.Heart, 2) end
  local slash = give(source, "ziqiao__slash", Card.Spade, 3)
  local requested = 0
  inRoom(function()
    room:handleAddLoseSkills(guohuai, PINGYU, nil, false, true)
    guohuai:revealGeneral(false)
    lu.assertTrue(guohuai:hasShownSkill(PINGYU), "屏御来源应已明置")
    room:setPlayerProperty(guohuai, "kingdom", "han"); guohuai.kingdom = "han"
    room:setPlayerProperty(target, "kingdom", "han"); target.kingdom = "han"
    room.current = source
    target.hp = target.maxHp
    if fromMark then Dianhou.grant(room, guohuai) end
    if diagramSuit then
      room:moveCardIntoEquip(guohuai, room:printCard("ziqiao__eight_diagram", Card.Spade, 2).id, "test", true, guohuai)
      room:moveCardTo(room:printCard("ziqiao__slash", diagramSuit, 1), Card.DrawPile)
    end
  end)

  skill_test.withSkillRequests(room, PINGYU, {
    askToChoice = function(self, who, params, original)
      if params.skill_name == PINGYU then requested = requested + 1; return "request" end
      return original(self, who, params)
    end,
    askToSkillInvoke = function(self, who, params, original)
      if params.skill_name == PINGYU then return true end
      return original(self, who, params)
    end,
    askToResponse = function(self, who, params, original)
      if diagramSuit then
        FkTest.setNextReplies(who, { "1" })
        return original(self, who, params)
      end
      if fromMark then
        FkTest.setNextReplies(who, { {
          card = { skill = Dianhou.skill, subcards = {} }, targets = {}, interaction_data = "ziqiao__jink",
        } })
        return original(self, who, params)
      end
      return { from = who, card = Fk:getCardById(jink), extra_data = {} }
    end,
  }, function()
    inRoom(function()
      room:useCard {
        from = source, tos = { target }, card = Fk:getCardById(slash),
      }
    end)
  end)

  lu.assertEquals(requested, 1, "真实杀请求应先让目标选择请求郭淮")
  if diagramSuit == Card.Spade then
    lu.assertEquals(target.hp, target.maxHp - 1)
    return
  end
  lu.assertEquals(target.hp, target.maxHp, "郭淮的闪应抵消原杀，请求者不掉血")
  if jink then
    lu.assertEquals(room:getCardArea(jink), Card.DiscardPile, "实际打出的是郭淮的闪")
    lu.assertFalse(table.contains(guohuai:getCardIds(Player.Hand), jink))
  else
    local responses = room.logic:getEventsOfScope(GameEvent.RespondCard, 2, function(event)
      return event.data.from == guohuai and event.data.card.trueName == "jink"
    end, Player.HistoryGame)
    local uses = room.logic:getEventsOfScope(GameEvent.UseCard, 2, function(event)
      return event.data.from == target and event.data.card.trueName == "jink"
    end, Player.HistoryGame)
    lu.assertEquals({ #responses, #uses }, { 1, 1 })
    if diagramSuit then
      lu.assertEquals(#Card:getIdList(uses[1].data.card), 0)
      return
    end
    lu.assertEquals(guohuai:getMark(Dianhou.mark), 0)
    lu.assertEquals(MarkCards.availableMark(room, responses[1].data.card), Dianhou.kind)
    lu.assertEquals(MarkCards.availableMark(room, uses[1].data.card), Dianhou.kind)
  end
end

function Testziqiao_wei032_guohuai:testPingYuAcceptsRedEightDiagramJink()
  checkPingYuAgainstSlash(false, Card.Diamond)
end

function Testziqiao_wei032_guohuai:testPingYuFailedEightDiagramDoesNotSupplyJink()
  checkPingYuAgainstSlash(false, Card.Spade)
end

function Testziqiao_wei032_guohuai:testPingYuRealSlashResponsePlaysGuohuaisJink()
  checkPingYuAgainstSlash(false)
end

function Testziqiao_wei032_guohuai:testPingYuRealSlashResponsePlaysGuohuaisDianhouJink()
  checkPingYuAgainstSlash(true)
end

function Testziqiao_wei032_guohuai:testJingceChecksEveryTurnAndOnlyAsksWhenEligible()
  local room, owner, other = FkTest.room, p(1), p(2)
  inRoom(function()
    room:handleAddLoseSkills(owner, JINGCE, nil, false, true)
    room.logic:trigger(fk.CardResponding, owner, { card = Fk:cloneCard("jink") })
    owner.hp = 2
  end)
  local prompts, hand = {}, owner:getHandcardNum()
  skill_test.withSkillRequests(room, JINGCE, {
    askToSkillInvoke = function(_, _, params)
      table.insert(prompts, params.prompt)
      return true
    end,
  }, function()
    local function finish()
      inRoom(function() room.logic:trigger(fk.TurnEnd, other, TurnData:new(other, "game_rule", {})) end)
    end
    finish()
    lu.assertEquals(prompts, {})
    owner.hp = 1
    finish()
    lu.assertEquals(prompts, { "#ziqiao__skill_wei032_1-invoke:::2" })
    lu.assertEquals(owner:getHandcardNum(), hand + 2)
    inRoom(function() room.logic:trigger(fk.CardResponding, owner, { card = Fk:cloneCard("jink") }) end)
    finish()
    lu.assertEquals(prompts[2], "#ziqiao__skill_wei032_1-invoke:::1")
    lu.assertEquals(owner:getHandcardNum(), hand + 3)
  end)
end

function Testziqiao_wei032_guohuai:testPrelightJingceAtAnotherPlayersTurnEnd()
  local room, owner, other = FkTest.room, p(1), p(2)
  inRoom(function()
    skill_test.installDualGenerals(room, owner, {
      main = "ziqiao_heg__wei032", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    owner:hideGeneral(false)
    owner:prelightSkill(Fk.skills[JINGCE], true)
    owner.hp = 2
    room:setCurrent(other)
    room.logic:trigger(fk.AfterCardUseDeclared, owner, { card = Fk:cloneCard("slash") })
    room.logic:trigger(fk.CardResponding, owner, { card = Fk:cloneCard("jink") })
  end)
  lu.assertEquals(owner.general, "anjiang")
  local asked, hand = 0, owner:getHandcardNum()
  skill_test.withSkillRequests(room, JINGCE, {
    askToSkillInvoke = function(_, _, params)
      if params.prompt == "#ziqiao__skill_wei032_1-invoke:::2" then asked = asked + 1 end
      return true
    end,
  }, function()
    inRoom(function() room.logic:trigger(fk.TurnEnd, other, TurnData:new(other, "game_rule", {})) end)
  end)
  lu.assertEquals(asked, 1)
  lu.assertEquals(owner.general, "ziqiao_heg__wei032")
  lu.assertEquals(owner:getHandcardNum(), hand + 2)
end

function Testziqiao_wei032_guohuai:testPigongRespectsEachViewersHandVisibility()
  local room, guohuai, giver, first, second = FkTest.room, p(1), p(2), p(3), p(4)
  inRoom(function()
    skill_test.installDualGenerals(room, guohuai, {
      main = "ziqiao_heg__wei032", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    for _, ally in ipairs({ giver, first, second }) do
      skill_test.installDualGenerals(room, ally, {
        main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu",
      })
    end
    room:setCurrent(guohuai)
    p(5):addBuddy(first)
    guohuai.hp = guohuai.maxHp - 1
  end)
  local peach = give(guohuai, "ziqiao__peach", Card.Heart, 6)
  local jink = give(giver, "ziqiao__jink", Card.Heart, 2)
  local duel = give(giver, "ziqiao__duel", Card.Spade, 1)
  local replies = { [first.id] = jink, [second.id] = duel }
  skill_test.withSkillRequests(room, PIGONG, {
    askToChoosePlayers = function() return { giver } end,
    askToCards = function(_, who, params)
      lu.assertIs(who, giver)
      lu.assertTrue(params.prompt:startsWith("#ziqiao__skill_wei032_2-give::"),
        "疲攻交牌提示应携带收牌目标")
      local receiver = tonumber(params.prompt:match(":(%-?%d+)$"))
      return { assert(replies[receiver], "疲攻询问了错误的收牌角色") }
    end,
  }, function()
    inRoom(function()
      room:useCard { from = guohuai, tos = { guohuai }, card = Fk:getCardById(peach) }
    end)
  end)
  lu.assertIs(room:getCardOwner(jink), first)
  lu.assertIs(room:getCardOwner(duel), second)
  local assertMoveViews = __dofile("../../../tests/support/move_visibility.lua")
  assertMoveViews(jink, Card.PlayerHand, Card.PlayerHand, { giver, first, p(5) })
  assertMoveViews(duel, Card.PlayerHand, Card.PlayerHand, { giver, second })
end

return { name = "ziqiao_wei032_guohuai" }
