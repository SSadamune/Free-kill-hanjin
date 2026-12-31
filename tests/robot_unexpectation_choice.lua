-- 专项：【出其不意】的展示选牌与命中概率。
-- 运行：python scripts/test.py --file tests/robot_unexpectation_choice.lua --timeout 300
local support = __dofile("../../../tests/support/hegemony.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")
local Unexpectation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.unexpectation"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local VisibilitySkill = require "ltk.core.skill_type.visibility"

Testziqiao_robot_unexpectation_choice = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function scenario(fn)
  local ok, err
  FkTest.runInRoom(function()
    local room = FkTest.room
    skillTest.installBlankGenerals(room, { "wei", "shu", "wei", "wu", "wu", "qun", "han", "jin" })
    for _, actor in ipairs(room.players) do actor.ai.personalityAxes = nil end
    room.current = room.players[1]
    room:setPlayerProperty(room.players[1], "phase", Player.Play)
    ok, err = xpcall(fn, debug.traceback, room, table.unpack(room.players, 1, 4))
  end)
  assert(ok, err or "unexpectation scenario did not reach its assertions")
end

local function give(room, player, name, number, suit)
  local card = room:printCard(name, suit or Card.Heart, number or 5)
  room:obtainCard(player, card, true)
  return card
end

local function clearBoard(room)
  for _, actor in ipairs(room.players) do
    local cards = actor:getCardIds("he")
    if #cards > 0 then room:throwCard(cards, "test", actor, actor) end
  end
end

-- 只让指定牌对所有人可见；其余牌仍按引擎默认规则判断。
local function installVisible(room, ids)
  room.status_skills[VisibilitySkill] = room.status_skills[VisibilitySkill] or {}
  table.insert(room.status_skills[VisibilitySkill], {
    moveVisible = function() end,
    cardVisible = function(_, _, card)
      if ids[card.id] then return true end
    end,
  })
end

local function fakeViewer(ids)
  return {
    kingdom = "unknown",
    cardVisible = function(_, id) return ids[id] == true end,
  }
end

function Testziqiao_robot_unexpectation_choice:testSuitComparisonMatchesTheEngine()
  scenario(function()
    local used = { suit = Card.Heart }
    lu.assertTrue(Unexpectation.differs(used.suit, Card.Spade))
    lu.assertFalse(Unexpectation.differs(used.suit, Card.Heart))
    -- 无花色牌不与其他牌相同：diff=true 时引擎也返回 false。
    lu.assertFalse(Unexpectation.differs(Card.NoSuit, Card.Heart))
    lu.assertFalse(Unexpectation.differs(Card.Heart, Card.NoSuit))
    lu.assertFalse(Unexpectation.differs(Card.NoSuit, Card.NoSuit))
    -- 未知花色在引擎里直接算作不同。
    lu.assertTrue(Unexpectation.differs(Card.Unknown, Card.Heart))
    lu.assertTrue(Unexpectation.differs(Card.Heart, Card.Unknown))

    local usedCard = Fk:cloneCard("ziqiao__unexpectation")
    usedCard.suit = Card.Heart
    local revealed = Fk:cloneCard("ziqiao__jink")
    revealed.suit = Card.Spade
    lu.assertEquals(revealed:compareSuitWith(usedCard, true),
      Unexpectation.differs(usedCard.suit, revealed.suit))
  end)
end

