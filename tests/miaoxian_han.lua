local T = __dofile("../../../tests/support/miaoxian.lua")
Testziqiao_miaoxian_han = T.suite()

local Slash = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local han = { "han", "han", "han", "wei", "wei", "shu", "wu", "jin" }

function Testziqiao_miaoxian_han:testWangqiOnlyBigOffTurnDraw()
  T.run(function(room, p, a, b, c)
    T.install(p, "han059")
    room.current = a
    local before = p:getHandcardNum()
    T.with(room, "ziqiao__skill_han059_1", { askToSkillInvoke = Util.TrueFunc }, function()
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

function Testziqiao_miaoxian_han:testFenyeSmallKingdomsAndNestedDying()
  T.run(function(room, p, a, _, dying, friend, lone)
    T.install(p, "han059")
    local pick, accept, offers = lone, false, 0
    local outer, inner = { who = dying }, { who = dying }
    T.with(room, "ziqiao__skill_han059_2", {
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
      lu.assertTrue(p:hasSkill("ziqiao__skill_han059_2"))
      accept = true
      local marks = lone:getMark("@!!wild")
      room.logic:trigger(fk.AfterDying, dying, outer)
      lu.assertEquals(lone:getMark("@!!wild"), marks)
      lu.assertEquals({ offers, lone.kingdom, lone.tag.ziqiao_departed_kingdom }, { 2, "wild", "shu" })
      pick = friend
      room.logic:trigger(fk.EnterDying, dying, inner)
      room.logic:trigger(fk.AfterDying, dying, inner)
      lu.assertFalse(p:hasSkill("ziqiao__skill_han059_2"))
      room:clearHistory(Player.HistoryTurn)
      lu.assertTrue(p:hasSkill("ziqiao__skill_han059_2"))
    end)
  end, han)
end

function Testziqiao_miaoxian_han:testFenyeLoneProtectedCharactersDrawWithoutLosingSkill()
  T.run(function(room, p, _, _, dying, _, lone)
    T.install(p, "han059")
    T.install(lone, "em_shu001")
    local name, prompts = "ziqiao__skill_han059_2", 0
    local function check()
      local before, data = lone:getHandcardNum(), { who = dying }
      room.logic:trigger(fk.EnterDying, dying, data)
      room.logic:trigger(fk.AfterDying, dying, data)
      lu.assertEquals({ lone:getHandcardNum(), lone.kingdom }, { before + 1, "shu" })
      lu.assertEquals(prompts, 0, "受限角色不能收到转野询问")
      lu.assertTrue(p:hasSkill(name))
    end
    T.with(room, name, {
      askToChoosePlayers = function(_, _, params)
        lu.assertTrue(table.contains(params.targets, lone))
        return { lone }
      end,
      askToSkillInvoke = function()
        prompts = prompts + 1
        return false
      end,
    }, function()
      check()
      T.install(lone, "am_wei077")
      lone:hideGeneral(false)
      room:setPlayerMark(lone, "__heg_wild", 1)
      check()
      T.install(lone, "shu002")
      room:setPlayerMark(lone, "__heg_join_wild", 1)
      check()
    end)
  end, han)
end

function Testziqiao_miaoxian_han:testFenyeMovesCommanderAndOpensLuoshui()
  T.run(function(room, p, _, _, dying, _, lone)
    local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
    local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
    local Zed = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
    T.install(p, "han059")
    local name, commander, gated = "ziqiao__skill_han059_2", "ziqiao_test__commander_beta", "ziqiao__luoshui_zhishi"
    room:changeHero(lone, commander, false, false, false, false, false)
    room:setPlayerMark(lone, "__heg_general", commander)
    lone:hideGeneral(false)
    lone:revealGeneral(false)
    lu.assertTrue(C.source(room, commander).factions.shu)
    room:setDeputyGeneral(lone, "blank_shibing")
    room:setPlayerMark(lone, "__heg_deputy", "blank_shibing")
    Zed.syncTricks(room)
    lu.assertFalse(table.contains(Zed.trickNames(room), gated))
    local probe = fk.CreateSkill { name = "#ziqiao_test_fenye_change" }
    local fired = false
    probe:addEffect(fk.EventPhaseStart, {
      global = true,
      can_refresh = function() return not fired end,
      on_refresh = function()
        fired = true
        local data = { who = dying }
        room.logic:trigger(fk.EnterDying, dying, data)
        room.logic:trigger(fk.AfterDying, dying, data)
      end,
    })
    room:addSkill(probe:createSkill())
    FkTest.setNextReplies(lone, { { "ziqiao_test__retinue_beta" } })
    T.with(room, name, {
      askToChoosePlayers = function() return { lone } end,
      askToSkillInvoke = Util.TrueFunc,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = dying, phase = Player.Start, reason = "game_rule" }):exec()
    end)
    lu.assertTrue(fired)
    lu.assertEquals({ lone.kingdom, lone.role, lone:getMark("__heg_kingdom") }, { "wild", "wild", "wild" })
    lu.assertEquals(C.source(room, commander).factions, { [C.factionOf(lone)] = true })
    lu.assertEquals(lone.deputyGeneral, "ziqiao_test__retinue_beta")
    lu.assertTrue(Cards.trickAllowed(gated, {}, room))
    lu.assertTrue(table.contains(Zed.trickNames(room), gated))
  end, han)
end

local function slashStatus(player)
  local states = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status").forPlayer(player)
  return table.find(states, function(entry) return entry.id == "slash_count" end)
end

function Testziqiao_miaoxian_han:testZhengyiDoesNotInventTurnHistory()
  T.run(function(room, p, a)
    T.install(p, "han061")
    T.clear(a)
    room.current, a.phase = a, Player.Play
    local choice = "ziqiao-zhengyi-consume"
    for _ = 1, a.maxHp do T.give(a) end
    T.with(room, "ziqiao__skill_han061_1", {
      askToChoice = function() return choice end,
    }, function()
      local function finish()
        room.logic:trigger(fk.CardUseFinished, a, { from = a, card = Fk:cloneCard("ziqiao__crossbow"), tos = { a } })
      end
      lu.assertNil(slashStatus(a))
      finish()
      lu.assertNil(slashStatus(p))
      local spent = slashStatus(a)
      lu.assertEquals(spent.value, "1/1")
      lu.assertEquals(spent.valueParts, { { text = "1", tone = "loss" }, { text = "/" }, { text = "1" } })
      lu.assertEquals(spent.tooltipLines[2], { label = "正一 计次", value = "+1", tone = "loss" })
      lu.assertEquals({ Slash.remainingUses(a, Player.HistoryPhase) }, { 0, 1, 1 })
      lu.assertEquals(a:usedCardTimes("slash", Player.HistoryTurn), 0)
      choice = "ziqiao-zhengyi-reset"
      finish()
      lu.assertEquals(a:usedCardTimes("slash", Player.HistoryPhase), 1)
      room:clearHistory(Player.HistoryTurn)
      finish()
      lu.assertEquals(a:usedCardTimes("slash", Player.HistoryPhase), 0)
      local reset = slashStatus(a)
      lu.assertEquals(reset.value, "0/1")
      lu.assertEquals(reset.valueParts, { { text = "0", tone = "gain" }, { text = "/" }, { text = "1" } })
      lu.assertEquals(reset.tooltipLines[2], { label = "正一 计次", value = "−1", tone = "gain" })
      a:addCardUseHistory("slash", 1)
      lu.assertEquals(slashStatus(a).valueParts[1], { text = "1", tone = "loss" })
      room:clearHistory(Player.HistoryPhase)
      lu.assertNil(slashStatus(a))
    end)
  end, han)
end

local function daofa(room, p, a, id)
  room:handleUseCardReply(p, {
    card = { skill = "ziqiao__skill_han061_2", subcards = { id } }, targets = { a.id },
  })
end

function Testziqiao_miaoxian_han:testDaofaFireDiscard()
  T.run(function(room, p, a)
    T.install(p, "han061")
    room.current, p.phase = p, Player.Play
    T.clear(p)
    T.clear(a)
    local show, cost = T.give(a), T.give(p)
    local mat = T.give(p, "ziqiao__jink", Card.Diamond)
    T.with(room, "fire_attack_skill", {
      askToCards = function() return { show.id } end,
      askToDiscard = function(_, who, params)
        room:throwCard(cost, params.skill_name, who)
        return { cost.id }
      end,
    }, function() daofa(room, p, a, mat.id) end)
    lu.assertEquals(p:getHandcardNum(), 2)
    lu.assertEquals(p:usedSkillTimes("ziqiao__skill_han061_2", Player.HistoryPhase), 1)
  end, han)
end

function Testziqiao_miaoxian_han:testDaofaFireAttackDiscardGoesToVoid()
  T.run(function(room, p, a)
    T.install(p, "han061")
    room.current, p.phase = p, Player.Play
    T.clear(p)
    T.clear(a)
    local show = T.give(a, "ziqiao__jink", Card.Heart)
    local cost = T.strengthenState(p)
    lu.assertEquals(cost.suit, show.suit)
    local mat = T.give(p, "ziqiao__jink", Card.Diamond)
    T.with(room, "fire_attack_skill", {
      askToCards = function() return { show.id } end,
      askToDiscard = function(_, who, params)
        room:throwCard(cost, params.skill_name, who)
        return { cost.id }
      end,
    }, function() daofa(room, p, a, mat.id) end)
    lu.assertEquals(room:getCardArea(cost.id), Card.Void)
    lu.assertEquals(p:getHandcardNum(), 2)
  end, han)
end

function Testziqiao_miaoxian_han:testDaofaDrowningBothChoices()
  T.run(function(room, p, a)
    T.install(p, "han061")
    room.current, p.phase = p, Player.Play
    T.clear(p)
    T.clear(a)
    local equip = T.give(a, "ziqiao__crossbow", Card.Club, 1)
    room:moveCardIntoEquip(a, equip.id, "test", true)
    local choice = "ziqiao__drowning_damage"
    T.with(room, "ziqiao__drowning", {
      askToChoice = function() return choice end,
    }, function()
      daofa(room, p, a, T.give(p, "ziqiao__slash", Card.Club).id)
      lu.assertEquals(p:getHandcardNum(), 0)
      lu.assertEquals(room:getCardArea(equip.id), Card.PlayerEquip)
      room:clearHistory(Player.HistoryPhase)
      choice = "ziqiao__drowning_throw"
      daofa(room, p, a, T.give(p, "ziqiao__slash", Card.Club).id)
      lu.assertEquals(room:getCardArea(equip.id), Card.DiscardPile)
      lu.assertEquals(p:getHandcardNum(), 2)
    end)
  end, han)
end

function Testziqiao_miaoxian_han:testZhengyiConsumesAllRemainingSlashes()
  T.run(function(room, p, a)
    T.install(p, "han061")
    T.clear(a)
    room.current, a.phase = a, Player.Play
    for _ = 1, a.maxHp do T.give(a) end
    room:setPlayerMark(a, (MarkEnum.SlashResidue or "__slash_residue") .. "-turn", 2)
    a:addCardUseHistory("slash", 1)
    lu.assertEquals({ Slash.remainingUses(a, Player.HistoryPhase) }, { 2, 3, 1 })
    T.with(room, "ziqiao__skill_han061_1", {
      askToChoice = function() return "ziqiao-zhengyi-consume" end,
    }, function()
      local blade = T.give(a, "ziqiao__blade")
      T.play(room, a, blade, { a })
    end)
    lu.assertEquals({ Slash.remainingUses(a, Player.HistoryPhase) }, { 0, 3, 3 })
    local spent = slashStatus(a)
    lu.assertEquals(spent.value, "3/3")
    lu.assertEquals(spent.valueParts[1], { text = "3", tone = "loss" })
    lu.assertEquals(spent.valueParts[3], { text = "3", tone = "gain" })
    lu.assertStrContains(spent.description, "正一 计次+2")
    lu.assertEquals(a:usedCardTimes("slash", Player.HistoryTurn), 1)
  end, han)
end

function Testziqiao_miaoxian_han:testZhengyiResetKeepsReducedLimitSeparate()
  T.run(function(room, p, a)
    T.install(p, "han061")
    T.clear(a)
    room.current, a.phase = a, Player.Play
    for _ = 1, a.maxHp do T.give(a) end
    a:addCardUseHistory("slash", 2)
    room:setPlayerMark(a, require("packages.ziqiao_hanjin.pkg.ziqiao_sp.common").XIACE_MINUS_MARK, 1)
    T.with(room, "ziqiao__skill_han061_1", {
      askToChoice = function() return "ziqiao-zhengyi-reset" end,
    }, function()
      T.play(room, a, T.give(a, "ziqiao__blade"), { a })
    end)
    local reset = slashStatus(a)
    lu.assertEquals(reset.valueParts[1], { text = "0", tone = "gain" })
    lu.assertEquals(reset.valueParts[3], { text = "0", tone = "loss" })
    lu.assertStrContains(reset.description, "正一 计次−2")
    lu.assertEquals(a:usedCardTimes("slash", Player.HistoryTurn), 2)
    room:clearHistory(Player.HistoryPhase)
    lu.assertNotStrContains(slashStatus(a).description, "正一")
  end, han)
end

function Testziqiao_miaoxian_han:testDaofaHandlyMaterialAndOncePerPhase()
  local client = __dofile("../../../tests/support/client_room.lua")
  T.run(function(room, p, a)
    T.install(p, "han061")
    room.current, p.phase = p, Player.Play
    T.clear(p)
    T.clear(a)
    T.give(a)
    local ox = T.give(p, "ziqiao__wooden_ox")
    room:moveCardIntoEquip(p, ox.id, "test", true)
    local one, two = T.give(p, "ziqiao__jink", Card.Diamond), T.give(p, "ziqiao__jink", Card.Diamond)
    p:addToPile("$sa_carriage", one.id, false, "ziqiao__wooden_ox_skill")
    client.run(room, function(players)
      local handler = require("ltk.core.request_type.play_card"):new(players[1])
      handler:setup()
      handler:selectSkill("ziqiao__skill_han061_2", { selected = true })
      lu.assertTrue(handler:cardValidity(one.id))
      handler:selectCard(one.id, { selected = true })
      lu.assertTrue(handler:targetValidity(a.id))
      handler:_finish()
    end)
    daofa(room, p, a, one.id)
    lu.assertEquals(room:getCardArea(one.id), Card.DiscardPile)
    daofa(room, p, a, two.id)
    lu.assertEquals(room:getCardArea(two.id), Card.PlayerHand)
    lu.assertEquals(p:usedSkillTimes("ziqiao__skill_han061_2", Player.HistoryPhase), 1)
  end, han)
end

return { name = "ziqiao_miaoxian_han" }
