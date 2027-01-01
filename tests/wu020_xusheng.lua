-- WU020 徐盛：疑城延迟弃牌、破军移出/回合末回归真实主流程。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local Pojun = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pojun"

local XUSHENG = "ziqiao_heg__wu020"
local YICHENG = "ziqiao__skill_wu020_1"
local POJUN = "ziqiao__skill_wu020_2"
local DELAY = "ziqiao__skill_wu020_1-delay"
local USE_EQUIP = "ziqiao__skill_wu020_1-use"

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
--- 必须只在外层 inRoom 的房间协同程内调用，禁止嵌套。
local function clear(player)
  local ids = player:getCardIds("he")
  if #ids > 0 then
    FkTest.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove,
      "test", nil, false)
  end
end

Testziqiao_wu020_xusheng = {
  setup = function()
    Fk.currentResponsePattern = nil
    local room = support.initZiqiaoRoom()
    inRoom(function()
      skill_test.installBlankGenerals(room, {
        "wu", "wu", "wu", "wu", "qun", "qun", "qun", "qun",
      })
      for _, player in ipairs(room.players) do clear(player) end
      room:handleAddLoseSkills(room.players[1], YICHENG, nil, false, false)
      room:handleAddLoseSkills(room.players[1], POJUN, nil, false, false)
      lu.assertTrue(room.players[1]:hasSkill(YICHENG))
      lu.assertTrue(room.players[1]:hasSkill(POJUN))
      room:setBanner("RoundCount", 1)
    end)
  end,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_wu020_xusheng:testYichengDrawsThenDelayedDiscard()
  local room, player, ally, source = FkTest.room, p(1), p(2), p(3)
  local slash = give(source, "ziqiao__slash", Card.Spade, 2)
  local spare = give(ally, "ziqiao__slash", Card.Heart, 3)
  local choices
  inRoom(function()
    room.current = source
    player:revealGeneral(false)
    room:moveCardTo(room:printCard("ziqiao__slash", Card.Club, 7), Card.DrawPile)
    FkTest.setRoomBreakpoint(ally, "AskForChoices", function(data)
      if data[5] == YICHENG then
        choices = { data[1], data[2] }
        FkTest.setNextReplies(ally, { { DELAY } })
      end
      return false
    end)
  end)
  skill_test.withSkillRequests(room, YICHENG, {
    askToSkillInvoke = function(self, who, params, original)
      if params.skill_name == YICHENG then return true end
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      room:useCard { from = source, tos = { ally }, card = Fk:getCardById(slash) }
    end)
  end)
  lu.assertEquals(choices, { { DELAY }, { DELAY, USE_EQUIP } })
  lu.assertTrue(table.contains(ally:getCardIds("h"), spare))
  local jingce = "ziqiao__skill_wei032_1"
  local orderChoices, heldSpareAtJingce
  inRoom(function()
    room:handleAddLoseSkills(ally, jingce, nil, false, true)
    ally.hp = 1
    room.logic:trigger(fk.AfterCardUseDeclared, ally, { card = Fk:cloneCard("ziqiao__slash") })
  end)
  skill_test.withSkillRequests(room, "ziqiao__wu020_yicheng_rule", {
    askToDiscard = function(self, who, params, original)
      if params.skill_name == "ziqiao__wu020_yicheng_rule" then
        self:throwCard({ spare }, "ziqiao__wu020_yicheng_rule", who, who)
        return { spare }
      end
      return original(self, who, params)
    end,
  }, function()
    skill_test.withSkillRequests(room, "trigger", {
      askToChoices = function(self, who, params)
        lu.assertIs(who, ally)
        orderChoices = table.map(params.choices, function(choice) return Fk:translate(choice) end)
        return { assert(table.find(params.choices, function(choice) return Fk:translate(choice) == "精策" end)) }
      end,
    }, function()
      skill_test.withSkillRequests(room, jingce, {
        askToSkillInvoke = function()
          heldSpareAtJingce = table.contains(ally:getCardIds("h"), spare)
          return true
        end,
      }, function()
        inRoom(function()
          room.logic:trigger(fk.TurnEnd, source, TurnData:new(source, "game_rule", { Player.Start }))
        end)
      end)
    end)
  end)
  lu.assertItemsEquals(orderChoices, { "疑城：弃牌", "精策" })
  lu.assertTrue(heldSpareAtJingce, "受疑城的角色可以先结算自己的精策")
  lu.assertFalse(table.contains(ally:getCardIds("h"), spare))
end

local function checkYichengUsesEquipment(fromOx)
  local room, ally, source = FkTest.room, p(2), p(3)
  local equip
  inRoom(function()
    room.current = source
    equip = room:printCard("ziqiao__qinggang_sword", Card.Spade, 6)
    if fromOx then
      local ox = room:printCard("ziqiao__wooden_ox", Card.Diamond, 5)
      room:moveCardTo(ox, Card.PlayerEquip, ally, fk.ReasonJustMove, "test")
      ally:addToPile("$sa_carriage", equip.id, false, "test")
      room:moveCardTo(room:printCard("ziqiao__slash", Card.Club, 7), Card.DrawPile)
    else
      room:moveCardTo(equip, Card.DrawPile)
    end
    FkTest.setRoomBreakpoint(ally, "AskForChoices", function(data)
      if data[5] == YICHENG then
        lu.assertEquals(data[1], { DELAY, USE_EQUIP })
        FkTest.setNextReplies(ally, { { USE_EQUIP }, FkTest.ReplyCard(equip, { ally }) })
      end
      return false
    end)
    skill_test.withSkillRequests(room, YICHENG, {
      askToSkillInvoke = function() return true end,
    }, function()
      room:useCard { from = source, tos = { ally }, card = Fk:cloneCard("ziqiao__slash") }
    end)
  end)
  lu.assertEquals(room:getCardArea(equip.id), Card.PlayerEquip)
  lu.assertIs(room:getCardOwner(equip.id), ally)
  lu.assertEquals(#(room:getTag("ziqiao_wu020_yicheng_pending") or {}), 0)
end

function Testziqiao_wu020_xusheng:testYichengCanUseDrawnEquipment()
  checkYichengUsesEquipment(false)
end

function Testziqiao_wu020_xusheng:testYichengCanUseOnlyEquipmentUnderWoodenOx()
  checkYichengUsesEquipment(true)
end

function Testziqiao_wu020_xusheng:testPojunDoesNotAskAgainstUndeterminedTarget()
  local room, owner, target = FkTest.room, p(1), p(5)
  local hand = give(target, "ziqiao__slash")
  local asks = 0
  inRoom(function()
    target:hideGeneral(false)
    target:hideGeneral(true)
    room:setPlayerProperty(target, "kingdom", "unknown")
    skill_test.withSkillRequests(room, POJUN, {
      askToSkillInvoke = function() asks = asks + 1; return false end,
    }, function()
      room:useCard { from = owner, tos = { target }, card = Fk:cloneCard("ziqiao__slash") }
    end)
  end)
  lu.assertEquals(asks, 0)
  lu.assertTrue(table.contains(target:getCardIds("h"), hand))
end

function Testziqiao_wu020_xusheng:testRestrictedObserverGetsPublicLogOnly()
  local visibility = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_visibility"
  local function receiver()
    return {getState = function() return fk.Player_Online end,
      doNotify = function(self, command, bytes) self.cards = cbor.decode(bytes).card end}
  end
  local seat, observer = receiver(), receiver()
  local room = {observers = {{2, observer}}, getSettings = function() return false end,
    room = {hasObserver = function(_, p) return p == observer end}}
  visibility.notifySeats(room, {{id = 2, _observers = {seat}}}, "GameLog",
    {card = {11, 12}}, {card = {-1, 12}})
  lu.assertEquals(seat.cards, {11, 12})
  lu.assertEquals(observer.cards, {-1, 12})
end

local function checkPojunAtTurnEnd(targetDies)
  local room, player, target = FkTest.room, p(1), p(2)
  local slash = give(player, "ziqiao__slash", Card.Spade, 2)
  local first = give(target, "ziqiao__jink", Card.Heart, 3)
  local second = give(target, "ziqiao__jink", Card.Club, 4)
  inRoom(function()
    room.current = player
    player.phase = Player.Play
    player:revealGeneral(false)
  end)
  skill_test.withSkillRequests(room, POJUN, {
    askToSkillInvoke = function(self, who, params, original)
      if params.skill_name == POJUN then return true end
      return original(self, who, params)
    end,
    askToChooseCards = function(self, who, params, original)
      if params.skill_name == POJUN then return { first, second } end
      return original(self, who, params)
    end,
  }, function()
    inRoom(function()
      room:useCard { from = player, tos = { target }, card = Fk:getCardById(slash) }
    end)
  end)
  lu.assertEquals(room:getCardArea(first), Card.Void)
  lu.assertEquals(room:getCardArea(second), Card.Void)
  lu.assertEquals(target:getMark(Pojun.COUNT), 2)
  lu.assertEquals(Pojun.cards(room, target), { first, second })
  lu.assertEquals(Pojun.cards(room, p(3)), {})
  local assertMoveViews = __dofile("../../../tests/support/move_visibility.lua")
  assertMoveViews(first, Card.PlayerHand, Card.Void, { target })
  local returnedLabel
  local sendLog = room.sendLog
  room.sendLog = function(self, log, ...)
    if log.type == "#InvokeSkill" and log.arg == "ziqiao__wu020_pojun_rule" then
      returnedLabel = Fk:translate(log.arg, "zh_CN")
    end
    return sendLog(self, log, ...)
  end
  inRoom(function()
    if targetDies then room:killPlayer { who = target } end
    room.logic:trigger(fk.TurnEnd, player, TurnData:new(player, "game_rule", { Player.Start }))
  end)
  room.sendLog = sendLog
  if not targetDies then lu.assertEquals(returnedLabel, "破军") end
  local area = targetDies and Card.DiscardPile or Card.PlayerHand
  local viewers = targetDies and room.players or { target }
  assertMoveViews(first, Card.Void, area, viewers)
  assertMoveViews(second, Card.Void, area, viewers)
  lu.assertEquals(target:getMark(Pojun.COUNT), 0)
end

function Testziqiao_wu020_xusheng:testPojunRemovesCardsAndReturnsAtTurnEnd()
  checkPojunAtTurnEnd(false)
end

function Testziqiao_wu020_xusheng:testPojunDiscardsPubliclyIfTargetDies()
  checkPojunAtTurnEnd(true)
end

function Testziqiao_wu020_xusheng:testPojunReturnedNullificationCanRespondUnlessGufenRestrictsIt()
  local room, attacker, yang = FkTest.room, p(1), p(2)
  local ids = {}
  inRoom(function()
    skill_test.installDualGenerals(room, yang, {
      main = "ziqiao_heg__shu091", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    skill_test.installDualGenerals(room, p(3), {
      main = "ziqiao_test__shu_3", deputy = "ziqiao_test__shu_4", kingdom = "shu",
    })
    local weapon = room:printCard("ziqiao__dragon_phoenix", Card.Spade, 2)
    room:moveCardTo(weapon, Card.PlayerEquip, attacker, fk.ReasonPut)
    room.current = attacker
    attacker.phase = Player.Play
  end)
  local slash = give(attacker, "ziqiao__slash", Card.Spade, 2)
  local black = give(yang, "ziqiao__nullification", Card.Spade, 11)
  local diamond = give(yang, "ziqiao__guozhan__nullification", Card.Diamond, 12)
  skill_test.withSkillRequests(room, POJUN, {
    askToSkillInvoke = function() return true end,
    askToChooseCards = function() return { black, diamond } end,
  }, function()
    inRoom(function()
      room:useCard { from = attacker, tos = { yang }, card = Fk:getCardById(slash) }
      ids = Pojun.cards(room, yang)
      room.logic:trigger(fk.TurnEnd, attacker, TurnData:new(attacker, "game_rule", { Player.Start }))
    end)
  end)
  lu.assertItemsEquals(ids, { black, diamond })
  lu.assertTrue(table.contains(yang:getCardIds("h"), black))
  lu.assertTrue(table.contains(yang:getCardIds("h"), diamond))
  lu.assertTrue(yang:prohibitUse(Fk:getCardById(diamond)))
  lu.assertFalse(yang:prohibitUse(Fk:getCardById(black)))
  local result
  FkTest.setNextReplies(yang, { { card = black } })
  inRoom(function()
    result = room:askToNullification({ yang }, { pattern = "nullification", skill_name = "duel_skill" })
  end)
  lu.assertNotNil(result)
  lu.assertEquals(result.card.id, black)
end

return { name = "ziqiao_wu020_xusheng" }
