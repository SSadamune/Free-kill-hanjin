local T = __dofile("../../../tests/support/miaoxian.lua")
Testziqiao_miaoxian_jin = T.suite()

function Testziqiao_miaoxian_jin:testShangqingCurrentDiscardAndPhase()
  T.run(function(room, p, a)
    local old = T.give(a)
    room:throwCard(old, "test", a)
    room:clearHistory(Player.HistoryTurn)
    local x, y = T.give(a), T.give(p)
    room:throwCard(x, "test", a)
    T.install(p, "jin061")
    p.phase = Player.Discard
    lu.assertEquals(p:getMaxCards(), p.hp + 1)
    local asks = 0
    T.with(room, "ziqiao__skill_jin061_1", {
      askToChoosePlayers = function(_, _, params)
        lu.assertFalse(params.cancelable)
        asks = asks + 1
        return { p }
      end,
    }, function()
      room.logic:trigger(fk.EventPhaseEnd, p, { phase = Player.Discard })
      lu.assertEquals(asks, 0)
      room:throwCard(y, "test", p)
      lu.assertEquals(p:getMaxCards(), p.hp + 2)
      room:obtainCard(a, x, true, fk.ReasonJustMove)
      lu.assertEquals(p:getMaxCards(), p.hp + 1)
      room:throwCard(x, "test", a)
      lu.assertEquals(p:getMaxCards(), p.hp + 2)
      local before = p:getHandcardNum()
      room.logic:trigger(fk.EventPhaseEnd, p, { phase = Player.Discard })
      lu.assertEquals({ asks, p:getHandcardNum() }, { 1, before + 1 })
    end)
    room:clearHistory(Player.HistoryTurn)
    lu.assertEquals(p:getMaxCards(), p.hp)
  end)
end

function Testziqiao_miaoxian_jin:testShangqingDiscardToVoidDrawsWithoutRaisingLimit()
  T.run(function(room, p, a)
    T.install(p, "jin061")
    room.current, p.phase = p, Player.Discard
    local before, limit = a:getHandcardNum(), p:getMaxCards()
    local card = T.strengthenState(p)
    room:throwCard(card, "game_rule", p)
    lu.assertEquals({ room:getCardArea(card.id), p:getMaxCards() }, { Card.Void, limit })
    T.with(room, "ziqiao__skill_jin061_1", {
      askToChoosePlayers = function() return { a } end,
    }, function() room.logic:trigger(fk.EventPhaseEnd, p, { phase = Player.Discard }) end)
    lu.assertEquals(a:getHandcardNum(), before + 1)
  end)
end

function Testziqiao_miaoxian_jin:testCunsiAcceptsCostRedirectedToVoid()
  T.run(function(room, p, a)
    T.install(p, "jin061")
    T.clear(p)
    p.hp = 2
    T.give(p)
    T.give(p)
    local card = T.strengthenState(p)
    T.with(room, "ziqiao__skill_jin061_2", {
      askToDiscard = function() return { card.id } end,
    }, function() room:damage { from = a, to = p, damage = 1 } end)
    lu.assertEquals({ room:getCardArea(card.id), p:getHandcardNum(), p.hp }, { Card.Void, 2, 2 })
  end)
end

function Testziqiao_miaoxian_jin:testCunsiMustPayAndOnlyOnce()
  T.run(function(room, p, a)
    T.install(p, "jin061")
    T.clear(p)
    p.hp = 3
    for _ = 1, 3 do T.give(p) end
    local asks = 0
    T.with(room, "ziqiao__skill_jin061_2", {
      askToDiscard = function(_, who, params)
        asks = asks + 1
        lu.assertEquals({ params.min_num, params.max_num, params.skip }, { 3, 3, true })
        return { table.unpack(who:getCardIds("h"), 1, 3) }
      end,
    }, function()
      room:damage { from = a, to = p, damage = 1 }
      lu.assertEquals({ asks, p.hp }, { 0, 2 })
      T.give(p)
      T.give(p)
      room:damage { from = a, to = p, damage = 2 }
      lu.assertEquals({ asks, p.hp, p:getHandcardNum() }, { 1, 1, 2 })
      p.hp = 2
      T.give(p)
      room:damage { from = a, to = p, damage = 1 }
      lu.assertEquals({ asks, p.hp, p:getHandcardNum() }, { 1, 1, 3 })
    end)
  end)
end

