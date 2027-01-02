local support = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Array = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.array_summon"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local H = require "packages.hegemony.util"

-- 固定开局可用势力，避免随机禁选令后置的君主或效忠候选消失。
local function setup()
  return support.initBlankZiqiaoRoom({"wei", "shu", "qun", "wu", "jin", "han", "qun", "shu"})
end
Testziqiao_robot_early_reveal = { setup = setup, tearDown = support.clearRoom }
local suite = Testziqiao_robot_early_reveal
local prefix = "ziqiao_heg__"

local function hide(room, p, main, deputy, kingdom)
  fixture.installDualGenerals(room, p, {main = prefix .. main, deputy = prefix .. deputy, kingdom = kingdom})
  p:hideGeneral(true)
  p:hideGeneral(false)
  room:setPlayerProperty(p, "kingdom", "unknown")
  for _, name in ipairs({"HalfMaxHpLeft", "CompanionEffect", "__heg_wild"}) do room:setPlayerMark(p, name, 0) end
  p.serverplayer:setState(fk.Player_Robot)
end

local function scenario(kingdom, main, deputy, fn)
  local ok, err
  FkTest.runInRoom(function()
    ok, err = xpcall(function()
      local room = FkTest.room
      fixture.installBlankGenerals(room, {kingdom, kingdom, "shu", "qun", "jin", "han", "shu", "qun"})
      local p = room.players[1]
      for _, q in ipairs(room.players) do
        q.ai.personalityAxes = nil
        q:throwAllCards("hej")
      end
      room.current = p
      room:setPlayerProperty(p, "phase", Player.Play)
      hide(room, p, main, deputy, kingdom)
      room:setTag("TheFirstToShowRewarded", room.players[3].id)
      C.reset(room)
      fn(room, p, room.players[2])
    end, debug.traceback)
  end)
  assert(ok, err or "Early reveal scenario did not finish")
end

function suite:testEmptyZhuzhiEnablesAlliedWeaponAndKeepsLiuliHidden()
  scenario("wu", "wu037", "wu006", function(room, p, ally)
    room:setPlayerMark(p, "HalfMaxHpLeft", 1)
    room:moveCardIntoEquip(ally, room:printCard("ziqiao__kylin_bow", Card.Spade, 5).id, "test", true)
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertEquals(p.general, prefix .. "wu037")
    lu.assertEquals(p.deputyGeneral, "anjiang")
    lu.assertEquals(p.kingdom, "wu")
    local _, slash = SP.anguoEffectsFor(room, ally, false)
    lu.assertEquals(slash, 1)
  end)
end

function suite:testZhuzhiAnnouncesBeforeFirstAlliedEquipment()
  scenario("wu", "wu006", "wu037", function(room, p, ally)
    lu.assertEquals(Ascension.on_turn_start(room, p), "d")
    room:moveCardIntoEquip(ally, room:printCard("ziqiao__eight_diagram", Card.Spade, 2).id, "test", true)
    local _, _, limit = SP.anguoEffectsFor(room, ally, false)
    lu.assertEquals(limit, 2)
    lu.assertEquals(p.general, "anjiang")
  end)
end

function suite:testZhuzhiCanLeadAnUnrevealedTable()
  scenario("wu", "wu037", "wu006", function(room, p)
    for i = 2, #room.players do
      local other = room.players[i]
      other:hideGeneral(true)
      other:hideGeneral(false)
      room:setPlayerProperty(other, "kingdom", "unknown")
    end
    room:setTag("TheFirstToShowRewarded", nil)
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertEquals(room:getTag("TheFirstToShowRewarded"), p.id)
    lu.assertEquals(p.deputyGeneral, "anjiang")
  end)
end

function suite:testZhuzhiWaitsWhenAloneAndUnequipped()
  scenario("wu", "wu037", "wu006", function(room, p, ally)
    room:setPlayerProperty(ally, "kingdom", "wei")
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    lu.assertEquals(p.general, "anjiang")
  end)
end

function suite:testPingyuRequiresDeputyAndJink()
  scenario("wei", "wei003", "wei032", function(room, p)
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    room:obtainCard(p, room:printCard("ziqiao__jink", Card.Heart, 2), true)
    lu.assertEquals(Ascension.on_turn_start(room, p), "d")
    lu.assertTrue(p:hasShownSkill("ziqiao__skill_wei032_3"))
  end)
end

