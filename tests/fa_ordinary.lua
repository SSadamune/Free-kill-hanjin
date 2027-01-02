local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local clients = __dofile("../../../tests/support/client_room.lua")
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"

local jinchong, shanglian = "ziqiao__skill_han064_1", "ziqiao__skill_han064_2"
local xiansi, attached, pile = "ziqiao__skill_shu030_1", "ziqiao__xiansi_other&", "ziqiao_fa_ni"
local canshi, neifa = "ziqiao__skill_wu045_1", "ziqiao__skill_qun233_1"

local function run(fn)
  local done = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    fn(room, table.unpack(room.players))
    done = true
  end)
  lu.assertTrue(done, "场景须执行到最后一个断言")
end

local function general(room, p, code)
  local id = "ziqiao_heg__" .. code
  fixture.installDualGenerals(room, p, { main = id, deputy = "ziqiao_test__" .. Fk.generals[id].kingdom .. "_2" })
end

local function give(room, p, name, suit, num)
  local card = room:printCard("ziqiao__" .. name, suit or Card.Club, num or 7)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card.id
end

Testziqiao_fa_ordinary = {
  setup = function()
    rooms.createRoom { mode = "ziqiao_heg_mode", realSelection = true,
      settings = { ziqiao_faction_ban_enabled = false } }
    run(function(room, p)
      fixture.installBlankGenerals(room, { "han", "wei", "jin", "wu", "shu", "qun" })
      room.current, p.phase = p, Player.Play
      for _, who in ipairs(room.players) do who:throwAllCards("h") end
    end)
  end,
  tearDown = rooms.clearRoom,
}
local T = Testziqiao_fa_ordinary

-- 预置牌走同一个原生拼点事件，双方的牌都在选定后、公开前进入实际替换窗口。
function T:testJinchongPrivateInspectionReplacementAndWin()
  run(function(room, dong, neighbor, _, ally)
    general(room, dong, "han064")
    room:setPlayerProperty(ally, "kingdom", "han")
    local low = give(room, neighbor, "jink", Card.Heart, 4)
    local old = give(room, ally, "slash", Card.Club, 2)
    local high = give(room, dong, "slash", Card.Diamond, 12)
    local views, hand = {}, dong:getHandcardNum()
    local pd = { from = neighbor, tos = { ally }, fromCard = Fk:getCardById(low),
      results = { [ally] = { toCard = Fk:getCardById(old) } }, reason = "test" }
    fixture.withSkillRequests(room, jinchong, {
      askToSkillInvoke = function() return true end,
      viewCards = function(_, viewer, params)
        lu.assertIs(viewer, dong)
        table.insert(views, params.cards[1])
      end,
      askToCards = function() return #views == 2 and { high } or {} end,
    }, function() room:pindian(pd) end)
    lu.assertEquals(views, { low, old })
    lu.assertIs(pd.results[ally].winner, ally)
    lu.assertEquals(pd.results[ally].toCard:getEffectiveId(), high)
    lu.assertIs(room:getCardOwner(old), dong)
    lu.assertEquals(room:getCardArea(high), Card.DiscardPile)
    lu.assertEquals(dong:getHandcardNum(), hand + 1)
    lu.assertEquals(ally:getHandcardNum(), 0)
  end)
end

function T:testJinchongViewingWithoutReplacingKeepsTieAndOnlyRewardsAWin()
  run(function(room, dong, neighbor, outsider)
    general(room, dong, "han064")
    local function compare(number)
      local mine = give(room, neighbor, "slash", Card.Club, number)
      local theirs = give(room, outsider, "slash", Card.Heart, 7)
      local pd = { from = neighbor, tos = { outsider }, fromCard = Fk:getCardById(mine),
        results = { [outsider] = { toCard = Fk:getCardById(theirs) } }, reason = "test" }
      local seen = {}
      fixture.withSkillRequests(room, jinchong, {
        askToSkillInvoke = function() return true end,
        viewCards = function(_, viewer, params) lu.assertIs(viewer, dong); table.insert(seen, params.cards[1]) end,
        askToCards = function() return {} end,
      }, function() room:pindian(pd) end)
      lu.assertEquals(seen, {mine})
      lu.assertEquals(room:getCardArea(mine), Card.DiscardPile)
      return pd.results[outsider].winner
    end
    local n = dong:getHandcardNum()
    lu.assertNil(compare(7))
    lu.assertEquals(dong:getHandcardNum(), n)
    lu.assertIs(compare(8), neighbor)
    lu.assertEquals(dong:getHandcardNum(), n + 1)
  end)