function Testziqiao_robot_unexpectation_choice:testChanceUsesChooserVisibilityAndObserverKnowledge()
  scenario(function(room, _, enemy)
    enemy:throwAllCards("h")
    local heart = give(room, enemy, "ziqiao__jink", 5, Card.Heart)
    local spade = give(room, enemy, "ziqiao__jink", 6, Card.Spade)
    local used = { suit = Card.Heart }
    local none = fakeViewer({})
    local all = fakeViewer({ [heart.id] = true, [spade.id] = true })
    local sameOnly = fakeViewer({ [heart.id] = true })

    -- 用牌者看得到异色牌：确定命中。
    lu.assertEquals(Unexpectation.chance(used, enemy, all, all), 1)
    -- 用牌者全是暗牌：按一张未知牌四色均匀估算。
    lu.assertEquals(Unexpectation.chance(used, enemy, none, none), 0.75)
    -- 只看到同色牌、另有一张暗牌：暗牌仍未知。
    lu.assertEquals(Unexpectation.chance(used, enemy, sameOnly, sameOnly), 0.75)
    -- 目标本人知道暗牌花色，用它补全用牌者看不到的部分。
    lu.assertEquals(Unexpectation.chance(used, enemy, sameOnly, enemy), 1)
    lu.assertEquals(Unexpectation.chance(used, enemy, none, enemy), 0.5)

    -- 全部已知同色：不能预期伤害。
    enemy:throwAllCards("h")
    local firstHeart = give(room, enemy, "ziqiao__jink", 5, Card.Heart)
    local secondHeart = give(room, enemy, "ziqiao__jink", 6, Card.Heart)
    all = fakeViewer({ [firstHeart.id] = true, [secondHeart.id] = true })
    lu.assertEquals(Unexpectation.chance(used, enemy, all, all), 0)
    lu.assertEquals(Unexpectation.chance(used, enemy, none, enemy), 0)

    -- 无花色牌永远不会命中；未知花色则必然命中。
    lu.assertEquals(Unexpectation.chance({ suit = Card.NoSuit }, enemy, none, none), 0)
    lu.assertEquals(Unexpectation.chance({ suit = Card.Unknown }, enemy, none, none), 1)
  end)
end

function Testziqiao_robot_unexpectation_choice:testExpectedAppliesTheChanceOnlyOnce()
  scenario(function(room, player, enemy)
    enemy:throwAllCards("h")
    give(room, enemy, "ziqiao__jink", 5, Card.Heart)
    give(room, enemy, "ziqiao__jink", 6, Card.Spade)
    local used = { suit = Card.Heart }
    local none = fakeViewer({})
    lu.assertAlmostEquals(
      Unexpectation.expected(player.ai, 10, used, enemy, none),
      Personality.binaryValue(player.ai, 0.75, 10), 1e-8)
    lu.assertEquals(Unexpectation.expected(player.ai, 0, used, enemy, none), 0)
  end)
end

function Testziqiao_robot_unexpectation_choice:testChoosePrefersVisibleDifferentSuitThenAHiddenCard()
  scenario(function(room, player, enemy)
    enemy:throwAllCards("h")
    local heart = give(room, enemy, "ziqiao__jink", 5, Card.Heart)
    local spade = give(room, enemy, "ziqiao__jink", 6, Card.Spade)
    local used = { suit = Card.Heart }

    -- 已知异色：直接选它。
    local all = { player = fakeViewer({ [heart.id] = true, [spade.id] = true }) }
    lu.assertEquals(Unexpectation.choose(all, used, enemy), spade.id)

    -- 只看到同色：选暗牌，而不是从整只手牌随机。
    local sameOnly = { player = fakeViewer({ [heart.id] = true }) }
    lu.assertEquals(Unexpectation.choose(sameOnly, used, enemy), spade.id)

    -- 没有异色可选：选一张已知同色牌，伤害为 0。
    room:throwCard(spade, "test", enemy, enemy)
    local onlyHeart = { player = fakeViewer({ [heart.id] = true }) }
    lu.assertEquals(Unexpectation.choose(onlyHeart, used, enemy), heart.id)

    -- 无花色牌无法造成伤害，不必公开暗牌。
    give(room, enemy, "ziqiao__jink", 7, Card.Club)
    lu.assertEquals(Unexpectation.choose(sameOnly, { suit = Card.NoSuit }, enemy), heart.id)
  end)
end

local function revealByUsingCard(room, player, enemy, used)
  local revealed = {}
  local originalShow = room.showCards
  room.showCards = function(self, cards, from, ...)
    table.insertTable(revealed, Card:getIdList(cards))
    return originalShow(self, cards, from, ...)
  end
  local raw
  local originalHandle = player.ai.handleAskForCardChosen
  function player.ai:handleAskForCardChosen(data)
    local value = originalHandle(self, data)
    if (data[3] or ""):find("#ziqiao__unexpectation-show", 1, true) then raw = value end
    return value
  end
  room:useCard { from = player, tos = { enemy }, card = used }
  room.showCards = originalShow
  player.ai.handleAskForCardChosen = originalHandle
  return raw, revealed
end