function suite:testMainGuohuaiDoesNotOfferPingyu()
  scenario("wei", "wei032", "wei003", function(room, p)
    room:obtainCard(p, room:printCard("ziqiao__jink", Card.Heart, 2), true)
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
  end)
end

function suite:testBothSupportSlotsUseTheSecondNativeQuestion()
  scenario("wu", "wu037", "wu022", function(room, p)
    lu.assertEquals(Ascension.on_turn_start(room, p), "md")
    lu.assertTrue(p:hasShownSkill("ziqiao__skill_wu037_1"))
    lu.assertTrue(p:hasShownSkill("ziqiao__skill_wu022_1"))
  end)
end

function suite:testPlayCardRevealsTheRightCompulsorySlot()
  scenario("wu", "wu006", "wu037", function(room, p)
    p:revealGeneral(false)
    room:setPlayerMark(p, MarkEnum.RevealProhibited, {"d"})
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    room:setPlayerMark(p, MarkEnum.RevealProhibited, 0)
    room:obtainCard(p, room:printCard("ziqiao__eight_diagram", Card.Spade, 2), true)
    local reply = Request:new(p, "PlayCard"):getResult(p)
    lu.assertEquals(reply.card.skill, "reveal_skill&")
    lu.assertEquals(reply.interaction_data, "revealDeputy:::" .. prefix .. "wu037")
    room:handleUseCardReply(p, reply)
    lu.assertEquals(p.deputyGeneral, prefix .. "wu037")
    lu.assertTrue(p:hasShownSkill("ziqiao__skill_wu037_1"))
  end)
end

function suite:testNoTeamBonusForOverflow()
  scenario("wu", "wu037", "wu006", function(room, p)
    for i = 3, 5 do room:setPlayerProperty(room.players[i], "kingdom", "wu") end
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    lu.assertEquals(p.kingdom, "unknown")
  end)
end

function suite:testCommanderConvertsAnExistingBlankButDoesNotRevalueItsUnit()
  scenario("wei", "wei004", "wei003", function(room, p, ally)
    room:setDeputyGeneral(ally, "blank_shibing")
    room:setPlayerMark(ally, "__heg_deputy", "blank_shibing")
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertEquals(ally.deputyGeneral, prefix .. "retinue_bingzhou_langqi")
    p:hideGeneral(false)
    lu.assertEquals(C.availableRetinues(room, "wei"), {ally.deputyGeneral})
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
  end)
end

function suite:testLimitedAbilitySurvivesTakenUnit()
  scenario("wei", "wei011", "wei003", function(room, p, ally)
    local name = prefix .. "wei011"
    room:setTag(C.USED_RETINUE_TAG, { [prefix .. "retinue_niujin"] = ally.id })
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertEquals(C.availableRetinues(room, "wei"), {})
    lu.assertTrue(C.sourceAuthorizedFor(room, C.source(room, name), ally))
    p:hideGeneral(false)
    room:setTag(C.USED_ABILITY_TAG, { [name] = p.id })
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
  end)
end

function suite:testSpentAbilityStillOffersTheUntakenUnit()
  scenario("wei", "wei011", "wei003", function(room, p, ally)
    room:setTag(C.USED_ABILITY_TAG, { [prefix .. "wei011"] = p.id })
    room:setDeputyGeneral(ally, "blank_shibing")
    room:setPlayerMark(ally, "__heg_deputy", "blank_shibing")
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertEquals(ally.deputyGeneral, prefix .. "retinue_niujin")
    lu.assertFalse(C.sourceAuthorizedFor(room, C.source(room, prefix .. "wei011"), p))
  end)
end

function suite:testDisabledUnitCannotMotivateReveal()
  support.clearRoom()
  support.createRoom {mode = "ziqiao_heg_mode", realSelection = true,
    settings = {disabledGenerals = {prefix .. "retinue_niujin"}}}
  scenario("wei", "wei011", "wei003", function(room, p)
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
  end)
end

function suite:testSiegeRequiresAllyOnFarSideOfEnemy()
  scenario("wu", "wu017", "wu006", function(room, p, ally)
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    room:setPlayerProperty(room.players[7], "kingdom", "wu")
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertTrue(H.inSiegeRelation(p, room.players[7], room.players[8]))
  end)
end