end

function T:testJinchongNeverOffersOrAcceptsTheHoldersCommittedCard()
  run(function(room, dong, neighbor)
    general(room, dong, "han064")
    for _, initiates in ipairs({true, false}) do
      local mine = give(room, dong, "slash", Card.Spade, 13)
      local theirs = give(room, neighbor, "jink", Card.Heart, 3)
      local spare = not initiates and give(room, dong, "jink", Card.Diamond, 6)
      local from, to = initiates and dong or neighbor, initiates and neighbor or dong
      local pd = {from = from, tos = {to}, results = {}, reason = "test"}
      local viewed, asked = false, false
      FkTest.setNextReplies(dong, {FkTest.ReplyUseSkill("choose_cards_skill", {}, {mine})})
      FkTest.setNextReplies(neighbor, {FkTest.ReplyUseSkill("choose_cards_skill", {}, {theirs})})
      fixture.withSkillRequests(room, jinchong, {
        askToSkillInvoke = function() return true end,
        viewCards = function(_, viewer, params)
          lu.assertIs(viewer, dong)
          lu.assertEquals(params.cards, {theirs})
          viewed = true
        end,
        askToCards = function(_, _, params)
          asked = true
          local pattern = Exppattern:Parse(params.pattern)
          lu.assertFalse(pattern:match(Fk:getCardById(mine)))
          lu.assertTrue(pattern:match(Fk:getCardById(spare)))
          return {mine} -- 即使回包仍选已扣下的 K，也不得改写拼点。
        end,
      }, function() room:pindian(pd) end)
      lu.assertTrue(viewed)
      lu.assertEquals(asked, not initiates)
      lu.assertEquals(pd.fromCard:getEffectiveId(), initiates and mine or theirs)
      lu.assertEquals(pd.results[to].toCard:getEffectiveId(), initiates and theirs or mine)
      lu.assertIs(pd.results[to].winner, dong)
    end
  end)
end

function T:testShanglianWoundedPlayerStartsPindianAndSlashStillResolves()
  run(function(room, dong, attacker, hurt)
    general(room, dong, "han064")
    room:setPlayerProperty(hurt, "hp", hurt.maxHp - 1)
    local high = give(room, hurt, "jink", Card.Heart, 13)
    local used = give(room, attacker, "slash", Card.Spade, 7)
    local low = give(room, attacker, "jink", Card.Club, 2)
    local loss = give(room, attacker, "jink", Card.Diamond, 4)
    local hp, picked = dong.hp, false
    fixture.withSkillRequests(room, jinchong, { askToSkillInvoke = function() return false end }, function()
      fixture.withSkillRequests(room, shanglian, {
        askToChoosePlayers = function(_, who, params)
          lu.assertIs(who, dong)
          lu.assertFalse(table.contains(params.targets, dong))
          lu.assertTrue(table.contains(params.targets, hurt))
          FkTest.setNextReplies(hurt, { FkTest.ReplyUseSkill("choose_cards_skill", {}, {high}) })
          FkTest.setNextReplies(attacker, { FkTest.ReplyUseSkill("choose_cards_skill", {}, {low}) })
          return { hurt }
        end,
        askToChooseCard = function(_, who, params)
          lu.assertIs(who, hurt)
          lu.assertIs(params.target, attacker)
          picked = true
          return loss
        end,
      }, function() room:useCard { from = attacker, card = Fk:getCardById(used), tos = { dong } } end)
    end)
    lu.assertTrue(picked)
    lu.assertEquals(room:getCardArea(loss), Card.DiscardPile)
    lu.assertEquals(dong.hp, hp - 1)
  end)
end

