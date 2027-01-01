local T = __dofile("../../../tests/support/miaoxian.lua")
Testziqiao_miaoxian_turn = T.suite()

local skills = { wu = "ziqiao__skill_wu081_2", dream = "ziqiao__skill_wei100_1" }
local factions = { "wu", "wu", "wu", "wei", "shu", "jin", "qun", "han" }

function Testziqiao_miaoxian_turn:testChongxuAllocateBeforeDrawAndRespond()
  T.run(function(room, p, a, b)
    T.install(p, "wu081")
    T.clear(p)
    T.clear(a)
    local times = 0
    T.with(room, "ziqiao__skill_wu081_1", {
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
    local slash, jink = T.give(p), T.give(p, "ziqiao__jink", Card.Heart)
    lu.assertTrue(p:prohibitUse(jink))
    lu.assertFalse(p:prohibitResponse(slash))
    local convert = Fk:cloneCard("ziqiao__slash")
    convert:addSubcard(jink)
    lu.assertTrue(p:prohibitUse(convert))
    T.give(p)
    lu.assertFalse(p:prohibitUse(jink))
  end, factions)
end

function Testziqiao_miaoxian_turn:testHuilingAsksAllAlliesOnlyForUse()
  T.run(function(room, p, a, b)
    T.install(p, "wu081")
    T.clear(p)
    p.hp = 3
    local jink = T.give(p, "ziqiao__jink")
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

function Testziqiao_miaoxian_turn:testHuilingBeforeRealNullificationAndTurnLimit()
  T.run(function(room, p, a, b, user)
    T.install(p, "wu081")
    for _, who in ipairs(room.players) do T.clear(who) end
    room.current, user.phase = user, Player.Play
    p.hp = 3
    local counter = T.give(p, "ziqiao__nullification", Card.Club)
    T.give(p)
    T.give(p)
    local gift = T.give(a)
    T.give(a)
    lu.assertTrue(p:prohibitUse(counter))
    local activations, donations, requests = 0, 0, {}
    local original = room.askToNullification
    function room:askToNullification(players, params)
      if table.contains(players, p) then
        table.insert(requests, { p:getHandcardNum(), donations, p:prohibitUse(counter) })
        FkTest.setNextReplies(p, { FkTest.ReplyCard(counter) })
      end
      return original(self, players, params)
    end
    local function trick()
      local card = T.give(user, "ex_nihilo", Card.Heart)
      room:useCard { from = user, card = card, tos = { user } }
    end
    T.with(room, skills.wu, {
      askToSkillInvoke = function(_, who)
        lu.assertIs(who, p)
        activations = activations + 1
        return true
      end,
      askToCards = function(_, who)
        lu.assertIs(who, a)
        donations = donations + 1
        return { gift.id }
      end,
    }, function()
      trick()
      lu.assertEquals(requests, { { 4, 1, false } })
      lu.assertEquals({ activations, donations, user:getHandcardNum() }, { 1, 1, 0 })
      lu.assertEquals(room:getCardArea(counter.id), Card.DiscardPile)
      lu.assertTrue(table.contains(p:getCardIds("h"), gift.id))
      lu.assertEquals(p:usedSkillTimes(skills.wu, Player.HistoryTurn), 1)
      room.logic:trigger(fk.AskForCardUse, p, { user = p, pattern = "jink" })
      room.current, p.phase = p, Player.Play
      room:handleUseCardReply(p, { card = { skill = skills.wu, subcards = {} }, targets = {} })
      lu.assertEquals({ activations, donations }, { 1, 1 })
    end)
    room.askToNullification = original
  end, factions)
end

function Testziqiao_miaoxian_turn:testHuilingDeclineAndDonationRefusalLeaveChongxuInForce()
  T.run(function(room, p, a, _, user)
    T.install(p, "wu081")
    for _, who in ipairs(room.players) do T.clear(who) end
    room.current, user.phase = user, Player.Play
    p.hp = 3
    local counter = T.give(p, "ziqiao__nullification", Card.Club)
    T.give(p)
    T.give(p)
    T.give(a)
    local asks, gifts = 0, 0
    T.with(room, skills.wu, {
      askToSkillInvoke = function()
        asks = asks + 1
        return asks == 2
      end,
      askToCards = function() gifts = gifts + 1 return {} end,
    }, function()
      for i = 1, 3 do
        room:useCard { from = user, card = T.give(user, "ex_nihilo", Card.Heart), tos = { user } }
        lu.assertTrue(p:prohibitUse(counter))
        lu.assertEquals(p:usedSkillTimes(skills.wu, Player.HistoryTurn), i == 1 and 0 or 1)
      end
    end)
    lu.assertEquals({ asks, gifts, p:getHandcardNum(), user:getHandcardNum() }, { 2, 1, 3, 6 })
  end, factions)
end

function Testziqiao_miaoxian_turn:testHuilingRequiresResponsiveTrickAndAcceptsNewCounter()
  T.run(function(room, p, a, _, user)
    T.install(p, "wu081")
    for _, who in ipairs(room.players) do T.clear(who) end
    room.current, user.phase = user, Player.Play
    p.hp = 3
    for _ = 1, 3 do T.give(p) end
    local counter = T.give(a, "ziqiao__nullification", Card.Club)
    local asks = 0
    T.with(room, skills.wu, {
      askToSkillInvoke = function() asks = asks + 1 return true end,
      askToCards = function()
        FkTest.setNextReplies(p, { FkTest.ReplyCard(counter) })
        return { counter.id }
      end,
    }, function()
      for _, key in ipairs({ "disresponsiveList", "unoffsetableList" }) do
        room:useCard { from = user, card = T.give(user, "ex_nihilo", Card.Heart), tos = { user }, [key] = { p } }
        lu.assertEquals(asks, 0)
      end
      local n = user:getHandcardNum()
      room:useCard { from = user, card = T.give(user, "ex_nihilo", Card.Heart), tos = { user } }
      lu.assertEquals({ asks, user:getHandcardNum(), room:getCardArea(counter.id) }, { 1, n, Card.DiscardPile })
    end)
  end, factions)
end

function Testziqiao_miaoxian_turn:testWumeiOnlyBeforeOwnTurnAndOncePerRound()
  T.run(function(room, other, _, _, p)
    T.install(p, "wei100")
    T.give(other)
    local asks = {}
    T.with(room, skills.dream, {
      askToChoosePlayers = function(_, who, params)
        table.insert(asks, { room.current.id, who.id, table.contains(params.targets, other) })
        return {}
      end,
    }, function()
      local function before(actor)
        room:setCurrent(actor)
        room.logic:trigger(fk.BeforeTurnStart, actor, TurnData:new(actor, "game_rule", {}))
      end
      before(other)
      lu.assertEquals(#asks, 0)
      lu.assertEquals(p:usedSkillTimes(skills.dream, Player.HistoryRound), 0)
      before(p)
      lu.assertEquals(asks, { { p.id, p.id, true } })
      lu.assertEquals(p:usedSkillTimes(skills.dream, Player.HistoryRound), 0)
      p:setSkillUseHistory(skills.dream, 1, Player.HistoryRound)
      before(p)
      lu.assertEquals(#asks, 1)
    end)
  end, factions)
end

function Testziqiao_miaoxian_turn:testWumeiWuActorDiscardsLordsWoodAndUsesItsTargets()
  T.run(function(room, actor, lord, near, p)
    local Sun = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
    T.install(p, "wei100")
    T.install(lord, "em_wu010")
    T.clear(actor)
    local hand = T.give(actor, "ziqiao__snatch", Card.Spade, 3)
    local wood = T.give(lord, "ziqiao__crossbow", Card.Club, 1)
    lord:addToPile(Sun.pile, { wood.id }, true, Sun.source)
    T.give(lord)
    room:setCurrent(p)
    -- 引擎会捕获额外回合内的异常。只在此记录现场，回到测试后再断言。
    local original, candidates, snapshot = room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      local result, triggered = original(self, timing, target, data, ...)
      if timing == fk.TurnStart and target == actor and data.reason == skills.dream then
        snapshot = {
          wood = table.simpleClone(lord:getPile(Sun.pile)), area = room:getCardArea(wood.id),
          kept = table.contains(actor:getCardIds("h"), hand.id), count = actor:getHandcardNum(),
          present = table.map(room:getPresentPlayers(), Util.IdMapper),
        }
        data.phase_table = {}
      end
      return result, triggered
    end
    T.with(room, skills.dream, {
      askToChoosePlayers = function() return { actor } end,
      askToChooseCards = function(_, who, params)
        local groups = params.flag.card_data
        candidates = { who.id, table.simpleClone(groups[1][2]), table.simpleClone(groups[2][2]) }
        return { wood.id }
      end,
    }, function() GameEvent.Turn:create(TurnData:new(p, "game_rule", {})):exec() end)
    room.logic.trigger = original
    lu.assertEquals(candidates, { actor.id, { hand.id }, { wood.id } })
    lu.assertEquals(snapshot, {
      wood = {}, area = Card.DiscardPile, kept = true, count = 3, present = { actor.id },
    })
    lu.assertFalse(lord:isRemoved())
    lu.assertFalse(near:isRemoved())
  end, factions)
end

function Testziqiao_miaoxian_turn:testWumeiImmediateExtraTurnAndHpOnly()
  T.run(function(room, actor, near, far, p)
    T.install(p, "wei100")
    T.clear(actor)
    local cost = T.give(actor, "ziqiao__snatch", Card.Spade, 3)
    T.give(near)
    T.give(far)
    actor.hp, near.hp = 3, 2
    room:setCurrent(p)
    local log, original = {}, room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      local result, triggered = original(self, timing, target, data, ...)
      if timing == fk.TurnStart and target == actor then
        table.insert(log, "extra")
        lu.assertTrue(actor:insideExtraTurn())
        lu.assertFalse(near:isRemoved())
        lu.assertTrue(far:isRemoved())
        lu.assertEquals({ actor:getMark("ziqiao_wumei-turn"), near:getMark("ziqiao_wumei-turn") }, { 3, 2 })
        room:loseHp(actor, 2, "test")
        room:recover { who = near, num = 1, skillName = "test" }
        data.phase_table = {}
      elseif timing == fk.TurnStart and target == p and data.reason == "game_rule" then
        table.insert(log, "ordinary")
        lu.assertFalse(far:isRemoved())
        lu.assertEquals({ actor.hp, near.hp, actor:getMark("ziqiao_wumei-turn") }, { 3, 2, 0 })
      end
      return result, triggered
    end
    T.with(room, skills.dream, {
      askToChoosePlayers = function() return { actor } end,
      askToDiscard = function() return { cost.id } end,
    }, function()
      GameEvent.Turn:create(TurnData:new(p, "game_rule", {})):exec()
    end)
    room.logic.trigger = original
    lu.assertEquals(log, { "extra", "ordinary" })
    lu.assertEquals(p:usedSkillTimes(skills.dream, Player.HistoryRound), 1)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
    lu.assertEquals({ actor.hp, near.hp }, { 3, 2 })
  end, factions)
end

function Testziqiao_miaoxian_turn:testHuilingSharesTurnLimitAcrossPlayAndRequest()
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

function Testziqiao_miaoxian_turn:testWumeiPassiveCardOnlySelfAndLowerMaxHp()
  T.run(function(room, _, _, _, p)
    T.install(p, "wei100")
    T.clear(p)
    p.hp, p.maxHp = 3, 3
    local cost = T.give(p, "ziqiao__jink", Card.Heart, 3)
    room:setCurrent(p)
    local changed = require("packages.hegemony.util").PlayerRemoved
    local removed, returned = {}, {}
    local seen, original = 0, room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      if timing == changed then
        local out = target:isRemoved()
        table.insert(out and removed or returned, target.seat)
        lu.assertEquals(#room:getPresentPlayers(), out and 1 or #room.players)
      end
      local result, triggered = original(self, timing, target, data, ...)
      if timing == fk.TurnStart and target == p and data.reason == skills.dream then
        seen = seen + 1
        lu.assertEquals(#room:getPresentPlayers(), 1)
        lu.assertFalse(p:isRemoved())
        room:changeMaxHp(p, -1)
        room:loseHp(p, 1, "test")
        lu.assertEquals({ p.hp, p:getMark("ziqiao_wumei-turn") }, { 1, 3 })
        data.phase_table = {}
      elseif timing == fk.TurnStart and target == p and data.reason == "game_rule" then
        seen = seen + 1
        lu.assertEquals(#room:getPresentPlayers(), #room.players)
        lu.assertEquals({ p.hp, p.maxHp, p:getMark("ziqiao_wumei-turn") }, { 2, 2, 0 })
      end
      return result, triggered
    end
    T.with(room, skills.dream, {
      askToChoosePlayers = function() return { p } end,
      askToDiscard = function() return { cost.id } end,
    }, function()
      GameEvent.Turn:create(TurnData:new(p, "game_rule", {})):exec()
    end)
    room.logic.trigger = original
    -- 四号位执行额外回合，移出、移回均从五号位开始，跨过八号位再到一号位。
    lu.assertEquals(removed, { 5, 6, 7, 8, 1, 2, 3 })
    lu.assertEquals(returned, removed)
    lu.assertEquals(seen, 2)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end, factions)
end

return { name = "ziqiao_miaoxian_turn" }
