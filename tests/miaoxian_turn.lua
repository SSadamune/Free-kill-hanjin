local T = __dofile("../../../tests/support/miaoxian.lua")
Testqiao_miaoxian_turn = T.suite()

local skills = { wu = "qiao__skill_wu081_2", dream = "qiao__skill_wei100_1" }
local factions = { "wu", "wu", "wu", "wei", "shu", "jin", "qun", "han" }

function Testqiao_miaoxian_turn:testChongxuAllocateBeforeDrawAndRespond()
  T.run(function(room, p, a, b)
    T.install(p, "wu081")
    T.clear(p)
    T.clear(a)
    local times = 0
    T.with(room, "qiao__skill_wu081_1", {
      askToChoosePlayers = function(_, _, params)
        times = times + 1
        lu.assertEquals(#params.targets, 3)
        lu.assertEquals(p:getHandcardNum() + a:getHandcardNum(), 0)
        return { times == 1 and p or a }
      end,
    }, function()
      for _ = 1, 2 do
        room.logic:trigger(fk.GeneralShown, p, { m = p.general })
        room.logic:trigger(fk.GeneralRevealed, p, { m = p.general })
      end
    end)
    lu.assertEquals({ times, p:getHandcardNum(), a:getHandcardNum() }, { 4, 1, 3 })
    lu.assertEquals(p:getMaxCards(), p.hp + 4)
    p.hp = 3
    local slash, jink = T.give(p), T.give(p, "qiao__jink", Card.Heart)
    lu.assertTrue(p:prohibitUse(jink))
    lu.assertFalse(p:prohibitResponse(slash))
    local convert = Fk:cloneCard("qiao__slash")
    convert:addSubcard(jink)
    lu.assertTrue(p:prohibitUse(convert))
    T.give(p)
    lu.assertFalse(p:prohibitUse(jink))
  end, factions)
end

function Testqiao_miaoxian_turn:testHuilingAsksAllAlliesOnlyForUse()
  T.run(function(room, p, a, b)
    T.install(p, "wu081")
    T.clear(p)
    p.hp = 3
    local jink = T.give(p, "qiao__jink")
    T.give(p)
    local gifts = { [a] = T.give(a).id, [b] = T.give(b).id }
    local asks = {}
    T.with(room, skills.wu, {
      askToSkillInvoke = Util.TrueFunc,
      askToCards = function(_, who)
        asks[who] = (asks[who] or 0) + 1
        return { gifts[who] }
      end,
    }, function()
      room.logic:trigger(fk.AskForCardResponse, p, { user = p, pattern = "slash" })
      lu.assertEquals(next(asks), nil)
      lu.assertTrue(p:prohibitUse(jink))
      room.logic:trigger(fk.AskForCardUse, p, { user = p, pattern = "jink" })
      room.logic:trigger(fk.AskForCardUse, p, { user = p, pattern = "jink" })
      lu.assertEquals({ asks[a], asks[b], p:getHandcardNum() }, { 1, 1, 4 })
      lu.assertFalse(p:prohibitUse(jink))
    end)
  end, factions)
end

function Testqiao_miaoxian_turn:testWumeiImmediateExtraTurnAndHpOnly()
  T.run(function(room, actor, near, far, p, ordinary)
    T.install(p, "wei100")
    T.clear(actor)
    local cost = T.give(actor, "qiao__snatch", Card.Spade, 3)
    T.give(near)
    T.give(far)
    actor.hp, near.hp = 3, 2
    room:setCurrent(ordinary)
    local log, original = {}, room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      local result, triggered = original(self, timing, target, data, ...)
      if timing == fk.TurnStart and target == actor then
        table.insert(log, "extra")
        lu.assertTrue(actor:insideExtraTurn())
        lu.assertFalse(near:isRemoved())
        lu.assertTrue(far:isRemoved())
        lu.assertEquals({ actor:getMark("qiao_wumei-turn"), near:getMark("qiao_wumei-turn") }, { 3, 2 })
        room:loseHp(actor, 2, "test")
        room:recover { who = near, num = 1, skillName = "test" }
        data.phase_table = {}
      elseif timing == fk.TurnStart and target == ordinary then
        table.insert(log, "ordinary")
        lu.assertFalse(far:isRemoved())
        lu.assertEquals({ actor.hp, near.hp, actor:getMark("qiao_wumei-turn") }, { 3, 2, 0 })
      end
      return result, triggered
    end
    T.with(room, skills.dream, {
      askToChoosePlayers = function() return { actor } end,
      askToDiscard = function() return { cost.id } end,
    }, function()
      GameEvent.Turn:create(TurnData:new(ordinary, "game_rule", {})):exec()
    end)
    room.logic.trigger = original
    lu.assertEquals(log, { "extra", "ordinary" })
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
    lu.assertEquals({ actor.hp, near.hp }, { 3, 2 })
  end, factions)
end

function Testqiao_miaoxian_turn:testHuilingSharesTurnLimitAcrossPlayAndRequest()
  T.run(function(room, p, a, b)
    T.install(p, "wu081")
    room.current, p.phase = p, Player.Play
    T.clear(p)
    T.clear(a)
    T.clear(b)
    local gifts = { T.give(a), T.give(a), T.give(a) }
    local count = 0
    local function play()
      room:handleUseCardReply(p, { card = { skill = skills.wu, subcards = {} }, targets = {} })
    end
    local function needJink()
      room.logic:trigger(fk.AskForCardUse, p, { user = p, pattern = "jink" })
    end
    T.with(room, skills.wu, {
      askToSkillInvoke = Util.TrueFunc,
      askToCards = function(_, who)
        lu.assertIs(who, a)
        count = count + 1
        return { gifts[count].id }
      end,
    }, function()
      needJink()
      play()
      lu.assertEquals({ count, p:getHandcardNum() }, { 1, 1 })
      room:clearHistory(Player.HistoryTurn)
      play()
      needJink()
      play()
      lu.assertEquals({ count, p:getHandcardNum() }, { 2, 2 })
    end)
  end, factions)
end

function Testqiao_miaoxian_turn:testWumeiPassiveCardOnlySelfAndLowerMaxHp()
  T.run(function(room, ordinary, _, _, p)
    T.install(p, "wei100")
    T.clear(p)
    p.hp, p.maxHp = 3, 3
    local cost = T.give(p, "qiao__jink", Card.Heart, 3)
    room:setCurrent(ordinary)
    local seen, original = 0, room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      local result, triggered = original(self, timing, target, data, ...)
      if timing == fk.TurnStart and target == p then
        seen = seen + 1
        lu.assertEquals(#room:getPresentPlayers(), 1)
        lu.assertFalse(p:isRemoved())
        room:changeMaxHp(p, -1)
        room:loseHp(p, 1, "test")
        lu.assertEquals({ p.hp, p:getMark("qiao_wumei-turn") }, { 1, 3 })
        data.phase_table = {}
      elseif timing == fk.TurnStart and target == ordinary then
        seen = seen + 1
        lu.assertEquals(#room:getPresentPlayers(), #room.players)
        lu.assertEquals({ p.hp, p.maxHp, p:getMark("qiao_wumei-turn") }, { 2, 2, 0 })
      end
      return result, triggered
    end
    T.with(room, skills.dream, {
      askToChoosePlayers = function() return { p } end,
      askToDiscard = function() return { cost.id } end,
    }, function()
      GameEvent.Turn:create(TurnData:new(ordinary, "game_rule", {})):exec()
    end)
    room.logic.trigger = original
    lu.assertEquals(seen, 2)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end, factions)
end

return { name = "qiao_miaoxian_turn" }