function Testziqiao_robot_unexpectation_choice:testFriendlyTargetShowsMatchingSuitAndKeepsHp()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    clearBoard(room)
    room:setPlayerProperty(ally, "hp", 4)
    room:setPlayerProperty(ally, "shield", 0)
    lu.assertTrue(player.ai:isFriend(ally))
    local diff = give(room, ally, "ziqiao__jink", 6, Card.Spade)
    local same = give(room, ally, "ziqiao__jink", 5, Card.Heart)
    installVisible(room, { [same.id] = true, [diff.id] = true })
    local used = give(room, player, "ziqiao__unexpectation", 2, Card.Heart)
    lu.assertEquals(Unexpectation.hitChance(player.ai, used, ally, player), 0)
    lu.assertEquals(Unexpectation.hitChance(room.players[2].ai, used, ally, player), 0)
    local raw, revealed = revealByUsingCard(room, player, ally, used)
    lu.assertEquals(raw, same.id)
    lu.assertEquals(revealed, { same.id })
    lu.assertEquals(ally.hp, 4)
  end)
end

function Testziqiao_robot_unexpectation_choice:testFriendlyTargetUsesHiddenCardBeforeKnownDamage()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    clearBoard(room)
    local diff = give(room, ally, "ziqiao__jink", 6, Card.Spade)
    local hidden = give(room, ally, "ziqiao__jink", 5, Card.Heart)
    installVisible(room, { [diff.id] = true })
    local used = give(room, player, "ziqiao__unexpectation", 2, Card.Heart)
    lu.assertAlmostEquals(Unexpectation.hitChance(player.ai, used, ally, player), 0.75, 1e-8)
    lu.assertEquals(Unexpectation.hitChance(ally.ai, used, ally, player), 0)
    local raw = revealByUsingCard(room, player, ally, used)
    lu.assertEquals(raw, hidden.id)
  end)
end

function Testziqiao_robot_unexpectation_choice:testShowRequestUsesVisibleDifferentSuit()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    clearBoard(room)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    local same = give(room, enemy, "ziqiao__jink", 5, Card.Heart)
    local diff = give(room, enemy, "ziqiao__jink", 6, Card.Spade)
    installVisible(room, { [same.id] = true, [diff.id] = true })
    local used = give(room, player, "ziqiao__unexpectation", 2, Card.Heart)

    local raw, revealed = revealByUsingCard(room, player, enemy, used)
    lu.assertEquals(raw, diff.id)
    lu.assertEquals(revealed, { diff.id })
    lu.assertEquals(enemy.hp, 3)
  end)
end

function Testziqiao_robot_unexpectation_choice:testShowRequestChoosesAHiddenCardInsteadOfWholeHandRandom()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    clearBoard(room)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    local same = give(room, enemy, "ziqiao__jink", 5, Card.Heart)
    local hidden = give(room, enemy, "ziqiao__jink", 6, Card.Spade)
    -- 只有同色牌是明的；异色牌在暗牌里。
    installVisible(room, { [same.id] = true })
    local used = give(room, player, "ziqiao__unexpectation", 2, Card.Heart)

    local raw, revealed = revealByUsingCard(room, player, enemy, used)
    lu.assertEquals(raw, hidden.id)
    lu.assertEquals(revealed, { hidden.id })
    lu.assertEquals(enemy.hp, 3)
  end)
end

function Testziqiao_robot_unexpectation_choice:testShowRequestDoesNotClaimDamageWhenAllKnownCardsMatch()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    enemy.serverplayer:setState(fk.Player_Robot)
    clearBoard(room)
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    local first = give(room, enemy, "ziqiao__jink", 5, Card.Heart)
    local second = give(room, enemy, "ziqiao__jink", 6, Card.Heart)
    installVisible(room, { [first.id] = true, [second.id] = true })
    local used = give(room, player, "ziqiao__unexpectation", 2, Card.Heart)

    local raw, revealed = revealByUsingCard(room, player, enemy, used)
    lu.assertTrue(raw == first.id or raw == second.id)
    lu.assertEquals(#revealed, 1)
    lu.assertEquals(enemy.hp, 4)
  end)
end

function Testziqiao_robot_unexpectation_choice:testNullificationUsesTheTargetsOwnSuitKnowledge()
  scenario(function(room, player, enemy)
    local ai = player.ai
    local function threat(suit)
      player:throwAllCards("h")
      give(room, player, "ziqiao__jink", 5, suit)
      local card = Fk:cloneCard("ziqiao__unexpectation")
      card.suit = Card.Heart
      local effect = CardEffectData:new { from = enemy, to = player, card = card }
      return Nullification.threat(ai, effect)
    end

    lu.assertEquals(threat(Card.Heart), 0)
    lu.assertTrue(threat(Card.Spade) > 0)
  end)
end

return { name = "ziqiao_robot_unexpectation_choice" }
