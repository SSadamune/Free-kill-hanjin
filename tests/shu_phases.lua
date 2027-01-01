-- 蜀势力阶段与濒死：观星、空城、涅槃、放权。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")

local GUANXING = "ziqiao__skill_shu004_1"
local KONGCHENG = "ziqiao__skill_shu004_2"
local NIEPAN = "ziqiao__skill_shu010_2"
local FANGQUAN = "ziqiao__skill_shu013_2"
local BIYUE = "ziqiao__skill_qun003_2"
local JINGCE = "ziqiao__skill_wei032_1"
local DEFAULT_KINGDOMS = { "shu", "shu", "shu", "shu", "shu", "shu", "shu", "shu" }

local function room() return FkTest.room end
local function p(n) return room().players[n] end
local function inRoom(fn) local r; FkTest.runInRoom(function() r = fn() end); return r end
local function grant(player, name) inRoom(function() player.room:handleAddLoseSkills(player, name, nil, false, true) end) end
local function revoke(player, name) inRoom(function() player.room:handleAddLoseSkills(player, "-" .. name, nil, false, true) end) end

local function clearCards(player)
  inRoom(function()
    local ids = player:getCardIds("hej")
    if #ids > 0 then room():moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false) end
  end)
end

local function give(player, name, suit, number)
  local id
  inRoom(function()
    local card = room():printCard(name, suit or Card.Spade, number or 7)
    room():obtainCard(player, card, false, fk.ReasonJustMove)
    id = card.id
  end)
  return id
end

local function setPlayPhase(player)
  inRoom(function() room().current = player; player.phase = Player.Play; room():setBanner("RoundCount", 1) end)
end

local function prepare()
  Fk.currentResponsePattern = nil
  local r = support.initZiqiaoRoom()
  inRoom(function() skill_test.installBlankGenerals(r, DEFAULT_KINGDOMS) end)
  return r
end

local function teardown()
  Fk.currentResponsePattern = nil
  support.clearRoom()
end

Testziqiao_shu_phases = { setup = prepare, tearDown = teardown }

function Testziqiao_shu_phases:testGuanxingAllBottomSchedulesFinishAndSurvivesLoss()
  local p1 = p(1)
  grant(p1, GUANXING)
  clearCards(p1)
  local calls = 0
  local cardsAtFinishGuanxing
  local old = room().askToGuanxing
  room().askToGuanxing = function(self, who, params)
    calls = calls + 1
    if calls == 2 then cardsAtFinishGuanxing = who:getHandcardNum() end
    return { {}, params.cards }
  end
  FkTest.setNextReplies(p1, { "1" })
  inRoom(function()
    p1.phase = Player.Start
    room().logic:trigger(fk.EventPhaseStart, p1, PhaseData:new { who = p1, reason = "game_rule", phase = Player.Start })
  end)
  lu.assertEquals(calls, 1)
  lu.assertEquals(p1:getTableMark("ziqiao__skill_shu004_1_finish-turn"), { 0 })
  revoke(p1, GUANXING)
  grant(p1, BIYUE)
  local orderLabels = {}
  skill_test.withSkillRequests(room(), "trigger", {
    askToChoices = function(self, who, params)
      orderLabels = table.map(params.choices, function(choice) return Fk:translate(choice) end)
      return { assert(table.find(params.choices, function(choice) return Fk:translate(choice) == "闭月" end)) }
    end,
  }, function()
    skill_test.withSkillRequests(room(), BIYUE, {
      askToSkillInvoke = Util.TrueFunc,
    }, function()
      inRoom(function()
        p1.phase = Player.Finish
        room().logic:trigger(fk.EventPhaseStart, p1, PhaseData:new { who = p1, reason = "game_rule", phase = Player.Finish })
      end)
    end)
  end)
  room().askToGuanxing = old
  lu.assertItemsEquals(orderLabels, { "闭月", "观星：再次卜算" })
  lu.assertEquals(cardsAtFinishGuanxing, 2, "可以先结算闭月，再按观星的既有记录卜算")
  lu.assertEquals(calls, 2)
  lu.assertEquals(p1:getMark("ziqiao__skill_shu004_1_finish-turn"), 0)
end

