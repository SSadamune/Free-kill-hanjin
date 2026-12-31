-- 专项：区分留牌排序、主动用牌的实际损失和等量换牌，验证连续出牌及弃牌。
-- 运行：python scripts/test.py --file tests/robot_hand_overflow.lua --timeout 300
local support = __dofile("../../../tests/support/hegemony.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"

Testziqiao_robot_hand_overflow = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function scenario(fn)
  local ok, err
  FkTest.runInRoom(function()
    local room = FkTest.room
    for _, player in ipairs(room.players) do player.ai.personalityAxes = nil end
    skillTest.installBlankGenerals(room, { "jin", "wei", "jin", "jin", "jin", "jin", "jin", "jin" })
    room.current = room.players[1]
    room:setPlayerProperty(room.players[1], "phase", Player.Play)
    ok, err = xpcall(fn, debug.traceback, room)
  end)
  assert(ok, err or "hand overflow scenario did not reach its assertions")
end

local function give(room, player, name, number, suit)
  local card = room:printCard(name, suit or Card.Heart, number or 5)
  room:obtainCard(player, card, true)
  return card
end

function Testziqiao_robot_hand_overflow:testTwoCardConversionsDoNotMakeTheOnlySlashSpare()
  scenario(function(room)
    local player = room.players[1]
    player:throwAllCards("he")
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 4)
    local spear = give(room, player, "ziqiao__spear")
    room:moveCardTo(spear, Card.PlayerEquip, player, fk.ReasonPut)
    local slash = give(room, player, "ziqiao__thunder__slash")
    local trick = give(room, player, "ziqiao__dismantlement")
    give(room, player, "ziqiao__nullification")
    lu.assertEquals(Cost.value(player.ai, slash.id), 4)
    room:askToDiscard(player, { min_num = 1, max_num = 1, cancelable = false, skill_name = "phase_discard" })
    lu.assertEquals(room:getCardArea(trick.id), Card.DiscardPile)
    room:throwCard(spear.id, "test", player, player)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu027_1", nil, false, true)
    local jink = give(room, player, "ziqiao__jink")
    lu.assertEquals(Cost.value(player.ai, slash.id), 4)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu019_2", nil, false, true)
    lu.assertEquals(Cost.value(player.ai, jink.id), 6)
    give(room, player, "ziqiao__slash")
    lu.assertEquals(Cost.value(player.ai, slash.id), 2)
  end)
end

function Testziqiao_robot_hand_overflow:testPlayCostOnlyCreditsDiscardsActuallySaved()
  scenario(function(room)
    local player = room.players[1]
    player:throwAllCards("he")
    room:setPlayerProperty(player, "hp", 2)
    local cheap = give(room, player, "ziqiao__lightning")
    local wine = give(room, player, "ziqiao__analeptic")
    local counter = give(room, player, "ziqiao__nullification")
    local ai = player.ai
    ai.command = "PlayCard"
    lu.assertEquals(Cost.playCost(ai, { cheap.id }), 0)
    lu.assertEquals(Cost.playCost(ai, { wine.id }), 4)
    lu.assertEquals(Cost.playCost(ai, { wine.id, cheap.id }), 5)
    lu.assertEquals(Cost.playCost(ai, { wine.id, counter.id }), 11)
    lu.assertEquals(Cost.replacementValue(ai, cheap.id), 1)
    room:setPlayerProperty(player, "hp", 1)
    lu.assertEquals(Cost.playCost(ai, { wine.id, cheap.id }), 0)
    lu.assertEquals(Cost.playCost(ai, { counter.id }), 2)
    ai.command = "AskForUseCard"
    lu.assertTrue(Cost.playCost(ai, { cheap.id }) > 0)
    ai.command = nil
  end)
end

function Testziqiao_robot_hand_overflow:testExemptCardsNeitherCauseNorPayForOverflow()
  scenario(function(room)
    local player = room.players[1]
    player:throwAllCards("he")
    room:setPlayerProperty(player, "hp", 1)
    room:handleAddLoseSkills(player, "ziqiao__skill_han007_1", nil, false, true)
    local minsi = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.minsi"
    local free = give(room, player, "ziqiao__jink")
    room:setCardMark(free, minsi.markName(player), 1)
    local wine = give(room, player, "ziqiao__analeptic")
    player.ai.command = "PlayCard"
    lu.assertEquals(Cost.playCost(player.ai, { wine.id }), 5)
    give(room, player, "ziqiao__nullification")
    lu.assertEquals(Cost.playCost(player.ai, { wine.id }), 0)
    lu.assertEquals(Cost.playCost(player.ai, { free.id }), 6)
    player.ai.command = nil
  end)