local function takeCounters(room, feng, pairs)
  fixture.withSkillRequests(room, xiansi, {
    askToChoosePlayers = function()
      return table.map(pairs, function(pair) return pair[1] end)
    end,
    askToChooseCard = function(_, who, params)
      lu.assertIs(who, feng)
      return table.find(pairs, function(pair) return pair[1] == params.target end)[2]
    end,
  }, function()
    room.logic:trigger(fk.EventPhaseStart, feng, { phase = Player.Start })
  end)
end

function T:testXiansiRealClientChoosesMatchingForeignPileOnly()
  run(function(room, actor, feng, donor)
    general(room, feng, "shu030")
    local red = give(room, feng, "jink", Card.Heart)
    local black = give(room, donor, "slash", Card.Spade)
    takeCounters(room, feng, {{feng, red}, {donor, black}})
    lu.assertFalse(Fk.skills[attached]:enabledAtPlay(actor))
    local otherRed = give(room, donor, "jink", Card.Diamond)
    takeCounters(room, feng, {{donor, otherRed}})
    lu.assertTrue(actor:isKongcheng())
    local reply
    clients.run(room, function(ps)
      local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
      local handler = client.request_handlers.PlayCard:new(ps[1])
      handler:setup()
      lu.assertTrue(handler:skillButtonValidity(attached))
      handler:selectSkill(attached, { selected = true })
      lu.assertItemsEquals(handler.pendings, { red, otherRed })
      lu.assertEquals(handler.selected_targets, { ps[2].id })
      lu.assertFalse(handler:cardValidity(black))
      lu.assertFalse(handler:targetValidity(ps[3].id))
      lu.assertTrue(handler:feasible())
      handler:update("CardItem", otherRed, "click", { selected = false })
      lu.assertFalse(handler:feasible())
      lu.assertTrue(handler:cardValidity(otherRed))
      handler:update("CardItem", otherRed, "click", { selected = true })
      lu.assertTrue(handler:feasible())
      local old = ClientInstance.notifyUI
      ClientInstance.notifyUI = function(_, command, data) if command == "ReplyToServer" then reply = data end end
      local ok, err = pcall(handler.doOKButton, handler)
      ClientInstance.notifyUI = old
      handler:_finish()
      assert(ok, err)
    end)
    local hp = feng.hp
    room:handleUseCardReply(actor, assert(reply))
    lu.assertEquals(feng:getPile(pile), { black })
    lu.assertEquals(room:getCardArea(red), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(otherRed), Card.DiscardPile)
    lu.assertEquals(feng.hp, hp - 1)
    lu.assertEquals(actor:usedCardTimes("slash", Player.HistoryPhase), 1)
    lu.assertFalse(Fk.skills[attached]:enabledAtResponse(actor, true))
  end)
end