function Testziqiao_miaoxian_jin:testDujieAndXundao()
  T.run(function(room, p)
    T.install(p, "jin101")
    p.phase = Player.Judge
    local hp = p.hp
    local bolt = T.top(room, { { "ziqiao__slash", Card.Spade, 6 } })
    T.with(room, "ziqiao__skill_jin101_1", {
      askToChoice = function() return "ziqiao-dujie-1" end,
    }, function()
      room.logic:trigger(fk.EventPhaseStart, p, { phase = p.phase })
      lu.assertEquals({ p:getMark("ziqiao_xundao-turn"), p:getMark("ziqiao_dujie-turn"), p.hp }, { 1, 2, hp })
      room.logic:trigger(fk.EventPhaseEnd, p, { phase = p.phase })
    end)
    lu.assertEquals(room:getCardArea(bolt[1]), Card.DiscardPile)
    lu.assertEquals(p.hp, hp - 1)
    room:damage { to = p, damage = 2 }
    lu.assertEquals(p.hp, hp - 1)
    p.phase = Player.Finish
    local ids = T.top(room, {
      { "ziqiao__peach", Card.Heart, 3 }, { "ziqiao__slash", Card.Spade, 7 },
      { "ziqiao__jink", Card.Diamond, 6 }, { "ziqiao__duel", Card.Club, 8 },
    })
    local asks = 0
    T.with(room, "ziqiao__skill_jin101_2", {
      askToSkillInvoke = Util.TrueFunc,
      askToUseRealCard = function(_, who, params)
        asks = asks + 1
        if asks == 1 then
          lu.assertEquals(#params.expand_pile, 4)
          return { from = who, tos = { who }, card = Fk:getCardById(ids[1]), extraUse = true }
        end
        lu.assertEquals(params.expand_pile, { ids[4] })
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = p.phase }) end)
    lu.assertEquals({ asks, p.hp }, { 2, hp })
    for _, id in ipairs(ids) do lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
    room:clearHistory(Player.HistoryTurn)
    lu.assertEquals({ p:getMark("ziqiao_xundao-turn"), p:getMark("ziqiao_dujie-turn") }, { 0, 0 })
  end)
end

function Testziqiao_miaoxian_jin:testDujieThreeJudgesAndNoPlayableXundaoCards()
  T.run(function(room, p)
    T.install(p, "jin101")
    p.phase = Player.Judge
    local hp = p.hp
    local bolts = T.top(room, {
      { "ziqiao__slash", Card.Heart, 9 }, { "ziqiao__slash", Card.Spade, 10 }, { "ziqiao__slash", Card.Club, 6 },
    })
    T.with(room, "ziqiao__skill_jin101_1", {
      askToChoice = function() return "ziqiao-dujie-3" end,
    }, function()
      room.logic:trigger(fk.EventPhaseStart, p, { phase = p.phase })
      room.logic:trigger(fk.EventPhaseEnd, p, { phase = p.phase })
    end)
    for _, id in ipairs(bolts) do lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
    lu.assertEquals({ p.hp, p:getMark("ziqiao_xundao-turn") }, { hp, 3 })
    p.phase = Player.Finish
    local cards = {}
    for _ = 1, 6 do table.insert(cards, { "ziqiao__jink", Card.Heart, 2 }) end
    local ids = T.top(room, cards)
    local asks = 0
    T.with(room, "ziqiao__skill_jin101_2", {
      askToSkillInvoke = Util.TrueFunc,
      askToUseRealCard = function() asks = asks + 1 end,
    }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = p.phase }) end)
    lu.assertEquals(asks, 0)
    for _, id in ipairs(ids) do lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
  end)
end

function Testziqiao_miaoxian_jin:testXundaoRejectsForbiddenSelfSlash()
  T.run(function(room, p)
    T.install(p, "jin101")
    p.phase = Player.Finish
    local hp = p.hp
    local ids = T.top(room, {
      { "ziqiao__slash", Card.Heart, 3 }, { "ziqiao__jink", Card.Heart, 6 }, { "ziqiao__slash", Card.Club, 6 },
    })
    T.with(room, "ziqiao__skill_jin101_2", {
      askToSkillInvoke = Util.TrueFunc,
      askToUseRealCard = function(_, who)
        return { from = who, tos = { who }, card = Fk:getCardById(ids[1]), extraUse = true }
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = p.phase }) end)
    lu.assertEquals(p.hp, hp)
    for _, id in ipairs(ids) do lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
  end)
end

function Testziqiao_miaoxian_jin:testXundaoUsesOneRealCardOfEachType()
  T.run(function(room, p, a)
    T.install(p, "jin101")
    T.clear(p)
    T.clear(a)
    room.current, p.phase = p, Player.Finish
    room:setPlayerMark(p, "ziqiao_xundao-turn", 3)
    local ids = T.top(room, {
      { "ziqiao__slash", Card.Spade, 4 }, { "ziqiao__duel", Card.Club, 5 }, { "ziqiao__crossbow", Card.Club, 1 },
      { "ziqiao__slash", Card.Heart, 7 }, { "ziqiao__duel", Card.Spade, 9 }, { "ziqiao__jink", Card.Heart, 2 },
    })
    local asks, hp = 0, a.hp
    T.with(room, "ziqiao__skill_jin101_2", { askToSkillInvoke = Util.TrueFunc }, function()
      T.with(room, "userealcard_skill", {
        askToUseActiveSkill = function(_, who, params)
          asks = asks + 1
          lu.assertIs(who, p)
          local chosen = ids[asks]
          local pool = params.extra_data.cardIds
          lu.assertTrue(table.contains(pool, chosen))
          lu.assertFalse(table.contains(pool, ids[6]))
          if asks > 1 then lu.assertFalse(table.contains(pool, ids[4])) end
          if asks > 2 then lu.assertFalse(table.contains(pool, ids[5])) end
          return true, { cards = { chosen }, targets = asks == 3 and {} or { a } }
        end,
      }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = p.phase }) end)
    end)
    lu.assertEquals({ asks, a.hp, p:getCardIds("e") }, { 3, hp - 2, { ids[3] } })
    for i, id in ipairs(ids) do
      if i ~= 3 then lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
    end
  end)
end

return { name = "ziqiao_miaoxian_jin" }
