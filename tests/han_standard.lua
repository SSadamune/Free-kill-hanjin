-- HAN002 刘辩（诗怨、毒逝）与 HAN018 蹇硕（集兵）核心行为。
-- 默认国战套件用例；复用真实汉晋测试房间、真实目标/伤害/回合事件。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")

local SY = "ziqiao__skill_han002_1"
local DS = "ziqiao__skill_han002_2"
local JB = "ziqiao__skill_han018_1"
local JB_END = JB .. "_turnend"

Testziqiao_han_standard = {}

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function p1() return FkTest.room.players[1] end
local function p2() return FkTest.room.players[2] end
local function p3() return FkTest.room.players[3] end
local function p4() return FkTest.room.players[4] end

local function setKingdom(room, player, kingdom)
  inRoom(function()
    player.kingdom = kingdom
    room:setPlayerProperty(player, "kingdom", kingdom)
    room:setPlayerMark(player, "__heg_kingdom", kingdom)
    room:setPlayerMark(player, "__heg_wild", 0)
  end)
end

local function clearCards(room, player, area)
  local ids = player:getCardIds(area or "he")
  if #ids > 0 then
    inRoom(function()
      room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
    end)
  end
end

local function setHand(room, player, specs)
  clearCards(room, player, "he")
  local ids = {}
  inRoom(function()
    for _, spec in ipairs(specs or {}) do
      local card = room:printCard(spec[1], spec[2] or Card.Spade, spec[3] or 1)
      room:obtainCard(player, card, false, fk.ReasonJustMove)
      table.insert(ids, card.id)
    end
  end)
  return ids
end

local function prepare()
  local room = support.createRoom { mode = "ziqiao_heg_mode" }
  inRoom(function()
    for i, player in ipairs(room.players) do
      local kingdom = i <= 3 and "han" or "wei"
      player:revealGeneral(false, true)
      player:revealGeneral(true, true)
      room:changeHero(player, "ziqiao_test__han_1", true, false, false, false, false)
      room:changeHero(player, "ziqiao_test__han_2", true, true, false, false, false)
      player.kingdom = kingdom
      room:setPlayerProperty(player, "kingdom", kingdom)
      room:setPlayerMark(player, "__heg_general", player.general)
      room:setPlayerMark(player, "__heg_deputy", player.deputyGeneral)
      room:setPlayerMark(player, "__heg_kingdom", kingdom)
      room:setPlayerMark(player, "__heg_init_kingdom", kingdom)
      room:setPlayerMark(player, "__heg_wild", 0)
    end
    room:changeHero(p1(), "ziqiao_heg__han002", true, false, false, false, false)
    room:setPlayerMark(p1(), "__heg_general", "ziqiao_heg__han002")
    room:changeHero(p2(), "ziqiao_heg__han018", true, false, false, false, false)
    room:setPlayerMark(p2(), "__heg_general", "ziqiao_heg__han018")
    for _, player in ipairs(room.players) do player.hp = player.maxHp end
    p1().hp = 3
    p2().hp = 4
  end)
  return room
end

Testziqiao_han_standard.setup = function()
  prepare()
end
Testziqiao_han_standard.tearDown = support.clearRoom

local function useSlash(room, from, to)
  inRoom(function()
    room:useCard {
      from = from,
      tos = { to },
      card = Fk:cloneCard("slash"),
    }
  end)
end

function Testziqiao_han_standard:testFixtureHasFormalSkills()
  lu.assertTrue(p1():hasSkill(SY))
  lu.assertTrue(p1():hasSkill(DS))
  lu.assertTrue(p2():hasSkill(JB))
end

local function trackShiyuanPrompts(owner)
  local prompts = {}
  FkTest.setRoomBreakpoint(owner, "AskForSkillInvoke", function(data)
    if data[1] == SY then table.insert(prompts, data[2]) end
    return false
  end)
  return prompts
end