function T:testXiansiCountersFollowGeneralAndClearOnRemoval()
  run(function(room, actor, feng, successor)
    general(room, feng, "shu030")
    fixture.installDualGenerals(room, successor, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2" })
    local red1 = give(room, feng, "jink", Card.Heart)
    local red2 = give(room, actor, "jink", Card.Diamond)
    takeCounters(room, feng, {{feng, red1}, {actor, red2}})
    lu.assertIsTable(Exchange.exchange(room, {player = feng, isDeputy = false, general = feng.general},
      {player = successor, isDeputy = false, general = successor.general}))
    lu.assertEquals(#feng:getPile(pile), 0)
    lu.assertEquals(#successor:getPile(pile), 2)
    local card = Fk.skills[attached]:viewAs(actor, {red1, red2})
    lu.assertNotNil(card)
    lu.assertTrue(actor:isProhibited(feng, card))
    lu.assertFalse(actor:isProhibited(successor, card))
    local H = require "packages.hegemony.util"
    H.removeGeneral(successor, false)
    lu.assertEquals(room:getCardArea(red1), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(red2), Card.DiscardPile)
  end)
end

function T:testCanshiDirectionsIndependentlyReplaceTheWholeDraw()
  run(function(room, sun, source, reverse, later)
    general(room, sun, "wu045")
    local a = give(room, source, "jink")
    local b = give(room, source, "slash")
    local extra = give(room, sun, "slash")
    local ownChoices, reverseChoices = 0, 0
    local logs, broadcast = {}, room.doBroadcastNotify
    function room:doBroadcastNotify(cmd, msg, ...)
      if cmd == "GameLog" and msg.arg == canshi and msg.type:startsWith("#InvokeSkill") then
        table.insert(logs, { msg.type, msg.from, msg.to })
      end
      return broadcast(self, cmd, msg, ...)
    end
    fixture.withSkillRequests(room, canshi, {
      askToChoosePlayers = function(_, who)
        lu.assertIs(who, sun)
        ownChoices = ownChoices + 1
        return { source }
      end,
      askToSkillInvoke = function(_, who)
        lu.assertIs(who, reverse)
        reverseChoices = reverseChoices + 1
        return true
      end,
      askToChooseCards = function(_, who)
        return who == sun and {a, b} or {extra, a}
      end,
    }, function()
      sun:drawCards(1, "recast")
      lu.assertEquals(sun:getHandcardNum(), 3)
      reverse:drawCards(4, "test")
      lu.assertEquals(reverse:getHandcardNum(), 2)
      lu.assertIs(room:getCardOwner(extra), reverse)
      later:drawCards(1, "test")
      sun:drawCards(3, "test")
      lu.assertEquals(later:getHandcardNum(), 1)
      lu.assertEquals(sun:getHandcardNum(), 4)
    end)
    room.doBroadcastNotify = broadcast
    lu.assertEquals(logs, {
      {"#InvokeSkillTo", sun.id, {source.id}},
      {"#InvokeSkillZiqiaoOther", reverse.id, {sun.id}},
    })
    lu.assertEquals({ownChoices, reverseChoices}, {1, 1})
  end)
end

function T:testCanshiOnlyCountsObtainableCardsOfLordSunQuan()
  run(function(room, sun, quan)
    general(room, sun, "wu045")
    general(room, quan, "em_wu001")
    local pearl = room:printCard("ziqiao__luminous_pearl", Card.Heart, 6)
    room:moveCardTo(pearl, Player.Equip, quan, fk.ReasonPut, "test", nil, true, quan)
    local hand = give(room, quan, "jink")
    local asked = 0
    fixture.withSkillRequests(room, canshi, {
      askToChoosePlayers = function(_, who, params)
        lu.assertIs(who, sun)
        lu.assertTrue(table.contains(params.targets, quan))
        asked = asked + 1
        return { quan }
      end,
    }, function()
      sun:drawCards(2, "test")
      lu.assertEquals(asked, 0)
      lu.assertEquals(sun:getHandcardNum(), 2)
      lu.assertEquals(sun:getMark("ziqiao_canshi_own-round"), 0)
      lu.assertIs(room:getCardOwner(hand), quan)
      give(room, quan, "slash")
      give(room, quan, "jink")
      -- 选牌窗允许盲取两张未公开手牌。孙权的宝物始终留在装备区。
      FkTest.setNextReplies(sun, {{-1, -1}})
      sun:drawCards(1, "test")
      lu.assertEquals(asked, 1)
      lu.assertEquals(quan:getHandcardNum(), 1)
      lu.assertEquals(sun:getHandcardNum(), 4)
      lu.assertEquals(sun:getMark("ziqiao_canshi_own-round"), 1)
      lu.assertEquals(room:getCardArea(pearl.id), Card.PlayerEquip)
      lu.assertIs(room:getCardOwner(pearl.id), quan)
    end)
  end)
end

local function killWithSun(asVictim, same)
  run(function(room, sun, foe)
    general(room, sun, "wu045")
    if same then
      fixture.installDualGenerals(room, foe, { main = "ziqiao_test__wu_1", deputy = "ziqiao_test__wu_2" })
    end
    local killer, victim = sun, foe
    if asVictim then killer, victim = foe, sun end
    local initial = killer:getHandcardNum()
    local usual = require("packages.hegemony.util").getSameKingdomPlayersNum(room, victim)
    fixture.withSkillRequests(room, canshi, {
      askToSkillInvoke = function() return false end, askToChoosePlayers = function() return {} end,
    }, function() room:killPlayer { who = victim, killer = killer } end)
    -- 统计原含死者，埋葬时少一席；敌杀基础为此时队友人数+1。
    lu.assertEquals(killer:getHandcardNum(), same and 0 or initial + usual + 1)
  end)
end
function T:testChouhaiAddsOneWhenSunHaoKillsEnemy() killWithSun(false, false) end
function T:testChouhaiAddsOneWhenSunHaoDiesToEnemy() killWithSun(true, false) end
function T:testChouhaiDoesNotCreateRewardForKillingAlly() killWithSun(false, true) end

local function startNeifa(room, p, discard)
  fixture.withSkillRequests(room, neifa, {
    askToSkillInvoke = function() return true end,
    askToDiscard = function(self, who, params)
      lu.assertTrue(params.skip)
      return { discard }
    end,
  }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Play }) end)
end

function T:testNeifaBasicAppliesToUsesAndAddsLegalPeachTarget()
  run(function(room, p, other, healthy)
    general(room, p, "qun233")
    startNeifa(room, p, give(room, p, "jink"))
    local slash = Fk:cloneCard("ziqiao__slash")
    lu.assertEquals(slash.skill:getMaxUseTime(p, Player.HistoryPhase, slash), 2)
    lu.assertEquals(slash.skill:getMaxTargetNum(p, slash), 2)
    lu.assertEquals(p:getAttackRange(), 2)
    lu.assertTrue(p:prohibitUse(Fk:cloneCard("ziqiao__duel")))
    lu.assertFalse(p:prohibitResponse(Fk:cloneCard("ziqiao__duel")))
    p.hp, other.hp = p.maxHp - 1, other.maxHp - 1
    fixture.withSkillRequests(room, neifa, {
      askToChoosePlayers = function(_, who, params)
        lu.assertTrue(table.contains(params.targets, other))
        lu.assertFalse(table.contains(params.targets, healthy))
        return { other }
      end,
    }, function() room:useVirtualCard("ziqiao__peach", nil, p, p, nil, true) end)
    lu.assertEquals(p.hp, p.maxHp)
    lu.assertEquals(other.hp, other.maxHp)
  end)
end

function T:testNeifaFirstTwoTricksAndEquipmentCountIndependently()
  run(function(room, p, a, b, c)
    general(room, p, "qun233")
    local function history()
      local states = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status").forPlayer(p)
      return table.find(states, function(state) return state.id == "card_count" end)
    end
    local turn = GameEvent.Turn:create(TurnData:new(p, "game_rule", {}))
    function turn:main()
      startNeifa(room, p, give(room, p, "duel"))
      lu.assertNil(history())
      lu.assertTrue(p:prohibitUse(Fk:cloneCard("ziqiao__slash")))
      lu.assertFalse(p:prohibitResponse(Fk:cloneCard("ziqiao__slash")))
      fixture.withSkillRequests(room, neifa, {
        askToChoosePlayers = function(_, who, params)
          if params.min_num == 2 then return { b, c } end
          return { b }
        end,
      }, function()
        local hpa, hpb, hpc = a.hp, b.hp, c.hp
        room:useVirtualCard("ziqiao__duel", nil, p, a, nil, true)
        lu.assertEquals({a.hp, b.hp, c.hp}, {hpa - 1, hpb - 1, hpc})
        lu.assertEquals(history().value, "锦1装0")
        for i, name in ipairs({"crossbow", "eight_diagram", "qinggang_sword"}) do
          local id = give(room, p, name)
          local count = p:getHandcardNum()
          room:useCard { from = p, card = Fk:getCardById(id), tos = {p} }
          lu.assertEquals(p:getHandcardNum() - count, i <= 2 and 1 or -1)
          lu.assertEquals(history().value, "锦1装" .. i)
        end
        room:useCard { from = p, tos = {}, card = Fk:cloneCard("ziqiao__archery_attack") }
        lu.assertEquals({a.hp, b.hp, c.hp}, {hpa - 1, hpb - 2, hpc - 1})
        room:useVirtualCard("ziqiao__duel", nil, p, c, nil, true)
        lu.assertEquals({a.hp, b.hp, c.hp}, {hpa - 1, hpb - 2, hpc - 2})
        lu.assertEquals(history().value, "锦3装3")
      end)
    end
    turn:exec()
    lu.assertNil(history())
  end)
end

return { name = "ziqiao_fa_ordinary" }
