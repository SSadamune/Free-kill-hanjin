local T = __dofile("../../../tests/support/miaoxian.lua")
Testqiao_miaoxian_han = T.suite()

local Slash = require "packages.qiao.pkg.qiao_mode.rules.slash_use_timing"
local han = { "han", "han", "han", "wei", "wei", "shu", "wu", "jin" }

function Testqiao_miaoxian_han:testWangqiOnlyBigOffTurnDraw()
  T.run(function(room, p, a, b, c)
    T.install(p, "han059")
    room.current = a
    local before = p:getHandcardNum()
    T.with(room, "qiao__skill_han059_1", { askToSkillInvoke = Util.TrueFunc }, function()
      a:drawCards(1, "test")
      c:drawCards(1, "test")
      T.give(b)
      lu.assertEquals(p:getHandcardNum(), before)
      b:drawCards(2, "test")
      b:drawCards(1, "test")
      lu.assertEquals(p:getHandcardNum(), before + 1)
    end)
  end, han)
end

function Testqiao_miaoxian_han:testFenyeSmallKingdomsAndNestedDying()
  T.run(function(room, p, a, _, dying, friend, lone)
    T.install(p, "han059")
    local pick, accept, offers = lone, false, 0
    local outer, inner = { who = dying }, { who = dying }
    T.with(room, "qiao__skill_han059_2", {
      askToChoosePlayers = function(_, _, params)
        lu.assertFalse(table.contains(params.targets, a))
        lu.assertFalse(table.contains(params.targets, dying))
        lu.assertTrue(table.contains(params.targets, lone))
        lu.assertTrue(table.contains(params.targets, friend))
        return { pick }
      end,
      askToSkillInvoke = function(_, who)
        lu.assertEquals(who.id, lone.id)
        offers = offers + 1
        return accept
      end,
    }, function()
      local n = lone:getHandcardNum()
      room.logic:trigger(fk.EnterDying, dying, outer)
      lu.assertEquals({ lone:getHandcardNum(), offers }, { n + 1, 0 })
      room.logic:trigger(fk.EnterDying, dying, inner)
      room.logic:trigger(fk.AfterDying, dying, inner)
      lu.assertEquals({ offers, lone.kingdom }, { 1, "shu" })
      lu.assertTrue(p:hasSkill("qiao__skill_han059_2"))
      accept = true
      room.logic:trigger(fk.AfterDying, dying, outer)
      lu.assertEquals({ offers, lone.kingdom, lone.tag.qiao_departed_kingdom }, { 2, "wild", "shu" })
      pick = friend
      room.logic:trigger(fk.EnterDying, dying, inner)
      room.logic:trigger(fk.AfterDying, dying, inner)
      lu.assertFalse(p:hasSkill("qiao__skill_han059_2"))
      room:clearHistory(Player.HistoryTurn)
      lu.assertTrue(p:hasSkill("qiao__skill_han059_2"))
    end)
  end, han)
end

function Testqiao_miaoxian_han:testZhengyiDoesNotInventTurnHistory()
  T.run(function(room, p, a)
    T.install(p, "han061")
    T.clear(a)
    room.current, a.phase = a, Player.Play
    local choice = "qiao-zhengyi-consume"
    for _ = 1, a.maxHp do T.give(a) end
    T.with(room, "qiao__skill_han061_1", {
      askToChoice = function() return choice end,
    }, function()
      local function finish()
        room.logic:trigger(fk.CardUseFinished, a, { from = a, card = Fk:cloneCard("qiao__crossbow"), tos = { a } })
      end
      finish()
      lu.assertEquals({ Slash.remainingUses(a, Player.HistoryPhase) }, { 0, 1, 1 })
      lu.assertEquals(a:usedCardTimes("slash", Player.HistoryTurn), 0)
      choice = "qiao-zhengyi-reset"
      finish()
      lu.assertEquals(a:usedCardTimes("slash", Player.HistoryPhase), 1)
      room:clearHistory(Player.HistoryTurn)
      finish()
      lu.assertEquals(a:usedCardTimes("slash", Player.HistoryPhase), 0)
    end)
  end, han)
end

local function daofa(room, p, a, id)
  room:handleUseCardReply(p, {
    card = { skill = "qiao__skill_han061_2", subcards = { id } }, targets = { a.id },
  })
end