function suite:testRevealRecruitAndSelectSupportInsteadOfOrdinaryDeputy()
  scenario("wei", "wei018", "wei003", function(room, p, ally)
    hide(room, ally, "wei059", "wei003", "wei")
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertEquals(Array.choices(room, p), {"formation"})
    -- 召唤期间的 GeneralRevealed 在所属出牌阶段内的用牌事件退出时结算。
    local phase = GameEvent.Phase:create(PhaseData:new {who = p, phase = Player.Play, reason = "game_rule"})
    local used
    function phase:main()
      local reply = Request:new(p, "PlayCard"):getResult(p)
      used = reply.card.skill
      room:handleUseCardReply(p, reply)
    end
    phase:exec()
    lu.assertEquals(used, Array.skill)
    lu.assertEquals(ally.general, prefix .. "wei059")
    lu.assertEquals(ally.deputyGeneral, "anjiang")
    lu.assertTrue(H.inFormationRelation(p, ally))
    lu.assertTrue(p:hasShownSkill("ziqiao__skill_wei018_2"))
    lu.assertTrue(table.contains(H.getFormationRelation(p), ally))
    lu.assertTrue(ally:hasSkill("ziqiao__feiying"), "队友明置后应立即获得飞影")
    lu.assertEquals(room.players[3]:distanceTo(ally), 2)
  end)
end

function suite:testHuoshuiWeighsBothSidesBeforeBlocking()
  scenario("qun", "qun018", "qun012", function(room, p, ally)
    ally:hideGeneral(true)
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    room.players[3]:hideGeneral(true)
    room.players[5]:hideGeneral(true)
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertTrue(room.players[3]:prohibitReveal(true))
    lu.assertTrue(ally:prohibitReveal(true))
    lu.assertFalse(p:prohibitReveal(true))
  end)
end

function suite:testHongxunEnablesReplenishmentAndUnchainsPartner()
  scenario("jin", "jin012", "jin010", function(room, p, ally)
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    room:setPlayerProperty(ally, "hp", ally.maxHp - 1)
    ally:setChainState(true)
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    room.logic:trigger(fk.EventPhaseStart, ally, {who = ally, phase = Player.Finish})
    lu.assertFalse(ally.chained)
    lu.assertEquals(ally:getHandcardNum(), 2)
  end)
end

function suite:testGongfenNeedsStrictlyMoreLostHpThanMembers()
  scenario("shu", "shu039", "shu003", function(room, p, ally)
    room:setPlayerProperty(room.players[3], "kingdom", "wei")
    room:setPlayerProperty(room.players[7], "kingdom", "wei")
    room:setPlayerProperty(ally, "hp", ally.maxHp - 2)
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    room:setPlayerProperty(p, "hp", p.maxHp - 1)
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertTrue(p:hasShownSkill("ziqiao__skill_shu039_2"))
  end)
end

function suite:testXibieSignalsOnlyForAnEndangeredPartner()
  scenario("shu", "shu003", "shu017", function(room, p, ally)
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    room:setPlayerProperty(ally, "hp", 1)
    lu.assertEquals(Ascension.on_turn_start(room, p), "d")
    lu.assertTrue(p:hasShownSkill("ziqiao__skill_shu017_2"))
  end)
end

function suite:testWeidiDoesNotCountAnExistingJadeSeal()
  scenario("qun", "qun021", "qun012", function(room, p)
    local id = room:printCard("ziqiao__jade_seal", Card.Club, 1).id
    room:moveCardIntoEquip(room.players[3], id, "test", true)
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    room:throwCard(id, "test", room.players[3])
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
  end)
end

function suite:testChongxuDoesNotCountTheSameFourDrawsTwice()
  scenario("wu", "wu081", "wu006", function(room, p, ally)
    room:setPlayerProperty(p, "hp", 2)
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertEquals(p:getHandcardNum() + ally:getHandcardNum(), 4)
    p:hideGeneral(false)
    p:throwAllCards("h")
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
  end)
end

function suite:testLordAscendsWithUsefulDeputy()
  scenario("wu", "wu001", "wu037", function(room, p, ally)
    room:setPlayerMark(p, Ascension.TURNS_MARK, 0)
    lu.assertEquals(Ascension.turnAscensionCandidates(room, p), prefix .. "em_wu001")
    lu.assertEquals(Ascension.on_turn_start(room, p), "md")
    lu.assertEquals(p.general, prefix .. "em_wu001")
    lu.assertEquals(p.deputyGeneral, prefix .. "wu037")
    lu.assertTrue(p:hasShownSkill("ziqiao__skill_em_wu001_1"))
    room:moveCardIntoEquip(ally, room:printCard("ziqiao__kylin_bow", Card.Spade, 5).id, "test", true)
    local _, bonus = SP.anguoEffectsFor(room, ally, false)
    lu.assertEquals(bonus, 1)
  end)