local function checkShiyuanOnce(sourceHp, expectedDraw)
  local room, owner, source = FkTest.room, p1(), p2()
  setHand(room, owner, {})
  setHand(room, source, {})
  owner.hp, source.hp = 3, sourceHp
  local prompts = trackShiyuanPrompts(owner)
  FkTest.setNextReplies(owner, { "1", "" })
  useSlash(room, source, owner)
  lu.assertEquals(prompts, { "#ziqiao__skill_han002_1-invoke:::" .. expectedDraw })
  lu.assertNotNil(Fk:translate("#ziqiao__skill_han002_1-invoke"):find("%arg", 1, true))
  lu.assertEquals(owner:getHandcardNum(), expectedDraw)
  lu.assertEquals(owner:usedSkillTimes(SY, Player.HistoryTurn), 1)

  FkTest.setNextReplies(owner, { "" })
  useSlash(room, source, owner)
  lu.assertEquals(#prompts, 1)
  lu.assertEquals(owner:getHandcardNum(), expectedDraw)
  lu.assertEquals(owner:usedSkillTimes(SY, Player.HistoryTurn), 1)
end

function Testziqiao_han_standard:testShiyuanGreaterBranchOncePerTurn()
  checkShiyuanOnce(4, 2)
end

function Testziqiao_han_standard:testShiyuanNotGreaterBranchOncePerTurn()
  checkShiyuanOnce(2, 1)
end

function Testziqiao_han_standard:testShiyuanDeclineAtEqualHpPreservesEachBranch()
  local room, owner, source = FkTest.room, p1(), p2()
  setHand(room, owner, {})
  setHand(room, source, {})
  owner.hp, source.hp = 3, 3
  local prompts = trackShiyuanPrompts(owner)
  FkTest.setNextReplies(owner, { "", "" })
  useSlash(room, source, owner)
  lu.assertEquals(owner:getHandcardNum(), 0)
  lu.assertEquals(owner:usedSkillTimes(SY, Player.HistoryTurn), 0)

  -- 同一回合再次平血时可以接受，下一张杀则因体力差落入另一档。
  owner.hp = 3
  FkTest.setNextReplies(owner, { "1", "" })
  useSlash(room, source, owner)
  lu.assertEquals(owner:getHandcardNum(), 1)
  FkTest.setNextReplies(owner, { "1", "" })
  useSlash(room, source, owner)
  lu.assertEquals(owner:getHandcardNum(), 3)
  lu.assertEquals(prompts, { "#ziqiao__skill_han002_1-invoke:::1", "#ziqiao__skill_han002_1-invoke:::1",
    "#ziqiao__skill_han002_1-invoke:::2" })
end

function Testziqiao_han_standard:testShiyuanOnlyClearsUsedMarksAtTurnBoundaries()
  local room, owner, source = FkTest.room, p1(), p2()
  local greater = SY .. "-greater-turn"
  local notGreater = SY .. "-not-greater-turn"
  local cleared = {}
  local broadcast = room.doBroadcastNotify
  function room:doBroadcastNotify(command, data, players)
    if command == "SetPlayerMark" and data[3] == 0 and (data[2] == greater or data[2] == notGreater) then
      table.insert(cleared, { data[1], data[2] })
    end
    return broadcast(self, command, data, players)
  end

  inRoom(function() GameEvent.Turn:create(TurnData:new(source, "game_rule", {})):exec() end)
  lu.assertEquals(cleared, {})

  setHand(room, owner, {})
  setHand(room, source, {})
  owner.hp, source.hp = 3, 4
  FkTest.setNextReplies(owner, { "1", "" })
  useSlash(room, source, owner)
  owner.hp, source.hp = 3, 3
  FkTest.setNextReplies(owner, { "1", "" })
  useSlash(room, source, owner)
  lu.assertEquals(owner:getMark(greater), 1)
  lu.assertEquals(owner:getMark(notGreater), 1)

  inRoom(function() GameEvent.Turn:create(TurnData:new(source, "game_rule", {})):exec() end)
  lu.assertItemsEquals(cleared, { { owner.id, greater }, { owner.id, notGreater } })
  lu.assertEquals(owner:getMark(greater), 0)
  lu.assertEquals(owner:getMark(notGreater), 0)
end

function Testziqiao_han_standard:testDushiOnlyProhibitsOthersPeach()
  local room = FkTest.room
  p1().hp = p1().maxHp - 2
  p2().hp = p2().maxHp - 2
  local peach = room:printCard("peach")

  lu.assertFalse(p2():canUseTo(peach, p1()))

  -- 刘辩自己和其他角色对自己使用【桃】仍允许。
  local before = p1().hp
  local selfPeach = room:printCard("peach")
  inRoom(function()
    room:obtainCard(p1(), selfPeach, false, fk.ReasonJustMove)
    room:useCard { from = p1(), tos = { p1() }, card = selfPeach }
  end)
  lu.assertEquals(p1().hp, before + 1)

  p2().hp = p2().maxHp - 2
  local otherPeach = room:printCard("peach")
  before = p2().hp
  inRoom(function()
    room:obtainCard(p2(), otherPeach, false, fk.ReasonJustMove)
    room:useCard { from = p2(), tos = { p2() }, card = otherPeach }
  end)
  lu.assertEquals(p2().hp, before + 1)
end

function Testziqiao_han_standard:testDushiHiddenKillerGetsSkill()
  local room = FkTest.room
  p1().hp = 1
  inRoom(function()
    p2():hideGeneral(false)
    room:killPlayer { who = p1(), killer = p2() }
  end)
  lu.assertTrue(p2():hasSkill(DS, false, true))
  lu.assertNotNil(table.find(p2():getTableMark("ziqiao_derived_skills"), function(g)
    return g.skill == DS and g.via == DS and g.from == p1().id
  end))
end

function Testziqiao_han_standard:testJibingCountsSameKingdomIncludingSelfAndPenalizes()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p2(), "han")
  setKingdom(room, p3(), "han")
  setKingdom(room, p4(), "wei")
  setHand(room, p2(), {})
  p2().hp = 4

  FkTest.setNextReplies(p2(), { "1" })
  inRoom(function()
    GameEvent.Turn:create(TurnData:new(p2(), "game_rule", { Player.Draw })):exec()
  end)
  -- 同势力为 p1、p2、p3 共 3 人：摸牌阶段 2+3=5；本回合伤害 0<3，失去 1 点体力。
  lu.assertEquals(#p2():getCardIds("h"), 5)
  lu.assertEquals(p2().hp, 3)
  lu.assertEquals(p2():usedSkillTimes(JB_END, Player.HistoryGame), 1)
  lu.assertEquals(Fk:translate(JB_END), Fk:translate(JB))
end

function Testziqiao_han_standard:testJibingDeclineDoesNotDrawExtraOrLoseHp()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p2(), "han")
  setKingdom(room, p3(), "han")
  setKingdom(room, p4(), "wei")
  setHand(room, p2(), {})
  p2().hp = 4

  FkTest.setNextReplies(p2(), { "" })
  inRoom(function()
    GameEvent.Turn:create(TurnData:new(p2(), "game_rule", { Player.Draw })):exec()
  end)
  lu.assertEquals(#p2():getCardIds("h"), 2)
  lu.assertEquals(p2().hp, 4)
end

function Testziqiao_han_standard:testJibingCanSettleBeforeJingce()
  local room, owner = FkTest.room, p2()
  local jingce = "ziqiao__skill_wei032_1"
  local orderLabels, hpAtJingce
  setHand(room, owner, {})
  inRoom(function()
    room.current = owner
    owner.hp = 2
    room:handleAddLoseSkills(owner, jingce, nil, false, true)
    FkTest.setNextReplies(owner, { "1" })
    room.logic:trigger(fk.DrawNCards, owner, { n = 2 })
    for _ = 1, 2 do
      room.logic:trigger(fk.AfterCardUseDeclared, owner, { card = Fk:cloneCard("ziqiao__slash") })
    end
    skill_test.withSkillRequests(room, "trigger", {
      askToChoices = function(self, who, params)
        orderLabels = table.map(params.choices, function(choice) return Fk:translate(choice) end)
        return { assert(table.find(params.choices,
          function(choice) return Fk:translate(choice) == "集兵" end)) }
      end,
    }, function()
      skill_test.withSkillRequests(room, jingce, {
        askToSkillInvoke = function()
          hpAtJingce = owner.hp
          return true
        end,
      }, function()
        room.logic:trigger(fk.TurnEnd, owner, TurnData:new(owner, "game_rule"))
      end)
    end)
  end)
  lu.assertItemsEquals(orderLabels, { "集兵", "精策" })
  lu.assertEquals(hpAtJingce, 1)
  lu.assertEquals(owner:getHandcardNum(), 1, "先执行集兵失去体力后，精策按新体力摸一张")
end

function Testziqiao_han_standard:testJibingDamageAtLeastXNoHpLoss()
  local room = FkTest.room
  setKingdom(room, p1(), "han")
  setKingdom(room, p2(), "han")
  setKingdom(room, p3(), "wei")
  setKingdom(room, p4(), "wei")
  setHand(room, p2(), {})
  p3().hp = 4
  p2().hp = 4

  -- 真实伤害事件，发生在摸牌阶段结束、回合结束之前。
  local name = "#ziqiao_han_standard_draw_damage_probe"
  local skel = fk.CreateSkill { name = name }
  skel:addEffect(fk.EventPhaseEnd, {
    global = true,
    can_trigger = function(self, event, target, owner, data)
      return target == p2() and owner == p2() and data.phase == Player.Draw
    end,
    on_cost = Util.TrueFunc,
    on_use = function()
      room:damage { from = p2(), to = p3(), damage = 2 }
    end,
  })
  local probe = skel:createSkill()
  Fk.skills[name] = probe
  inRoom(function() room:addSkill(probe) end)

  FkTest.setNextReplies(p2(), { "1" })
  inRoom(function()
    GameEvent.Turn:create(TurnData:new(p2(), "game_rule", { Player.Draw })):exec()
  end)
  -- X=2（p1、p2），造成 2 点伤害，未低于 X，不失去体力。
  lu.assertEquals(#p2():getCardIds("h"), 4)
  lu.assertEquals(p2().hp, 4)
  lu.assertEquals(p2():usedSkillTimes(JB_END, Player.HistoryGame), 0)
  lu.assertEquals(p2():getMark(JB .. "_x-turn"), 0)
end

local function checkTwoJibingDraws(damage, expectedLoss)
  local room, owner = FkTest.room, p2()
  setHand(room, owner, {})
  setKingdom(room, p4(), "han")
  owner.hp = 4
  local changed = false
  local skel = fk.CreateSkill { name = "#test_jibing_two_draws_" .. damage }
  skel:addEffect(fk.EventPhaseEnd, {
    global = true,
    can_refresh = function(self, event, target, player, data)
      return not changed and target == owner and player == owner and data.phase == Player.Draw
    end,
    on_refresh = function()
      changed = true
      room:setPlayerProperty(p4(), "kingdom", "wei")
      p4().kingdom = "wei"
      if damage > 0 then
        p3().maxHp, p3().hp = 6, 6
        room:damage { from = owner, to = p3(), damage = damage }
      end
    end,
  })
  local helper = skel:createSkill()
  Fk.skills[helper.name] = helper
  FkTest.setNextReplies(owner, { "1", "1" })
  inRoom(function()
    room:addSkill(helper)
    GameEvent.Turn:create(TurnData:new(owner, "game_rule", { Player.Draw, Player.Draw })):exec()
  end)
  lu.assertTrue(changed)
  lu.assertEquals(owner:usedSkillTimes(JB, Player.HistoryGame), 2)
  lu.assertEquals(owner:getHandcardNum(), 11)
  lu.assertEquals(owner.hp, 4 - expectedLoss)
end

function Testziqiao_han_standard:testJibingBothThresholdsMiss() checkTwoJibingDraws(0, 2) end
function Testziqiao_han_standard:testJibingFirstThresholdMisses() checkTwoJibingDraws(3, 1) end
function Testziqiao_han_standard:testJibingBothThresholdsMet() checkTwoJibingDraws(4, 0) end

return { name = "ziqiao_han_standard" }