function Testziqiao_shu_phases:testKongchengNullifiesSlashUntilDrawNotObtain()
  local p1, p2 = p(1), p(2)
  inRoom(function()
    skill_test.installDualGenerals(room(), p1, { main = "ziqiao_heg__shu004", deputy = "ziqiao_heg__shu002", kingdom = "shu" })
  end)
  clearCards(p1)
  clearCards(p2)
  local junk = give(p1, "ziqiao__jink", Card.Heart, 3)
  setPlayPhase(p1)
  FkTest.setNextReplies(p1, { "1" })
  inRoom(function() room():throwCard({ junk }, "test", p1, p1) end)
  lu.assertEquals(p1:getMark("@@ziqiao__skill_shu004_2_kong"), 1)
  give(p1, "ziqiao__peach", Card.Heart, 4)
  lu.assertEquals(p1:getMark("@@ziqiao__skill_shu004_2_kong"), 1)
  inRoom(function() p1.hp = p1.maxHp end)
  local slash = give(p2, "ziqiao__slash", Card.Spade, 8)
  setPlayPhase(p2)
  inRoom(function()
    room():useCard(UseCardData:new { from = p2, tos = { p1 }, card = Fk:getCardById(slash), extra_data = {} })
  end)
  lu.assertEquals(p1.hp, p1.maxHp)
  inRoom(function() room():drawCards(p1, 1, "test") end)
  lu.assertEquals(p1:getMark("@@ziqiao__skill_shu004_2_kong"), 0)
end

local function checkNiepanWithoutPayment(prohibited)
  local p1 = p(1)
  grant(p1, NIEPAN)
  clearCards(p1)
  local kept = prohibited and give(p1, "ziqiao__jink", Card.Heart, 3)
  local previous = p1.prohibitDiscard
  if prohibited then
    p1.prohibitDiscard = function(self, id) return id == kept or previous(self, id) end
  end
  p1.hp, p1.faceup, p1.chained = 1, false, true
  local asked = 0
  skill_test.withSkillRequests(room(), NIEPAN, {
    askToSkillInvoke = function() asked = asked + 1; return true end,
  }, function()
    inRoom(function() room():loseHp(p1, 1, "test") end)
  end)
  p1.prohibitDiscard = previous
  lu.assertEquals(asked, 1)
  lu.assertEquals(p1:usedSkillTimes(NIEPAN, Player.HistoryGame), 1)
  lu.assertEquals(p1.hp, 3)
  lu.assertTrue(p1.faceup)
  lu.assertFalse(p1.chained)
  lu.assertEquals(p1:getHandcardNum(), prohibited and 4 or 3)
  if prohibited then lu.assertTrue(table.contains(p1:getCardIds("h"), kept)) end
end

function Testziqiao_shu_phases:testNiepanWithEmptyAreas()
  checkNiepanWithoutPayment(false)
end

function Testziqiao_shu_phases:testNiepanWithOnlyProhibitedCards()
  checkNiepanWithoutPayment(true)
end