end

function Testziqiao_robot_hand_overflow:testSpearUsesTwoSurplusCardsButKeepsTheLastDefense()
  scenario(function(room)
    local player, enemy = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(player, "hp", 3)
    room:moveCardTo(give(room, player, "ziqiao__spear"), Card.PlayerEquip, player, fk.ReasonPut)
    local wine = give(room, player, "ziqiao__analeptic")
    local defense = give(room, player, "ziqiao__jink")
    local kept = give(room, player, "ziqiao__nullification")
    lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
    room:setPlayerProperty(player, "hp", 1)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__spear_skill")
    lu.assertItemsEquals(action.card.subcards, { wine.id, defense.id })
    lu.assertEquals(action.targets, { enemy.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(player:getCardIds("h"), { kept.id })
  end)
end

function Testziqiao_robot_hand_overflow:testSpearNeedsAnUpcomingDiscardToSpendSurplus()
  scenario(function(room)
    local player, enemy = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(enemy, "hp", 4)
    room:moveCardTo(give(room, player, "ziqiao__spear"), Card.PlayerEquip, player, fk.ReasonPut)
    give(room, player, "ziqiao__analeptic")
    give(room, player, "ziqiao__jink")
    local kept = give(room, player, "ziqiao__nullification")

    GameEvent.Turn:create(TurnData:new(player, "game_rule", { Player.Play })):exec()
    lu.assertEquals(player:getHandcardNum(), 3)
    lu.assertEquals(enemy.hp, 4)
    GameEvent.Turn:create(TurnData:new(player, "game_rule", { Player.Play, Player.Discard })):exec()
    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(player:getCardIds("h"), { kept.id })
  end)
end

local function playNext(room, player)
  local action = Request:new(player, "PlayCard"):getResult(player)
  lu.assertIsTable(action)
  local use = room:handleUseCardReply(player, action)
  lu.assertIsTable(use)
  room:useCard(use)
  return action
end

function Testziqiao_robot_hand_overflow:testPaidEquipmentWaitsForProductivePlays()
  scenario(function(room)
    local player, enemy = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(enemy, "hp", 4)
    local spear = give(room, player, "ziqiao__spear")
    local map = give(room, player, "ziqiao__wonder_map")
    local slash = give(room, player, "ziqiao__ice__slash", 7, Card.Spade)
    local wine = give(room, player, "ziqiao__analeptic")
    local horse = give(room, player, "ziqiao__jingfan")
    local defense = give(room, player, "ziqiao__nullification")
    local first, second = playNext(room, player), playNext(room, player)
    lu.assertItemsEquals({ first.card, second.card }, { spear.id, horse.id })
    lu.assertEquals(playNext(room, player).card, wine.id)
    local attack = playNext(room, player)
    lu.assertEquals(attack.card, slash.id)
    lu.assertEquals(attack.targets, { enemy.id })
    lu.assertEquals(enemy.hp, 2)
    lu.assertEquals(room:getCardArea(map.id), Card.PlayerHand)
    lu.assertEquals(room:getCardArea(defense.id), Card.PlayerHand)
  end)
end

function Testziqiao_robot_hand_overflow:testPaidEquipmentStillResolvesWhenNoSafeAttackExists()
  scenario(function(room)
    local player = room.players[1]
    for _, actor in ipairs(room.players) do
      actor:throwAllCards("he")
      room:setPlayerProperty(actor, "kingdom", player.kingdom)
    end
    player.serverplayer:setState(fk.Player_Robot)
    local map = give(room, player, "ziqiao__wonder_map")
    local slash = give(room, player, "ziqiao__slash")
    lu.assertEquals(playNext(room, player).card, map.id)
    lu.assertEquals(room:getCardArea(map.id), Card.PlayerEquip)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_hand_overflow:testTrickBeforeEntryDiscardThenRecheckPayment()
  scenario(function(room)
    local player, enemy = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    player.serverplayer:setState(fk.Player_Robot)
    local map = give(room, player, "ziqiao__wonder_map")
    local duel = give(room, player, "ziqiao__duel")
    local spare = give(room, player, "ziqiao__lightning")
    local hp = enemy.hp
    lu.assertEquals(playNext(room, player).card, duel.id)
    lu.assertEquals(enemy.hp, hp - 1)
    lu.assertEquals(playNext(room, player).card, map.id)
    lu.assertEquals(room:getCardArea(spare.id), Card.DiscardPile)
  end)
end

local function expectedFactor(hand, limit)
  return 1 / (1 + Cost.handOverflowStep * math.max(0, hand - limit))
end

local function assertFactor(player, expected)
  lu.assertEquals(player:getHandcardNum() - player:getMaxCards(), expected)
  lu.assertAlmostEquals(Cost.handOverflowFactor(player.ai),
    expectedFactor(player:getHandcardNum(), player:getMaxCards()), 1e-8)
end

-- 同一批牌在 0/1/2/4 点溢出时按同一比例折算；主动消费的 holdValue 只
-- 叠加一次溢出折扣，原有的 holdRatio 仍只作用于基础使用分。
function Testziqiao_robot_hand_overflow:testEveryHeldCardKindUsesTheSameOverflowRatio()
  scenario(function(room)
    local player = room.players[1]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    room:setPlayerProperty(player, "hp", 4)
    lu.assertEquals(player:getMaxCards(), 4)

    player.ai.personalityAxes = { tactics = -0.5 }
    local peach = give(room, player, "ziqiao__peach", 4)
    local slash = give(room, player, "ziqiao__slash", 7, Card.Spade)
    local jink = give(room, player, "ziqiao__jink", 2, Card.Heart)
    local trick = give(room, player, "ziqiao__lightning", 1, Card.Spade)
    local cards = { peach, slash, jink, trick }
    local base = {}
    for index, card in ipairs(cards) do base[index] = Cost.value(player.ai, card.id) end

    local function check(excess)
      assertFactor(player, excess)
      local factor = expectedFactor(player:getHandcardNum(), player:getMaxCards())
      for index, card in ipairs(cards) do
        local value = Cost.value(player.ai, card.id)
        lu.assertAlmostEquals(value, base[index] * factor, 1e-8)
      end
      lu.assertAlmostEquals(Cost.holdValue(player.ai, trick.id), Cost.holdRatio * Cost.value(player.ai, trick.id), 1e-8)
    end

    check(0)
    give(room, player, "ziqiao__lightning")
    check(1)
    give(room, player, "ziqiao__lightning")
    check(2)
    give(room, player, "ziqiao__lightning")
    give(room, player, "ziqiao__lightning")
    check(4)
  end)
end

-- 上限是当前有效 getMaxCards()：同一手牌数下改变体力上限，折扣应随之重算。
function Testziqiao_robot_hand_overflow:testCurrentHandLimitChangesTheRatio()
  scenario(function(room)
    local player = room.players[1]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    local measured = give(room, player, "ziqiao__lightning", 1, Card.Spade)
    for _ = 1, 5 do give(room, player, "ziqiao__jink") end
    lu.assertEquals(player:getHandcardNum(), 6)

    for _, limit in ipairs({ 4, 2, 0 }) do
      room:setPlayerProperty(player, "hp", limit)
      lu.assertEquals(player:getMaxCards(), limit)
      assertFactor(player, 6 - limit)
      lu.assertAlmostEquals(Cost.value(player.ai, measured.id), expectedFactor(6, limit), 1e-8)
    end
  end)
end

-- 他人的手牌、自己的装备区和尚未取得的牌不参与这层折扣。
function Testziqiao_robot_hand_overflow:testCardsOutsideTheRobotsHandAreNotDiscounted()
  scenario(function(room)
    local player, enemy = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(enemy, "hp", 4)

    local own = give(room, player, "ziqiao__jink", 2, Card.Heart)
    local otherHand = give(room, enemy, "ziqiao__lightning", 3, Card.Spade)
    local equipment = give(room, player, "ziqiao__eight_diagram", 4, Card.Spade)
    room:moveCardTo(equipment, Card.PlayerEquip, player, fk.ReasonPut)
    local unowned = room:printCard("ziqiao__lightning", Card.Club, 6)
    room:moveCards { ids = { unowned.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }

    local before = {
      own = Cost.value(player.ai, own.id),
      otherHand = Cost.value(player.ai, otherHand.id),
      equipment = Cost.value(player.ai, equipment.id),
      unowned = Cost.value(player.ai, unowned.id),
    }
    for _ = 1, 4 do give(room, player, "ziqiao__lightning") end
    assertFactor(player, 4)

    lu.assertAlmostEquals(Cost.value(player.ai, own.id), before.own * expectedFactor(5, 1), 1e-8)
    lu.assertAlmostEquals(Cost.value(player.ai, otherHand.id), before.otherHand, 1e-8)
    lu.assertAlmostEquals(Cost.value(player.ai, equipment.id), before.equipment, 1e-8)
    lu.assertAlmostEquals(Cost.value(player.ai, unowned.id), before.unowned, 1e-8)
  end)
end

-- 真实出牌请求仍由原生回包和结算消费；溢出折扣只改变费用侧，不替代牌效。
function Testziqiao_robot_hand_overflow:testOverflowedRobotUsesARealCardRequest()
  scenario(function(room)
    local player, enemy = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    room:setPlayerProperty(player, "hp", 2)
    room:setPlayerProperty(enemy, "hp", 4)
    local slash = give(room, player, "ziqiao__slash", 7, Card.Spade)
    for _ = 1, 3 do give(room, player, "ziqiao__jink") end
    assertFactor(player, 2)

    player.serverplayer:setState(fk.Player_Robot)
    room.current = player
    room:setPlayerProperty(player, "phase", Player.Play)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertNotNil(action)
    lu.assertEquals(action.card, slash.id)
    lu.assertEquals(action.targets, { enemy.id })
    room:useCard(room:handleUseCardReply(player, action))

    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
  end)
end

function Testziqiao_robot_hand_overflow:testMinsiTradesSingleThirteenForTwoDraws()
  scenario(function(room)
    local player = room.players[1]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_han007_1", nil, false, true)
    local material = give(room, player, "ziqiao__slash", 13, Card.Spade)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(type(action.card), "table")
    lu.assertEquals(action.card.skill, "ziqiao__skill_han007_1")
    lu.assertEquals(action.card.subcards, { material.id })
    room:handleUseCardReply(player, action)
    lu.assertEquals(player:getHandcardNum(), 2)
  end)
end

function Testziqiao_robot_hand_overflow:testMinsiDeclinesBreakEvenReplacementEvenWhenOverLimit()
  scenario(function(room)
    local player = room.players[1]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    room:setPlayerProperty(player, "hp", 2)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_han007_1", nil, false, true)
    local king = give(room, player, "ziqiao__nullification", 13, Card.Spade)
    for _ = 1, 5 do give(room, player, "ziqiao__nullification", 2, Card.Spade) end
    assertFactor(player, 4)
    local income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
    lu.assertAlmostEquals(Cost.replacementValue(player.ai, king.id), 2 * income.unknown(player.ai, player), 1e-8)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertFalse(type(action) == "table" and type(action.card) == "table"
      and action.card.skill == "ziqiao__skill_han007_1")
  end)
end

function Testziqiao_robot_hand_overflow:testZhihengKeepsValuableTricksWhenOverLimit()
  scenario(function(room)
    local player = room.players[1]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    room:setPlayerProperty(player, "hp", 3)
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wu001_1", nil, false, true)
    local cheap = give(room, player, "ziqiao__lightning", 1, Card.Spade)
    for _ = 1, 4 do give(room, player, "ziqiao__dismantlement", 6, Card.Spade) end
    assertFactor(player, 2)
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card.skill, "ziqiao__skill_wu001_1")
    lu.assertEquals(action.card.subcards, { cheap.id })
  end)
end

function Testziqiao_robot_hand_overflow:testJuyiChargesFullValueForEquippedSlashMaterial()
  scenario(function(room)
    local player, target = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    local equipment = give(room, player, "ziqiao__eight_diagram", 4, Card.Heart)
    room:moveCardTo(equipment, Card.PlayerEquip, player, fk.ReasonPut)
    local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
    local slash = Fk:cloneCard("ziqiao__slash", Card.Heart, 4)
    local free = cards.juyiSlashValue(player.ai, slash, target)
    slash:addSubcard(equipment.id)
    lu.assertAlmostEquals(free - cards.juyiSlashValue(player.ai, slash, target),
      Cost.value(player.ai, equipment.id, "slash"), 1e-8)
  end)
end

function Testziqiao_robot_hand_overflow:testJuyiExcludesTheSlashUseOfAConvertedHandCard()
  scenario(function(room)
    local player, target = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
    local onlyAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
    room:setPlayerProperty(player, "kingdom", "shu")
    local red = give(room, player, "ziqiao__lightning", 4, Card.Heart)
    local slash = Fk:cloneCard("ziqiao__slash", Card.Heart, 4)
    local free = cards.juyiSlashValue(player.ai, slash, target)
    slash:addSubcard(red.id)
    room:handleAddLoseSkills(player, "ziqiao__skill_shu002_1", nil, false, true)
    lu.assertAlmostEquals(free - cards.juyiSlashValue(player.ai, slash, target), 1, 1e-8)
    room:handleAddLoseSkills(player, "ziqiao__skill_shuhan077_2", nil, false, true)
    lu.assertTrue(onlyAs.isForbidden(player, red))
    lu.assertAlmostEquals(cards.juyiSlashValue(player.ai, slash, target), free, 1e-8)
  end)
end

return { name = "ziqiao_robot_hand_overflow" }