end

function suite:testLordDoesNotExposeUnrelatedDeputy()
  scenario("wu", "wu001", "wu006", function(room, p)
    room:setPlayerMark(p, Ascension.TURNS_MARK, 0)
    local replies, original = {}, p.ai.handleAskForOptions
    function p.ai:handleAskForOptions(data)
      local reply = original(self, data)
      if data[5] == "heg_rule" then table.insert(replies, reply and reply[1] or "unhandled") end
      return reply
    end
    local result = Ascension.on_turn_start(room, p)
    p.ai.handleAskForOptions = original
    lu.assertEquals(replies, {Ascension.ASCEND_ACCEPT, "Cancel"})
    lu.assertEquals(result, "m")
    lu.assertEquals(p.general, prefix .. "em_wu001")
    lu.assertEquals(p.deputyGeneral, "anjiang")
  end)
end

function suite:testLordSuccessorAcceptsForRemainingTeam()
  scenario("wu", "wu001", "wu006", function(room, p, ally)
    local victim = room.players[3]
    fixture.installDualGenerals(room, victim, {main = prefix .. "em_wu010", deputy = prefix .. "wu003", kingdom = "wu"})
    room:killPlayer {who = victim}
    lu.assertEquals(p.general, prefix .. "em_wu001")
    lu.assertTrue(H.compareKingdomWith(p, ally))
  end)
end

function suite:testNoAscensionAfterFirstTurn()
  scenario("wu", "wu001", "wu037", function(room, p)
    room:setPlayerMark(p, Ascension.TURNS_MARK, 1)
    lu.assertEquals(Ascension.on_turn_start(room, p), "d")
    lu.assertEquals(p.general, "anjiang")
    lu.assertEquals(p.deputyGeneral, prefix .. "wu037")
  end)
end

function suite:testLoyaltyAndSupportShareNativeQuestions()
  scenario("wu", "am_wu122", "wu037", function(room, p)
    room:setPlayerMark(p, "__heg_wild", 1)
    room:setPlayerMark(p, Ascension.TURNS_MARK, 0)
    lu.assertEquals(Ascension.on_turn_start(room, p), "md")
    lu.assertEquals(p.general, prefix .. "wu122")
    lu.assertEquals(p.deputyGeneral, prefix .. "wu037")
    lu.assertEquals(p.kingdom, "wu")
    lu.assertEquals(p:getMark("__heg_wild"), 0)
  end)
end

function suite:testWildLordKeepsAlliesUnlessIsolated()
  scenario("wei", "wei002", "wei003", function(room, p)
    room:setPlayerMark(p, Ascension.TURNS_MARK, 0)
    room:setPlayerProperty(room.players[3], "kingdom", "wei")
    room:setPlayerProperty(room.players[4], "kingdom", "wei")
    lu.assertEquals(Ascension.turnAscensionCandidates(room, p), prefix .. "em_am_wei002_jin009")
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    for i = 2, 4 do room:setPlayerProperty(room.players[i], "kingdom", "shu") end
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
    lu.assertEquals(p.general, prefix .. "em_am_wei002_jin009")
    lu.assertEquals(p.kingdom, "wild")
    lu.assertEquals(p.deputyGeneral, "anjiang")
  end)
end

function suite:testCooperationOnlyChangesMarginalReveal()
  scenario("jin", "jin019", "jin010", function(room, p, ally)
    room:setPlayerProperty(room.players[5], "kingdom", "wei")
    room:setPlayerProperty(p, "hp", p.maxHp - 1)
    room:setPlayerProperty(ally, "hp", 2)
    p.ai.personalityAxes = { cooperation = -1, risk = -1 }
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    p.ai.personalityAxes = { cooperation = 1, risk = 1 }
    room:setPlayerMark(p, MarkEnum.RevealProhibited, {"m", "d"})
    lu.assertEquals(Ascension.on_turn_start(room, p), "Cancel")
    room:setPlayerMark(p, MarkEnum.RevealProhibited, 0)
    lu.assertEquals(Ascension.on_turn_start(room, p), "m")
  end)
end

return { name = "ziqiao_robot_early_reveal" }