function Testziqiao_shu_phases:testNiepanResetsDrawsAndRecovers()
  local p1 = p(1)
  grant(p1, NIEPAN)
  clearCards(p1)
  local discard = give(p1, "ziqiao__jink", Card.Heart, 3)
  local protected = give(p1, "ziqiao__jink", Card.Diamond, 4)
  local prohibitDiscard = __dofile("../../../tests/support/prohibit_discard.lua")
  prohibitDiscard(room(), p1, protected)
  local stored = give(p1, "ziqiao__slash", Card.Club, 7)
  local judge = give(p1, "ziqiao__indulgence", Card.Heart, 6)
  inRoom(function()
    p1:addToPile("niepan_test", { stored }, false, "test")
    room():moveCardTo(judge, Card.PlayerJudge, p1, fk.ReasonJustMove, "test")
    p1.hp = 1
    p1.faceup = false
    p1.chained = true
    local equip = room():printCard("ziqiao__eight_diagram", Card.Spade, 2)
    room():moveCardIntoEquip(p1, equip.id, "test", true, p1)
  end)
  -- 触发排序请求先要技能 ID，随后才是技能 invoke 的 "1"。
  FkTest.setNextReplies(p1, { NIEPAN, "1" })
  inRoom(function() room():loseHp(p1, 1, "test") end)
  lu.assertEquals(p1:getPile("niepan_test"), { stored })
  lu.assertTrue(table.contains(p1:getCardIds("h"), protected))
  lu.assertEquals(room():getCardArea(discard), Card.DiscardPile)
  lu.assertEquals(room():getCardArea(judge), Card.DiscardPile)
  lu.assertEquals(p1.hp, 3)
  lu.assertTrue(p1.faceup)
  lu.assertFalse(p1.chained)
  lu.assertEquals(#p1:getCardIds("h"), 4)
  lu.assertEquals(#p1:getCardIds("e"), 0)
end

function Testziqiao_shu_phases:testNiepanNotOfferedWhenEarlierResponderSavesPangtong()
  local saver, dying = p(1), p(2)
  grant(dying, NIEPAN)
  clearCards(dying)
  local peach = give(saver, "ziqiao__peach", Card.Heart, 3)
  setPlayPhase(saver)
  local offered = false
  skill_test.withSkillRequests(room(), NIEPAN, {
    askToSkillInvoke = function() offered = true; return false end,
  }, function()
    skill_test.withSkillRequests(room(), "peach", {
      askToUseCard = function(self, player, params, original)
        if player == saver then
          return UseCardData:new { from = saver, card = Fk:getCardById(peach), tos = { dying } }
        end
        return original(self, player, params)
      end,
    }, function()
      inRoom(function()
        dying.hp = 1
        room():loseHp(dying, 1, "test")
      end)
    end)
  end)
  lu.assertEquals(dying.hp, 1)
  lu.assertEquals(room():getCardArea(peach), Card.DiscardPile)
  lu.assertFalse(offered)
end

-- 跳过出牌阶段后，失去技能也保留回合末授予额外回合的机会。
function Testziqiao_shu_phases:testFangquanSkipsPlayAndPaysForExtraTurn()
  local p1, p2 = p(1), p(2)
  grant(p1, FANGQUAN)
  clearCards(p1)
  local hand = give(p1, "ziqiao__jink", Card.Heart, 3)
  inRoom(function() room().current = p1; p1.phase = Player.Play end)
  local data = PhaseData:new { who = p1, reason = "game_rule", phase = Player.Play }
  skill_test.withSkillRequests(room(), FANGQUAN, {
    askToSkillInvoke = function() return true end,
  }, function()
    inRoom(function() room().logic:trigger(fk.EventPhaseChanging, p1, data) end)
  end)
  lu.assertTrue(data.skipped)
  lu.assertEquals(p1:getMark("ziqiao__skill_shu013_2_turn-turn"), 1)
  revoke(p1, FANGQUAN)
  grant(p1, JINGCE)
  inRoom(function()
    p1.hp = 1
    room().logic:trigger(fk.AfterCardUseDeclared, p1, { card = Fk:cloneCard("ziqiao__slash") })
  end)
  local orderLabels, handsAtJingce = {}, nil
  skill_test.withSkillRequests(room(), "ex__choose_skill", {
    askToUseActiveSkill = function(self, who, params, original)
      lu.assertEquals(params.extra_data.skillName, FANGQUAN)
      local reply = client_room.confirmSelection(self, who, params, { hand }, { p2 }, function(handler)
        lu.assertEquals(handler.pendings, { hand })
        lu.assertEquals(handler.selected_targets, {})
        lu.assertFalse(handler:feasible())
      end)
      FkTest.setNextReplies(who, { reply })
      return original(self, who, params)
    end,
  }, function()
    skill_test.withSkillRequests(room(), "trigger", {
      askToChoices = function(self, who, params)
        orderLabels = table.map(params.choices, function(choice) return Fk:translate(choice) end)
        return { assert(table.find(params.choices,
          function(choice) return Fk:translate(choice) == "放权：授予额外回合" end)) }
      end,
    }, function()
      skill_test.withSkillRequests(room(), JINGCE, {
        askToSkillInvoke = function()
          handsAtJingce = p1:getHandcardNum()
          return true
        end,
      }, function()
        inRoom(function() room().logic:trigger(fk.TurnEnd, p1, TurnData:new(p1, "game_rule", {Player.Start})) end)
      end)
    end)
  end)
  lu.assertItemsEquals(orderLabels, { "精策", "放权：授予额外回合" })
  lu.assertEquals(handsAtJingce, 0, "可以先支付放权，再询问精策")
  lu.assertEquals(#p1:getCardIds("h"), 2)
  lu.assertEquals(#room().extra_turn_list, 1)
  lu.assertIs(room().extra_turn_list[1].who, p2)
  room().extra_turn_list = {} -- 清理已验收的待执行回合，避免夹具结束时启动正常回合。
end

function Testziqiao_shu_phases:testFangquanCancelsWithoutPaying()
  local p1 = p(1)
  clearCards(p1)
  local hand = give(p1, "ziqiao__jink", Card.Heart, 3)
  inRoom(function()
    room():setPlayerMark(p1, "ziqiao__skill_shu013_2_turn-turn", 1)
    FkTest.setNextReplies(p1, { "__cancel" })
    room().logic:trigger(fk.TurnEnd, p1, TurnData:new(p1, "game_rule", { Player.Start }))
  end)
  lu.assertEquals(p1:getCardIds("h"), { hand })
  lu.assertEquals(#room().extra_turn_list, 0)
  lu.assertEquals(p1:getMark("ziqiao__skill_shu013_2_turn-turn"), 0)
end

return { name = "ziqiao_shu_phases" }