function Testqiao_miaoxian_han:testDaofaFireDiscard()
  T.run(function(room, p, a)
    T.install(p, "han061")
    room.current, p.phase = p, Player.Play
    T.clear(p)
    T.clear(a)
    local show, cost = T.give(a), T.give(p)
    local mat = T.give(p, "qiao__jink", Card.Diamond)
    T.with(room, "fire_attack_skill", {
      askToCards = function() return { show.id } end,
      askToDiscard = function(_, who, params)
        room:throwCard(cost, params.skill_name, who)
        return { cost.id }
      end,
    }, function() daofa(room, p, a, mat.id) end)
    lu.assertEquals(p:getHandcardNum(), 2)
    lu.assertEquals(p:usedSkillTimes("qiao__skill_han061_2", Player.HistoryPhase), 1)
  end, han)
end

function Testqiao_miaoxian_han:testDaofaDrowningBothChoices()
  T.run(function(room, p, a)
    T.install(p, "han061")
    room.current, p.phase = p, Player.Play
    T.clear(p)
    T.clear(a)
    local equip = T.give(a, "qiao__crossbow", Card.Club, 1)
    room:moveCardIntoEquip(a, equip.id, "test", true)
    local choice = "qiao__drowning_damage"
    T.with(room, "qiao__drowning", {
      askToChoice = function() return choice end,
    }, function()
      daofa(room, p, a, T.give(p, "qiao__slash", Card.Club).id)
      lu.assertEquals(p:getHandcardNum(), 0)
      lu.assertEquals(room:getCardArea(equip.id), Card.PlayerEquip)
      room:clearHistory(Player.HistoryPhase)
      choice = "qiao__drowning_throw"
      daofa(room, p, a, T.give(p, "qiao__slash", Card.Club).id)
      lu.assertEquals(room:getCardArea(equip.id), Card.DiscardPile)
      lu.assertEquals(p:getHandcardNum(), 2)
    end)
  end, han)
end

function Testqiao_miaoxian_han:testZhengyiConsumesAllRemainingSlashes()
  T.run(function(room, p, a)
    T.install(p, "han061")
    T.clear(a)
    room.current, a.phase = a, Player.Play
    for _ = 1, a.maxHp do T.give(a) end
    room:setPlayerMark(a, (MarkEnum.SlashResidue or "__slash_residue") .. "-turn", 2)
    a:addCardUseHistory("slash", 1)
    lu.assertEquals({ Slash.remainingUses(a, Player.HistoryPhase) }, { 2, 3, 1 })
    T.with(room, "qiao__skill_han061_1", {
      askToChoice = function() return "qiao-zhengyi-consume" end,
    }, function()
      local blade = T.give(a, "qiao__blade")
      T.play(room, a, blade, { a })
    end)
    lu.assertEquals({ Slash.remainingUses(a, Player.HistoryPhase) }, { 0, 3, 3 })
    lu.assertEquals(a:usedCardTimes("slash", Player.HistoryTurn), 1)
  end, han)
end

function Testqiao_miaoxian_han:testDaofaHandlyMaterialAndOncePerPhase()
  local client = __dofile("../../../tests/support/client_room.lua")
  T.run(function(room, p, a)
    T.install(p, "han061")
    room.current, p.phase = p, Player.Play
    T.clear(p)
    T.clear(a)
    T.give(a)
    local ox = T.give(p, "qiao__wooden_ox")
    room:moveCardIntoEquip(p, ox.id, "test", true)
    local one, two = T.give(p, "qiao__jink", Card.Diamond), T.give(p, "qiao__jink", Card.Diamond)
    p:addToPile("$sa_carriage", one.id, false, "qiao__wooden_ox_skill")
    client.run(room, function(players)
      local handler = require("ltk.core.request_type.play_card"):new(players[1])
      handler:setup()
      handler:selectSkill("qiao__skill_han061_2", { selected = true })
      lu.assertTrue(handler:cardValidity(one.id))
      handler:selectCard(one.id, { selected = true })
      lu.assertTrue(handler:targetValidity(a.id))
      handler:_finish()
    end)
    daofa(room, p, a, one.id)
    lu.assertEquals(room:getCardArea(one.id), Card.DiscardPile)
    daofa(room, p, a, two.id)
    lu.assertEquals(room:getCardArea(two.id), Card.PlayerHand)
    lu.assertEquals(p:usedSkillTimes("qiao__skill_han061_2", Player.HistoryPhase), 1)
  end, han)
end

return { name = "qiao_miaoxian_han" }
