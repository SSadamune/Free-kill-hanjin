local T = __dofile("../../../tests/support/miaoxian.lua")
Testziqiao_miaoxian_dianhua_extra = T.suite()

local D = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.dianhua"
local f = { "qun", "qun", "wei", "shu", "wu", "han", "jin", "wei" }
local function put(p, name, suit)
  local c = p.room:printCard("ziqiao__" .. name, suit or Card.Spade, 2)
  p.room:moveCardTo(c, Card.PlayerEquip, p, fk.ReasonPut, "test", nil, true)
  return c.id
end
local function fu(p, suit)
  local c = p.room:printCard("ziqiao__slash", suit or Card.Club, 8)
  p:addToPile(D.pile, c.id, true, "ziqiao__skill_qun073_1")
  return c.id
end

local function play(room, who)
  room:handleUseCardReply(who, { card = { skill = D.attached, subcards = {} }, targets = {} })
end

local function prepare(room, p, a, b)
  T.install(p, "qun073")
  T.clear(a)
  T.clear(b)
  room.current, a.phase = a, Player.Play
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowSpearAndFanConsumeNormalSlash()
  T.run(function(room, p, a, b, c)
    prepare(room, p, a, b)
    local one, two = T.give(a).id, T.give(a).id
    local fire = T.give(a, "ziqiao__fire__slash", Card.Heart).id
    local spear, fan = put(b, "spear"), put(c, "five_elements_fan", Card.Diamond)
    local black, red = fu(p), fu(p, Card.Heart)
    local asks, hp = 0, b.hp
    T.with(room, D.name, {
      askToPoxi = function(_, who, params)
        lu.assertIs(who, a)
        asks = asks + 1
        if asks == 1 then
          lu.assertTrue(table.contains(params.data[1][2], fan))
          return { spear, one, two }
        end
        return { fan, fire }
      end,
    }, function()
      T.with(room, "virtual_viewas", {
        askToUseActiveSkill = function(_, who, params)
          lu.assertFalse(params.extra_data.bypass_times)
          lu.assertFalse(params.extra_data.extraUse)
          if asks == 2 then
            lu.assertEquals(params.extra_data.choices, { "ziqiao__thunder__slash", "ziqiao__ice__slash" })
          end
          return true, { cards = {}, targets = { b }, interaction = "ziqiao__thunder__slash" }
        end,
      }, function()
        play(room, a)
        lu.assertEquals({ asks, b.hp, a:usedCardTimes("slash", Player.HistoryPhase) }, { 1, hp - 1, 1 })
        lu.assertEquals({ room:getCardArea(black), p:getPile(D.pile) }, { Card.DiscardPile, { red } })
        play(room, a)
        lu.assertEquals({ asks, b.hp }, { 1, hp - 1 })
        room:clearHistory(Player.HistoryPhase)
        play(room, a)
        lu.assertEquals({ asks, b.hp, a:usedCardTimes("slash", Player.HistoryPhase) }, { 2, hp - 2, 1 })
      end)
    end)
    lu.assertEquals({ a:getHandcardNum(), room:getCardArea(red) }, { 0, Card.DiscardPile })
    lu.assertEquals({ room:getCardArea(spear), room:getCardArea(fan) }, { Card.PlayerEquip, Card.PlayerEquip })
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowPearlWithFactionTrickMarker()
  T.run(function(room, p, a, b)
    prepare(room, p, a, b)
    local card = T.strengthenState(p)
    room:moveCardTo(card, Card.Processing, nil, fk.ReasonUse, "test", nil, true, p)
    T.with(room, "ziqiao__skill_qun073_1", { askToSkillInvoke = Util.TrueFunc }, function()
      room.logic:trigger(fk.CardUseFinished, p, { from = p, card = card, tos = { p } })
    end)
    lu.assertEquals(p:getPile(D.pile), { card.id })
    local pearl = put(b, "luminous_pearl", Card.Diamond)
    local material, skill = T.give(a).id, "ziqiao__luminous_pearl_skill"
    T.with(room, D.name, { askToPoxi = function() return { pearl } end }, function()
      T.with(room, skill, {
        askToUseActiveSkill = function() return true, { cards = { material }, targets = {} } end,
      }, function() play(room, a) end)
    end)
    lu.assertEquals(p:getPile(D.pile), {})
    lu.assertEquals({ room:getCardArea(card.id), room:getCardArea(material) }, { Card.Void, Card.DiscardPile })
    lu.assertEquals({ a:usedSkillTimes(skill, Player.HistoryPhase), a:getHandcardNum() }, { 1, 1 })
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowPearlChecksCostsAndPhaseLimit()
  T.run(function(room, p, a, b)
    prepare(room, p, a, b)
    local one, two, foreign = T.give(a).id, T.give(a).id, T.give(b).id
    local pearl = put(b, "luminous_pearl")
    local paid, left = fu(p), fu(p, Card.Spade)
    local asks = 0
    T.with(room, D.name, {
      askToChooseCardsAndChoice = function() return { paid }, "OK" end,
      askToPoxi = function(_, who, params)
        lu.assertIs(who, a)
        lu.assertEquals(params.data[1][2], { pearl })
        return { pearl }
      end,
    }, function()
      T.with(room, "ziqiao__luminous_pearl_skill", {
        askToUseActiveSkill = function(_, who, params)
          asks = asks + 1
          lu.assertTrue(params.skip)
          local attempts = { { foreign }, { one, one }, { one, two } }
          return true, { cards = attempts[asks], targets = {} }
        end,
      }, function()
        play(room, a)
        play(room, a)
        lu.assertEquals({ p:getPile(D.pile), a:getCardIds("h") }, { { paid, left }, { one, two } })
        play(room, a)
        play(room, a)
      end)
    end)
    lu.assertEquals({ asks, p:getPile(D.pile), a:getHandcardNum() }, { 3, { left }, 2 })
    for _, id in ipairs({ one, two, paid }) do lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
    lu.assertEquals(a:usedSkillTimes("ziqiao__luminous_pearl_skill", Player.HistoryPhase), 1)
    lu.assertEquals({ room:getCardArea(pearl), room:getCardArea(foreign) }, { Card.PlayerEquip, Card.PlayerHand })
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowCupOnlyDrinksOnceAfterRealResponse()
  T.run(function(room, p, a, b)
    prepare(room, p, a, b)
    T.clear(p)
    local cup, paid, left = put(b, "xuehai_mowangzun"), fu(p), fu(p, Card.Spade)
    local spade, outsider = T.give(p), T.give(b)
    local prompts = 0
    T.with(room, D.name, {
      askToChooseCardsAndChoice = function() return { paid }, "OK" end,
      askToPoxi = function(_, who, params)
        prompts = prompts + 1
        lu.assertEquals(prompts, 1)
        lu.assertIs(who, a)
        lu.assertEquals(params.data[1][2], { cup })
        return { cup }
      end,
    }, function()
      FkTest.setNextReplies(p, { FkTest.ReplyCard(spade) })
      FkTest.setNextReplies(b, { FkTest.ReplyCard(outsider) })
      play(room, a)
      lu.assertEquals({ a.drank, a:usedCardTimes("analeptic", Player.HistoryTurn) }, { 1, 1 })
      play(room, a)
    end)
    lu.assertEquals({ prompts, a.drank, p:getPile(D.pile) }, { 1, 1, { left } })
    lu.assertEquals({ room:getCardArea(spade.id), room:getCardArea(outsider.id), room:getCardArea(cup) },
      { Card.DiscardPile, Card.PlayerHand, Card.PlayerEquip })
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowJadeSealPaysForDrawAndPlaySeparately()
  T.run(function(room, p, a, b)
    prepare(room, p, a, b)
    local seal = put(p, "jade_seal")
    local paid, left = fu(p), fu(p, Card.Spade)
    T.give(b)
    local prompts, targets, uses = 0, 0, 0
    local trigger = room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      if timing == fk.CardUsing and target == a and data.card.trueName == "known_both" then
        uses = uses + 1
        lu.assertEquals(table.map(data.tos, Util.IdMapper), { b.id })
      end
      return trigger(self, timing, target, data, ...)
    end
    T.with(room, D.name, {
      askToChooseCardsAndChoice = function() return { paid }, "OK" end,
      askToPoxi = function(_, who, params)
        prompts = prompts + 1
        lu.assertTrue(prompts <= 2)
        lu.assertEquals(who.id, a.id)
        lu.assertEquals(params.data[1][2], { seal })
        return { seal }
      end,
    }, function()
      T.with(room, "ziqiao__jade_seal_skill", {
        askToChoosePlayers = function(_, who, params)
          targets = targets + 1
          lu.assertIs(who, a)
          lu.assertTrue(table.contains(params.targets, b))
          return { b }
        end,
      }, function()
        local draw = { n = 2 }
        a.phase = Player.Draw
        room.logic:trigger(fk.DrawNCards, a, draw)
        lu.assertEquals({ prompts, draw.n, p:getPile(D.pile) }, { 1, 3, { left } })
        a.phase = Player.Play
        FkTest.setNextReplies(a, { "known_both_hand", { cards = {}, choice = "OK" } })
        room.logic:trigger(fk.EventPhaseStart, a, { phase = Player.Play })
      end)
    end)
    room.logic.trigger = trigger
    lu.assertEquals({ prompts, targets, uses, p:getPile(D.pile) }, { 2, 1, 1, {} })
    lu.assertEquals(room:getCardArea(seal), Card.PlayerEquip)
    lu.assertFalse(a:hasSkill("ziqiao__jade_seal_skill"))
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowAxeRequiresBothOwnedCardsAndARealJink()
  T.run(function(room, p, a, b, c)
    prepare(room, p, a, b)
    local axe, mark, hp = put(c, "axe"), fu(p), b.hp
    local one, two, foreign = T.give(a).id, T.give(a).id, T.give(c).id
    local asks, costs = 0, 0
    T.with(room, D.name, {
      askToPoxi = function(_, who, params)
        asks = asks + 1
        lu.assertIs(who, a)
        lu.assertEquals(params.data[1][2], { axe })
        return { axe }
      end,
    }, function()
      T.with(room, "ziqiao__axe_skill", {
        askToDiscard = function(_, who, params)
          costs = costs + 1
          lu.assertIs(who, a)
          lu.assertTrue(params.skip)
          return { one, costs == 1 and foreign or two }
        end,
      }, function()
        local function dodged()
          local jink = T.give(b, "ziqiao__jink", Card.Heart)
          FkTest.setNextReplies(b, { FkTest.ReplyCard(jink) })
          room:useCard { from = a, card = T.give(a), tos = { b }, extraUse = true }
          lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
        end
        dodged()
        lu.assertEquals({ b.hp, p:getPile(D.pile), a:getCardIds("h") }, { hp, { mark }, { one, two } })
        dodged()
      end)
    end)
    lu.assertEquals({ asks, costs, b.hp }, { 2, 2, hp - 1 })
    for _, id in ipairs({ one, two, mark }) do lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
    lu.assertEquals({ room:getCardArea(axe), room:getCardArea(foreign) }, { Card.PlayerEquip, Card.PlayerHand })
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowSpearRejectsTooManyTargetsBeforePaying()
  T.run(function(room, p, a, b)
    prepare(room, p, a, b)
    T.clear(p)
    local spear, mark = put(b, "spear"), fu(p)
    local one, two = T.give(a).id, T.give(a).id
    local ph, bh, prompts = p.hp, b.hp, 0
    T.with(room, D.name, {
      askToPoxi = function() return { spear, one, two } end,
    }, function()
      T.with(room, "virtual_viewas", {
        askToUseActiveSkill = function()
          prompts = prompts + 1
          return true, { cards = {}, targets = { p, b } }
        end,
      }, function() play(room, a) end)
    end)
    lu.assertEquals(prompts, 1)
    lu.assertEquals({ p:getPile(D.pile), a:getCardIds("h") }, { { mark }, { one, two } })
    lu.assertEquals({ p.hp, b.hp, a:usedCardTimes("slash", Player.HistoryPhase) }, { ph, bh, 0 })
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowSpearRechecksMaterialAfterSelectingTargets()
  T.run(function(room, p, a, b)
    prepare(room, p, a, b)
    local spear, mark, hp = put(b, "spear"), fu(p), b.hp
    local one, two = T.give(a).id, T.give(a).id
    T.with(room, D.name, {
      askToPoxi = function() return { spear, one, two } end,
    }, function()
      T.with(room, "virtual_viewas", {
        askToUseActiveSkill = function()
          room:obtainCard(b, one, true, fk.ReasonJustMove)
          return true, { cards = {}, targets = { b } }
        end,
      }, function() play(room, a) end)
    end)
    lu.assertEquals({ b.hp, p:getPile(D.pile), a:getCardIds("h"), b:getCardIds("h") },
      { hp, { mark }, { two }, { one } })
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowSpearDoesNotSpendWhenChosenPaymentHasLeft()
  T.run(function(room, p, a, b)
    prepare(room, p, a, b)
    local spear, mark, hp = put(b, "spear"), fu(p), b.hp
    local one, two = T.give(a).id, T.give(a).id
    T.with(room, D.name, {
      askToPoxi = function() return { spear, one, two } end,
    }, function()
      T.with(room, "virtual_viewas", {
        askToUseActiveSkill = function()
          room:obtainCard(b, mark, true, fk.ReasonJustMove)
          return true, { cards = {}, targets = { b } }
        end,
      }, function() play(room, a) end)
    end)
    lu.assertEquals({ b.hp, a:getCardIds("h"), b:getCardIds("h") }, { hp, { one, two }, { mark } })
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowQinggangIgnoresVineOnlyForThatAttack()
  T.run(function(room, p, a, b, c)
    prepare(room, p, a, b)
    put(b, "vine", Card.Club)
    local sword, payment = put(c, "qinggang_sword"), fu(p)
    local hp, count = b.hp, 0
    T.with(room, D.name, {
      askToPoxi = function(_, who, params)
        lu.assertIs(who, a)
        lu.assertEquals(params.data[1][2], { sword })
        count = count + 1
        return { sword }
      end,
    }, function()
      for _ = 1, 2 do
        room:useCard { from = a, card = T.give(a), tos = { b }, extraUse = true }
        lu.assertEquals(b.hp, hp - 1)
        lu.assertEquals(b:getMark(MarkEnum.MarkArmorNullified), 0)
      end
    end)
    lu.assertEquals(count, 1)
    lu.assertEquals(room:getCardArea(payment), Card.DiscardPile)
    lu.assertTrue(table.contains(c:getCardIds("e"), sword))
  end, f)
end

function Testziqiao_miaoxian_dianhua_extra:testBorrowNiohOnlyWhenBlackSlashWouldTakeEffect()
  T.run(function(room, p, a, b, c)
    prepare(room, p, a, b)
    room.current = b
    local shield, payment = put(c, "nioh_shield", Card.Club), fu(p)
    local hp, count = a.hp, 0
    T.with(room, D.name, {
      askToPoxi = function(_, who, params)
        lu.assertIs(who, a)
        lu.assertEquals(params.data[1][2], { shield })
        count = count + 1
        return { shield }
      end,
    }, function()
      room:useCard { from = b, card = T.give(b, "ziqiao__slash", Card.Heart), tos = { a }, extraUse = true }
      lu.assertEquals(count, 0)
      lu.assertEquals(a.hp, hp - 1)
      room:useCard { from = b, card = T.give(b), tos = { a }, extraUse = true }
    end)
    lu.assertEquals(count, 1)
    lu.assertEquals(a.hp, hp - 1)
    lu.assertEquals(room:getCardArea(payment), Card.DiscardPile)
    lu.assertTrue(table.contains(c:getCardIds("e"), shield))
  end, f)
end

return { name = "ziqiao_miaoxian_dianhua_extra" }
