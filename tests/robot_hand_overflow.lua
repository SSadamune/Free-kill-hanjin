-- 专项：机器人手牌超过当前上限时，只按溢出比例折算自己手牌的持有价值。
-- 运行：python scripts/test.py --file tests/robot_hand_overflow.lua --timeout 300
local support = __dofile("../../../tests/support/hegemony.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"

Testqiao_robot_hand_overflow = { setup = support.initQiaoRoom, tearDown = support.clearRoom }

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
function Testqiao_robot_hand_overflow:testEveryHeldCardKindUsesTheSameOverflowRatio()
  scenario(function(room)
    local player = room.players[1]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    room:setPlayerProperty(player, "hp", 4)
    lu.assertEquals(player:getMaxCards(), 4)

    player.ai.personalityAxes = { tactics = -0.5 }
    local peach = give(room, player, "qiao__peach", 4)
    local slash = give(room, player, "qiao__slash", 7, Card.Spade)
    local jink = give(room, player, "qiao__jink", 2, Card.Heart)
    local trick = give(room, player, "qiao__lightning", 1, Card.Spade)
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
    give(room, player, "qiao__lightning")
    check(1)
    give(room, player, "qiao__lightning")
    check(2)
    give(room, player, "qiao__lightning")
    give(room, player, "qiao__lightning")
    check(4)
  end)
end

-- 上限是当前有效 getMaxCards()：同一手牌数下改变体力上限，折扣应随之重算。
function Testqiao_robot_hand_overflow:testCurrentHandLimitChangesTheRatio()
  scenario(function(room)
    local player = room.players[1]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    local measured = give(room, player, "qiao__lightning", 1, Card.Spade)
    for _ = 1, 5 do give(room, player, "qiao__jink") end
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
function Testqiao_robot_hand_overflow:testCardsOutsideTheRobotsHandAreNotDiscounted()
  scenario(function(room)
    local player, enemy = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(enemy, "hp", 4)

    local own = give(room, player, "qiao__jink", 2, Card.Heart)
    local otherHand = give(room, enemy, "qiao__lightning", 3, Card.Spade)
    local equipment = give(room, player, "qiao__eight_diagram", 4, Card.Spade)
    room:moveCardTo(equipment, Card.PlayerEquip, player, fk.ReasonPut)
    local unowned = room:printCard("qiao__lightning", Card.Club, 6)
    room:moveCards { ids = { unowned.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }

    local before = {
      own = Cost.value(player.ai, own.id),
      otherHand = Cost.value(player.ai, otherHand.id),
      equipment = Cost.value(player.ai, equipment.id),
      unowned = Cost.value(player.ai, unowned.id),
    }
    for _ = 1, 4 do give(room, player, "qiao__lightning") end
    assertFactor(player, 4)

    lu.assertAlmostEquals(Cost.value(player.ai, own.id), before.own * expectedFactor(5, 1), 1e-8)
    lu.assertAlmostEquals(Cost.value(player.ai, otherHand.id), before.otherHand, 1e-8)
    lu.assertAlmostEquals(Cost.value(player.ai, equipment.id), before.equipment, 1e-8)
    lu.assertAlmostEquals(Cost.value(player.ai, unowned.id), before.unowned, 1e-8)
  end)
end

-- 真实出牌请求仍由原生回包和结算消费；溢出折扣只改变费用侧，不替代牌效。
function Testqiao_robot_hand_overflow:testOverflowedRobotUsesARealCardRequest()
  scenario(function(room)
    local player, enemy = room.players[1], room.players[2]
    for _, actor in ipairs(room.players) do actor:throwAllCards("he") end
    room:setPlayerProperty(player, "hp", 2)
    room:setPlayerProperty(enemy, "hp", 4)
    local slash = give(room, player, "qiao__slash", 7, Card.Spade)
    for _ = 1, 3 do give(room, player, "qiao__jink") end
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

return { name = "qiao_robot_hand_overflow" }
