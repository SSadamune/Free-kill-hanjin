local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.nu"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local PhaseUses = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_retinues"
local E = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local function id(code) return "ziqiao__skill_" .. code end
local function run(fn)
  local done = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    fn(room, table.unpack(room.players))
    done = true
  end)
  lu.assertTrue(done, "场景应运行到最后一个断言")
end
local function general(room, p, key)
  fixture.installDualGenerals(room, p, { main = "ziqiao_heg__" .. key, deputy = "ziqiao_test__han_2", kingdom = "han" })
end
local function card(room, p, name, suit, number)
  local c = room:printCard(name, suit or Card.Club, number or 7)
  room:obtainCard(p, c, false, fk.ReasonJustMove)
  return c
end
local function playSkill(room, p, name, tos, cards, choice)
  local reply = FkTest.ReplyUseSkill(name, tos, cards)
  reply.interaction_data = choice
  room:handleUseCardReply(p, reply)
end
local function grant(p, name, pos)
  return R.grant(p, { general = "ziqiao_heg__retinue_" .. name, skill = "ziqiao__retinue_skill_" .. name, position = pos or "main" })
end
local function runTurnWindow(room, current, name, action, timing, phase)
  phase = phase or Player.Start
  local probe = fk.CreateSkill { name = name }
  local ran = false
  probe:addEffect(timing or fk.EventPhaseStart, {
    global = true,
    can_refresh = function(self, event, target, p)
      return not ran and p == current and target == current and (timing == fk.TurnEnd or p.phase == phase)
    end,
    on_refresh = function()
      ran = true
      action()
    end,
  })
  local sk = probe:createSkill()
  Fk.skills[name] = sk
  room:addSkill(sk)
  GameEvent.Turn:create(TurnData:new(current, "game_rule", { phase })):exec()
  lu.assertTrue(ran)
end

Testziqiao_nu_generals = {
  setup = function()
    rooms.initZiqiaoRoom()
    run(function(room, p)
      fixture.installBlankGenerals(room, { "han", "han", "han", "wei" })
      room.current = p
      p.phase = Player.Play
    end)
  end,
  tearDown = rooms.clearRoom,
}
local T = Testziqiao_nu_generals

function T:testDanyangTargetPreviewTracksInstancesAndIsPrivate()
  run(function(room, owner, target, donor)
    local name = "ziqiao__retinue_skill_danyang_qingjin"
    local mark = "ziqiao_danyang_preview_unavailable"
    local check = Fk.skills[name]:getSkeleton().ziqiaoTargetPreview
    grant(owner, "danyang_qingjin")
    grant(target, "danyang_qingjin")
    lu.assertTrue(check(owner, target))

    local before = owner:getHandcardNum()
    room:useVirtualCard("ziqiao__slash", nil, owner, target, nil, true)
    lu.assertEquals(owner:getHandcardNum(), before + 1)
    local ownerMarks = cbor.decode(room:serialize(owner).players[owner.id].mark)
    lu.assertEquals(ownerMarks[mark], { target.id })
    lu.assertNil(cbor.decode(room:serialize(target).players[owner.id].mark)[mark])

    R.grant(owner, {
      general = "ziqiao_heg__retinue_danyang_qingjin", skill = name,
      origin = "shared", shared_from = donor.id,
    })
    ownerMarks = cbor.decode(room:serialize(owner).players[owner.id].mark)
    lu.assertEquals(ownerMarks[mark], 0)
  end)
end

function T:testAllGeneralsAndCommandersRegistered()
  run(function(room)
    local commanders, kinds = 0, {}
    lu.assertEquals(#D.generals, 12)
    for _, entry in ipairs(D.generals) do
      local g = Fk.generals[entry.id]
      lu.assertEquals(g.package.name, "ziqiao_bingqing")
      lu.assertEquals(g.prefix, "ziqiao_prefix_nu")
      if entry.commander then
        commanders = commanders + 1
        table.insertIfNeed(kinds, entry.commander.retinue)
        lu.assertTrue(Commander.isCommander(entry.id))
        lu.assertTrue(Commander.isRetinue(entry.commander.retinue))
        lu.assertTrue(Fk.generals[entry.commander.retinue].hidden)
      end
      for _, sk in ipairs(entry.skills) do
        lu.assertTrue(#Fk.skill_skels[sk.id].effects > 0)
        lu.assertEquals(Fk:translate(":" .. sk.id), sk.text)
      end
    end
    lu.assertEquals(commanders, 9)
    lu.assertEquals(#kinds, 7)
    lu.assertFalse(table.contains(room.disabled_packs, "ziqiao_bingqing"))
  end)
end
function T:testLizhiDrawThresholdAndRealDistributionOnDying()
  run(function(room, tao, a, b)
    general(room, tao, "han055")
    local n, hp = a:getHandcardNum(), a.hp
    room.logic:trigger(fk.EventPhaseStart, a, { phase = Player.Finish })
    lu.assertEquals(a.hp, hp - 1)
    lu.assertEquals(a:getHandcardNum(), n + 2)
    for i = 1, 3 do card(room, tao, "ziqiao__slash") end
    local ids = tao:getCardIds("h")
    tao.hp = 0
    fixture.withSkillRequests(room, id("han055_2"), {
      askToYiji = function() return { [a.id] = { ids[1], ids[2] }, [b.id] = { ids[3] } } end,
    }, function() room.logic:trigger(fk.EnterDying, tao, { who = tao }) end)
    lu.assertEquals(tao.hp, 1)
    lu.assertTrue(room:getCardOwner(ids[1]) == a and room:getCardOwner(ids[3]) == b)
    assert(E.exchange(room, { player = tao }, { player = a }))
    lu.assertEquals(tao:getMark("ziqiao_zhouyou-turn"), 0)
    lu.assertEquals(a:getMark("ziqiao_zhouyou-turn"), 1)
  end)
end
function T:testZhouyouRobotDistributesThreeCardsToAConfirmedAlly()
  run(function(room, tao, ally)
    fixture.installBlankGenerals(room, { "han", "han", "wei", "wei", "wei", "wei", "wei", "wei" })
    general(room, tao, "han055")
    tao.serverplayer:setState(fk.Player_Robot)
    tao.ai.personalityAxes = nil
    tao:throwAllCards("he")
    local cards = {
      card(room, tao, "ziqiao__slash").id,
      card(room, tao, "ziqiao__lightning").id,
      card(room, tao, "ziqiao__peach").id,
    }
    room:setPlayerProperty(tao, "hp", 0)
    lu.assertTrue(tao.ai:isFriend(ally))
    room.logic:trigger(fk.EnterDying, tao, { who = tao })
    lu.assertEquals(tao.hp, 1)
    for _, id in ipairs(cards) do lu.assertIs(room:getCardOwner(id), ally) end
  end)
end

function T:testGongqiChangesRangeAndDiscardsOpponentsCard()
  run(function(room, han, to)
    general(room, han, "wu028")
    local weapon = card(room, han, "ziqiao__spear")
    local robbed = card(room, to, "ziqiao__slash")
    local base = han:getAttackRange()
    fixture.withSkillRequests(room, id("wu028_1"), {
      askToChoosePlayers = function() return { to } end,
      askToChooseCard = function() return robbed.id end,
    }, function() playSkill(room, han, id("wu028_1"), {}, { weapon.id }) end)
    lu.assertEquals(han:getAttackRange(), base + 4)
    local states = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status").forPlayer(han)
    lu.assertNil(table.find(states, function(s) return s.id == "@ziqiao_gongqi-turn" end))
    local range = table.find(states, function(s) return s.id == "attack_range" end)
    lu.assertStrContains(range.description, "弓骑 +4")
    lu.assertEquals(room:getCardArea(weapon.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(robbed.id), Card.DiscardPile)
    lu.assertFalse(Fk.skills[id("wu028_1")]:canUse(han))
  end)
end
function T:testDianjunPaysHealthAndSealsSecondConversion()
  run(function(room, zhang, to, ally)
    general(room, zhang, "shu054")
    local material = card(room, zhang, "ziqiao__jink")
    local hp, victimHp = zhang.hp, to.hp
    fixture.withSkillRequests(room, id("shu054_2"), { askToChoice = function() return "Cancel" end }, function()
      playSkill(room, zhang, id("shu054_1"), { to }, { material.id })
    end)
    lu.assertEquals(zhang.hp, hp - 1)
    lu.assertEquals(to.hp, victimHp - 1)
    lu.assertEquals(zhang:getMark("ziqiao_dianjun-turn"), 1)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
    assert(E.exchange(room, { player = zhang }, { player = ally }))
    lu.assertEquals(zhang:getMark("ziqiao_dianjun-turn"), 0)
    lu.assertEquals(ally:getMark("ziqiao_dianjun-turn"), 1)
  end)
end
function T:testKangruiChangesNextDamageAndThenMaxHandBase()
  run(function(room, actor, zhang, victim)
    general(room, zhang, "shu054")
    local base, hp = actor:getMaxCards(), victim.hp
    local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local function getState(mark)
      return table.find(Status.forPlayer(actor), function(state) return state.id == mark end)
    end
    fixture.withSkillRequests(room, id("shu054_2"), { askToChoice = function() return "ziqiao_kangrui_damage" end }, function()
      room:loseHp(actor, 1, "test")
      lu.assertEquals(actor:getMark("ziqiao_kangrui_limit-turn"), 0)
      local damage = getState("ziqiao_kangrui_damage-turn")
      lu.assertEquals(damage.value, "加伤")
      lu.assertEquals(damage.description, "下次造成的伤害+1，然后手牌上限为0。")
      lu.assertNil(getState("ziqiao_kangrui_limit-turn"))
      room:damage { from = actor, to = victim, damage = 1 }
    end)
    lu.assertEquals(victim.hp, hp - 2)
    lu.assertEquals(actor:getMark("ziqiao_kangrui_limit-turn"), 1)
    lu.assertNil(getState("ziqiao_kangrui_damage-turn"))
    lu.assertNil(getState("ziqiao_kangrui_limit-turn"))
    local limit = getState("hand_limit")
    lu.assertEquals(limit.value, "0")
    lu.assertStrContains(limit.description, "抗锐")
    lu.assertTrue(actor:getMaxCards() < base)
  end)
end
function T:testXieweiPlacesPhysicalBaitAndMovesWithGuanhai()
  run(function(room, guan, to, ally)
    general(room, guan, "qun139")
    local material = card(room, guan, "ziqiao__jink")
    local hp = to.hp
    playSkill(room, guan, id("qun139_1"), { to }, { material.id }, "slash")
    lu.assertEquals(guan:getPile("ziqiao_nu_er"), { material.id })
    lu.assertEquals(to.hp, hp - 1)
    lu.assertEquals(guan:getMark("ziqiao_xiewei_slash-round"), 1)
    lu.assertNotNil(E.exchange(room, { player = guan }, { player = ally }))
    lu.assertEquals(ally:getPile("ziqiao_nu_er"), { material.id })
    lu.assertEquals(#guan:getPile("ziqiao_nu_er"), 0)
    lu.assertEquals(guan:getMark("ziqiao_xiewei_slash-round"), 0)
    lu.assertEquals(ally:getMark("ziqiao_xiewei_slash-round"), 1)
    lu.assertEquals(ally:getMark("ziqiao_xiewei_jink-round"), 0)
  end)
end
function T:testJinuGivesHandlyCardsAndSurvivesExchange()
  run(function(room, meng, ally, other)
    general(room, meng, "jin076")
    local stored = card(room, meng, "ziqiao__jink")
    ally:addBuddy(meng)
    local moveByCard, original = nil, room.notifyMoveCards
    function room:notifyMoveCards(players, moves, eventId)
      for _, move in ipairs(moves) do
        if move.specialName == "$ziqiao_nu_jinu" then moveByCard = move end
      end
      return original(self, players, moves, eventId)
    end
    fixture.withSkillRequests(room, id("jin076_1"), { askToCards = function() return { stored.id } end }, function()
      room.logic:trigger(fk.EventPhaseStart, meng, { phase = Player.Finish })
    end)
    lu.assertTrue(table.contains(meng:getHandlyIds(true), stored.id))
    lu.assertEquals(meng:getPile("$ziqiao_nu_jinu"), { stored.id })
    lu.assertTrue(meng:cardVisible(stored.id))
    lu.assertFalse(ally:cardVisible(stored.id))
    lu.assertFalse(other:cardVisible(stored.id))
    lu.assertNotNil(moveByCard)
    lu.assertFalse(ally:cardVisible(stored.id, moveByCard))
    lu.assertNotNil(E.exchange(room, { player = meng }, { player = ally }))
    lu.assertTrue(table.contains(ally:getHandlyIds(true), stored.id))
    lu.assertEquals(ally:getPile("$ziqiao_nu_jinu"), { stored.id })
    lu.assertTrue(ally:cardVisible(stored.id))
    lu.assertFalse(meng:cardVisible(stored.id, moveByCard))
    room.notifyMoveCards = original
  end)
end
function T:testShizhongSingleTargetStillDrawsOnce()
  run(function(room, li, target)
    general(room, li, "jin067")
    local n = li:getHandcardNum()
    fixture.withSkillRequests(room, id("jin067_2"), { askToSkillInvoke = function() return true end }, function()
      for _ = 1, 2 do room:useCard { from = li, tos = { target }, card = Fk:cloneCard("ziqiao__slash") } end
    end)
    lu.assertEquals(li:getHandcardNum(), n + 1)
  end)
end
function T:testShanjiUsesTheCardsActuallyDiscardedAfterWanwei()
  run(function(room, he, target, bian)
    general(room, he, "wu048")
    fixture.installDualGenerals(room, bian, {
      main = "ziqiao_heg__wei022", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    room:setPlayerProperty(target, "kingdom", "wei")
    local name = id("wu048_1")
    for _, replacementIsJink in ipairs({ false, true }) do
      local selected = card(room, target, replacementIsJink and "ziqiao__slash" or "ziqiao__jink").id
      local replacement = card(room, bian, replacementIsJink and "ziqiao__jink" or "ziqiao__slash").id
      local cost = card(room, he, "ziqiao__slash").id
      runTurnWindow(room, he, "ziqiao_test_shanji_wanwei_" .. tostring(replacementIsJink), function()
        local old = card(room, target, "ziqiao__peach").id
        room:throwCard(old, "test", target, target)
        local obtains = 0
        fixture.withSkillRequests(room, id("wei022_1"), {
          askToCards = function() return { replacement } end,
        }, function()
          fixture.withSkillRequests(room, name, {
            askToChooseCard = function(_, _, params)
              if params.target == target then return selected end
              obtains = obtains + 1
              return old
            end,
          }, function() playSkill(room, he, name, { target }, { cost }) end)
        end)
        lu.assertIs(room:getCardOwner(selected), target)
        lu.assertEquals(room:getCardArea(replacement), Card.DiscardPile)
        lu.assertEquals(obtains, replacementIsJink and 1 or 0)
        lu.assertEquals(room:getCardOwner(old) == he, replacementIsJink)
      end, nil, Player.Play)
    end
  end)
end

function T:testHuajiaCountsTwoDanyangInstancesOnOnePlayerOnce()
  run(function(room, he, other)
    general(room, he, "wu048")
    grant(other, "danyang_qingjin", "main")
    grant(other, "danyang_qingjin", "deputy")
    local weapon = room:printCard("ziqiao__spear", Card.Spade, 11)
    local base = he:getMaxCards()
    room:moveCardTo(weapon, Card.PlayerEquip, other, fk.ReasonPut)
    lu.assertEquals(he:getMaxCards(), base + 1)
  end)
end

function T:testYuexianRejectsOldJinkAndAcceptsDrawnJinkInNextUse()
  run(function(room, zhang, to)
    general(room, zhang, "shu036")
    local old = card(room, to, "ziqiao__jink")
    local hp = to.hp
    local n = 0
    fixture.withSkillRequests(room, id("shu036_1"), {
      askToChoice = function(_, who, params)
        lu.assertTrue(who == zhang)
        lu.assertEquals(params.prompt, "#ziqiao_yuexian-choice::" .. to.id)
        lu.assertStrContains(Fk:translate("#ziqiao_yuexian-choice"), "只能用因此摸到的牌响应")
        n = n + 1
        return n == 1 and "0" or "1"
      end,
    }, function()
      FkTest.setNextReplies(to, { { card = old.id } })
      room:useCard { from = zhang, tos = { to }, card = Fk:cloneCard("ziqiao__slash") }
      lu.assertEquals(to.hp, hp - 1)
      lu.assertEquals(room:getCardArea(old.id), Card.PlayerHand)
      local fresh = room:printCard("ziqiao__jink", Card.Heart, 9)
      room:moveCards { ids = { fresh.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
      FkTest.setNextReplies(to, { { card = fresh.id } })
      room:useCard { from = zhang, tos = { to }, card = Fk:cloneCard("ziqiao__slash") }
      lu.assertEquals(to.hp, hp - 1)
      lu.assertEquals(room:getCardArea(fresh.id), Card.DiscardPile)
    end)
    lu.assertEquals(n, 2)
  end)
end
function T:testHuanjiaBorrowsWeaponAndReturnsOnlyToEmptySlot()
  run(function(room, gao, target)
    general(room, gao, "qun029")
    local sword = room:printCard("ziqiao__spear", Card.Spade, 12)
    room:moveCardIntoEquip(target, sword.id)
    local asks = 0
    fixture.withSkillRequests(room, id("qun029_2"), {
      askToSkillInvoke = function() asks = asks + 1; return true end,
      askToChooseCard = function() return sword.id end,
    }, function()
      room:useCard { from = gao, tos = { target }, card = Fk:cloneCard("ziqiao__slash") }
    end)
    lu.assertEquals(asks, 1)
    lu.assertTrue(room:getCardOwner(sword.id) == target)
    lu.assertEquals(room:getCardArea(sword.id), Card.PlayerEquip)
  end)
end
function T:testHubaoqiFirstSlashOffersOnePhysicalFollowup()
  run(function(room, cao, target, ally)
    general(room, cao, "wei034")
    grant(ally, "hubaoqi")
    local slash = card(room, ally, "ziqiao__slash")
    local hp, n = target.hp, ally:getHandcardNum()
    local used = 0
    room:throwCard(target:getCardIds("h"), "test", target, target)
    fixture.withSkillRequests(room, "ziqiao__retinue_skill_hubaoqi", {
      askToUseCard = function(_, actor)
        lu.assertTrue(actor == ally)
        used = used + 1
        return { from = ally, tos = { target }, card = slash }
      end,
    }, function()
      for _ = 1, 2 do room:useCard { from = ally, tos = { target }, card = Fk:cloneCard("ziqiao__slash"), extraUse = true } end
    end)
    lu.assertEquals(used, 1)
    lu.assertEquals(ally:getHandcardNum(), n)
    lu.assertEquals(target.hp, hp - 3)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
  end)
end
function T:testJiefanweiEachCopyWorksOnceAndMustHealWounded()
  run(function(room, p, to)
    local name = "ziqiao__retinue_skill_jiefanwei"
    grant(p, "jiefanwei", "main")
    grant(p, "jiefanwei", "deputy")
    lu.assertFalse(Fk.skills[name]:targetFilter(p, to, {}, {}, nil))
    to.hp = to.maxHp - 2
    for _ = 1, 2 do
      lu.assertTrue(Fk.skills[name]:canUse(p))
      local a, b = card(room, p, "ziqiao__slash"), card(room, p, "ziqiao__slash")
      playSkill(room, p, name, { to }, { a.id, b.id })
    end
    lu.assertEquals(to.hp, to.maxHp)
    lu.assertFalse(Fk.skills[name]:canUse(p))
  end)
end
function T:testYangfengUsesLordFactionAndSharesWeaponWithoutMovingIt()
  run(function(room, yang, friend, victim)
    general(room, yang, "han043")
    local Y = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.bajia"
    local sword = room:printCard("ziqiao__chixiao_sword", Card.Spade, 2)
    room:moveCardIntoEquip(victim, sword.id)
    yang:hideGeneral(false)
    fixture.withSkillRequests(room, id("han043_1"), {
      askToChoosePlayers = function() return { victim } end,
      askToChooseCard = function() return sword.id end,
    }, function() yang:revealGeneral(false) end)
    lu.assertTrue(room:getCardOwner(sword.id) == yang)
    lu.assertEquals(Y.lordKingdoms(yang), { "han" })
    lu.assertEquals(#friend:getEquipments(Card.SubtypeWeapon), 0)
    lu.assertEquals(friend:getAttackRange(), sword:getAttackRange(friend))
    local sk = sword:getEquipSkills(friend)[1]
    lu.assertTrue(friend:hasSkill(sk))
    room:throwCard(sword, "test", yang, yang)
    lu.assertFalse(friend:hasSkill(sk))
  end)
end


function T:testYouqueTieDiscardsBothHigherHandsWithoutThunderSlash()
  run(function(room, guan, to)
    general(room, guan, "qun139")
    room:throwCard(guan:getCardIds("h"), "test", guan, guan)
    room:throwCard(to:getCardIds("h"), "test", to, to)
    local bait = card(room, guan, "ziqiao__slash", Card.Club, 7)
    local mine = card(room, guan, "ziqiao__slash", Card.Spade, 13)
    local his = card(room, to, "ziqiao__slash", Card.Heart, 13)
    local seven = card(room, to, "ziqiao__slash", Card.Diamond, 7)
    guan:addToPile("ziqiao_nu_er", bait, true, "test")
    FkTest.setNextReplies(to, { FkTest.ReplyChooseCards({ seven.id }) })
    local hp1, hp2 = guan.hp, to.hp
    playSkill(room, guan, id("qun139_2"), { to }, { bait.id })
    for _, c in ipairs({ bait, seven, mine, his }) do lu.assertEquals(room:getCardArea(c.id), Card.DiscardPile) end
    lu.assertEquals(guan.hp, hp1)
    lu.assertEquals(to.hp, hp2)
  end)
end
function T:testTijunReplacesExistingWeaponAndChangesOnlyThatPhase()
  run(function(room, li, target)
    general(room, li, "jin067")
    local old = card(room, target, "ziqiao__spear")
    local new = card(room, li, "ziqiao__blade")
    room:moveCardIntoEquip(target, old.id)
    local data = { phase = Player.Judge }
    fixture.withSkillRequests(room, id("jin067_1"), {
      askToSkillInvoke = function() return true end,
      askToChooseCard = function() return new.id end,
      askToChoosePlayers = function() return { target } end,
    }, function() room.logic:trigger(fk.EventPhaseChanging, li, data) end)
    lu.assertEquals(data.phase, Player.Play)
    lu.assertTrue(room:getCardOwner(new.id) == target)
    lu.assertEquals(room:getCardArea(new.id), Card.PlayerEquip)
    lu.assertEquals(room:getCardArea(old.id), Card.DiscardPile)
  end)
end
function T:testJinuBlackJinkJudgesAndTianshuDrawsOnSecondColor()
  run(function(room, meng, to)
    general(room, meng, "jin076")
    local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local function color()
      return table.find(Status.forPlayer(meng), function(item) return item.id == Status.tianshuLast end).value
    end
    lu.assertEquals(color(), "未判定")
    local jink = card(room, meng, "ziqiao__jink")
    fixture.withSkillRequests(room, id("jin076_1"), { askToCards = function() return { jink.id } end }, function()
      room.logic:trigger(fk.EventPhaseStart, meng, { phase = Player.Finish })
    end)
    local function topBlack()
      local c = room:printCard("ziqiao__slash", Card.Club, 3)
      room:moveCards { ids = { c.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
      return c
    end
    topBlack()
    room:judge { who = to, reason = "test" }
    lu.assertEquals(color(), "黑色")
    local nextJudge = topBlack()
    local n = meng:getHandcardNum()
    fixture.withSkillRequests(room, id("jin076_2"), { askToSkillInvoke = function() return true end }, function()
      room:responseCard { from = meng, card = jink }
    end)
    lu.assertEquals(room:getCardArea(nextJudge.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
    lu.assertEquals(meng:getHandcardNum(), n + 1)
    local red = room:printCard("ziqiao__slash", Card.Heart, 3)
    room:moveCards { ids = { red.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    room:judge { who = to, reason = "test" }
    lu.assertEquals(color(), "红色")
  end)
end
function T:testEightDiagramCannotProvideFreeJinkAgainstYuexian()
  run(function(room, zhang, target)
    general(room, zhang, "shu036")
    local armour = card(room, target, "ziqiao__eight_diagram")
    room:moveCardIntoEquip(target, armour.id)
    local red = room:printCard("ziqiao__slash", Card.Heart, 12)
    room:moveCards { ids = { red.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    local hp, invoked = target.hp, 0
    fixture.withSkillRequests(room, id("shu036_1"), { askToChoice = function() return "0" end }, function()
      fixture.withSkillRequests(room, "ziqiao__eight_diagram_skill", { askToSkillInvoke = function() invoked = invoked + 1; return true end }, function()
        room:useCard { from = zhang, tos = { target }, card = Fk:cloneCard("ziqiao__slash") }
      end)
    end)
    lu.assertEquals(target.hp, hp - 1)
    lu.assertEquals(invoked, 0)
    lu.assertEquals(room:getCardArea(red.id), Card.DrawPile)
  end)
end


function T:testDanyangCopiesRememberEachTargetIndependently()
  run(function(room, p, ally)
    grant(p, "danyang_qingjin")
    grant(p, "danyang_qingjin", "deputy")
    grant(ally, "danyang_qingjin")
    local before = p:getHandcardNum()
    local function use()
      room:useCard { from = p, tos = { ally }, card = Fk:cloneCard("ziqiao__peach"), extraUse = true }
    end
    ally.hp = 1
    use()
    lu.assertEquals(p:getHandcardNum(), before + 2)
    use()
    lu.assertEquals(p:getHandcardNum(), before + 2)
    grant(p, "danyang_qingjin")
    use()
    lu.assertEquals(p:getHandcardNum(), before + 3)
  end)
end

function T:testXianzhenyingTwoCopiesPayTwoSeparateLegalCards()
  run(function(room, p, target)
    local name = "ziqiao__retinue_skill_xianzhenying"
    grant(p, "xianzhenying")
    grant(p, "xianzhenying", "deputy")
    local peach, wine = card(room, p, "ziqiao__peach"), card(room, p, "ziqiao__analeptic")
    local jink = card(room, p, "ziqiao__jink")
    local offered, hp = 0, target.hp
    room:throwCard(target:getCardIds("h"), "test", target, target)
    fixture.withSkillRequests(room, name, {
      askToDiscard = function(_, actor, params)
        local cost = offered == 0 and peach or wine
        local pattern = Exppattern:Parse(params.pattern)
        lu.assertTrue(pattern:match(cost))
        lu.assertFalse(pattern:match(jink))
        offered = offered + 1
        return { cost.id }
      end,
    }, function()
      room:useCard { from = p, tos = { target }, card = Fk:cloneCard("ziqiao__slash") }
    end)
    lu.assertEquals(offered, 2)
    lu.assertEquals(hp - target.hp, 3)
    lu.assertEquals(room:getCardArea(peach.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(wine.id), Card.DiscardPile)
  end)
end

function T:testBajiaLordAssignmentsIncludeSecondGenerationAndWild()
  run(function(room, p)
    local Y = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.bajia"
    local cases = {
      { "ziqiao__sihai_liuqian", "han" }, { "ziqiao__zhoujun_lingbingyin", "wei" },
      { "ziqiao__jinxiu_zhengpao", "shu" }, { "ziqiao__feiyun_gaihai", "wu" },
      { "ziqiao__shenshou_sizhao", "qun" }, { "ziqiao__xuehai_mowangzun", "qun" },
      { "ziqiao__zouyu_fan", "jin" }, { "ziqiao__xuwang_zhimian", "wild" },
    }
    for _, spec in ipairs(cases) do
      local eq = room:printCard(spec[1], Card.Spade, 3)
      room:moveCardIntoEquip(p, eq.id)
      room:setPlayerMark(p, Y.mark, { eq.id })
      lu.assertEquals(Y.lordKingdoms(p), { spec[2] })
      room:throwCard(eq, "test", p, p)
    end
  end)
end


function T:testDuruiBoostsSlashAgainstOnlyWoundedSurvivor()
  run(function(room, cao, victim, ally)
    general(room, cao, "wei061")
    room:throwCard(victim:getCardIds("h"), "test", victim, victim)
    room:setPlayerProperty(victim, "maxHp", 6)
    victim.hp = 6
    local asked = 0
    fixture.withSkillRequests(room, id("wei061_1"), {
      askToUseVirtualCard = function(_, p)
        asked = asked + 1
        local slash = Fk:cloneCard("ziqiao__slash")
        slash.skillName = id("wei061_1")
        return { from = p, tos = { victim }, card = slash, extraUse = true }
      end,
    }, function()
      runTurnWindow(room, ally, "ziqiao_test_nu_durui_turn", function()
        room:damage { from = ally, to = victim, damage = 2 }
      end)
    end)
    lu.assertEquals(asked, 1)
    lu.assertEquals(victim.hp, 2)
  end)
end

function T:testShizhongAddsTargetAndDrawsForDifferentBoardSizes()
  run(function(room, li, first, extra)
    general(room, li, "jin067")
    local spear = card(room, li, "ziqiao__spear")
    room:moveCardIntoEquip(li, spear.id)
    local axe = card(room, extra, "ziqiao__axe")
    room:moveCardIntoEquip(extra, axe.id)
    local count, hp1, hp2 = li:getHandcardNum(), first.hp, extra.hp
    for _, to in ipairs({ first, extra }) do room:throwCard(to:getCardIds("h"), "test", to, to) end
    fixture.withSkillRequests(room, id("jin067_2"), {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function(_, _, params)
        lu.assertTrue(table.contains(params.targets, extra))
        return { extra }
      end,
    }, function()
      room:useCard { from = li, tos = { first }, card = Fk:cloneCard("ziqiao__slash") }
    end)
    lu.assertEquals(first.hp, hp1 - 1)
    lu.assertEquals(extra.hp, hp2 - 1)
    lu.assertEquals(li:getHandcardNum(), count + 2)
  end)
end

function T:testJiefanweiRefreshesGongqiForASecondUse()
  run(function(room, han)
    general(room, han, "wu028")
    grant(han, "jiefanwei")
    local gongqi, jiefan = id("wu028_1"), "ziqiao__retinue_skill_jiefanwei"
    local base = han:getAttackRange()
    playSkill(room, han, gongqi, {}, { card(room, han, "ziqiao__slash").id })
    local a, b = card(room, han, "ziqiao__slash"), card(room, han, "ziqiao__slash")
    han.hp = han.maxHp - 1
    fixture.withSkillRequests(room, jiefan, {
      askToChoice = function(_, _, params)
        lu.assertTrue(table.contains(params.choices, gongqi))
        return gongqi
      end,
    }, function() playSkill(room, han, jiefan, { han }, { a.id, b.id }) end)
    lu.assertEquals(han:usedSkillTimes(gongqi, Player.HistoryPhase), 0)
    playSkill(room, han, gongqi, {}, { card(room, han, "ziqiao__slash").id })
    lu.assertEquals(han:getAttackRange(), base + 8)
  end)
end

function T:testJiefanweiRestoresOneQingzhouInstanceAndPublishesItsCount()
  run(function(room, p, target)
    local jiefan, qingzhou = "ziqiao__retinue_skill_jiefanwei", "ziqiao__retinue_skill_qingzhou_jingrui"
    grant(p, "jiefanwei")
    grant(p, "qingzhou_jingrui", "main")
    grant(p, "qingzhou_jingrui", "deputy")
    for _, player in ipairs(room.players) do room:throwCard(player:getCardIds("h"), "test", player, player) end
    for _ = 1, 2 do playSkill(room, p, qingzhou, { target }, {}) end
    lu.assertEquals(PhaseUses.publicUsedList(p, qingzhou), { 1, 1 })
    lu.assertFalse(Fk.skills[qingzhou]:canUse(p))

    p.hp = p.maxHp - 1
    fixture.withSkillRequests(room, jiefan, {
      askToChoice = function(_, _, params)
        lu.assertTrue(table.contains(params.choices, qingzhou))
        return qingzhou
      end,
    }, function()
      playSkill(room, p, jiefan, { p }, { card(room, p, "ziqiao__slash").id, card(room, p, "ziqiao__slash").id })
    end)
    lu.assertEquals(p.hp, p.maxHp)
    lu.assertEquals(PhaseUses.publicUsedList(p, qingzhou), { 0, 1 })
    lu.assertTrue(Fk.skills[qingzhou]:canUse(p))
    playSkill(room, p, qingzhou, { target }, {})
    lu.assertEquals(PhaseUses.publicUsedList(p, qingzhou), { 1, 1 })
    lu.assertFalse(Fk.skills[qingzhou]:canUse(p))
  end)
end

function T:testSizhenJinkResponseAllowsDistantSlashAtPhaseEnd()
  run(function(room, cao, current, _, far)
    general(room, cao, "wei034")
    local jink = card(room, cao, "ziqiao__jink")
    room:throwCard(far:getCardIds("h"), "test", far, far)
    local hp, asked = far.hp, 0
    lu.assertFalse(cao:inMyAttackRange(far))
    fixture.withSkillRequests(room, id("wei034_1"), {
      askToUseVirtualCard = function(_, p)
        asked = asked + 1
        local slash = Fk:cloneCard("ziqiao__slash")
        slash.skillName = id("wei034_1")
        return { from = p, tos = { far }, card = slash }
      end,
    }, function()
      runTurnWindow(room, current, "ziqiao_test_nu_sizhen_jink", function()
        FkTest.setNextReplies(cao, { { card = jink.id } })
        room:useCard { from = current, tos = { cao }, card = Fk:cloneCard("ziqiao__slash") }
        lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
      end)
    end)
    lu.assertEquals(asked, 1)
    lu.assertEquals(far.hp, hp - 1)
  end)
end

function T:testSizhenRequestKeepsTianyiStatusAndOrdinarySlashCounts()
  local clientRoom = __dofile("../../../tests/support/client_room.lua")
  local policy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
  local skill, tianyi = id("wei034_1"), "ziqiao_wu012_tianyi_win-turn"
  run(function(room, taishi, cao, victim)
    fixture.installDualGenerals(room, taishi, {
      main = "ziqiao_heg__wu012", deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    fixture.installDualGenerals(room, cao, {
      main = "ziqiao_test__wei_1", deputy = "ziqiao_heg__wei034", kingdom = "wei",
    })
    room:setPlayerMark(taishi, tianyi, 1)
    local jink = card(room, cao, "ziqiao__jink")
    local slash = card(room, taishi, "ziqiao__slash")
    room:throwCard(victim:getCardIds("h"), "test", victim, victim)
    FkTest.setNextReplies(cao, { FkTest.ReplyCard(jink, {}) })
    room:useCard(room:handleUseCardReply(taishi, { card = slash.id, targets = { cao.id } }))
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)

    local asked, hp = false, victim.hp
    fixture.withSkillRequests(room, "virtual_viewas", {
      askToUseActiveSkill = function(self, player, params, original)
        if params.extra_data.skillName ~= skill then return original(self, player, params) end
        lu.assertIs(player, cao)
        lu.assertTrue(params.extra_data.bypass_times)
        clientRoom.run(room, function(players)
          local active, requester = players[taishi.seat], players[cao.seat]
          local board = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
          board.players = players
          local handler = board.request_handlers.AskForUseActiveSkill:new(requester, {
            params.skill_name, params.prompt, params.cancelable, params.extra_data,
          })
          -- 模拟询问已到达、标记通知尚未到达。
          requester:setMark(policy.POLICY_MARK, 0)
          local previous = ClientInstance.current_request_handler
          ClientInstance.current_request_handler = handler
          local ok, err = pcall(function()
            local virtual = Fk:cloneCard("ziqiao__slash")
            lu.assertEquals(policy.activePolicy(Fk:currentRoom(), requester, virtual).kind, policy.KIND_BYPASS_DISTANCE)
            lu.assertNil(policy.activePolicy(Fk:currentRoom(), active, virtual))
            local state = table.find(board:skillStates(active.id), function(entry) return entry.id == "slash_count" end)
            lu.assertEquals(state.value, "1/2")
            lu.assertEquals(state.description, "用杀次数 1\n天义 上限+1")
          end)
          ClientInstance.current_request_handler = previous
          assert(ok, err)
        end)
        asked = true
        FkTest.setNextReplies(cao, { FkTest.ReplyUseSkill("virtual_viewas", { victim }, {}) })
        return original(self, player, params)
      end,
    }, function()
      room.logic:trigger(fk.EventPhaseEnd, taishi, PhaseData:new { who = taishi, phase = Player.Play })
    end)
    lu.assertTrue(asked)
    lu.assertEquals(victim.hp, hp - 1)
    for _, scope in ipairs({ Player.HistoryPhase, Player.HistoryTurn }) do
      lu.assertEquals(taishi:usedCardTimes("slash", scope), 1)
      lu.assertEquals(cao:usedCardTimes("slash", scope), 0)
    end
  end)
end

function T:testSuweiJudgesTwiceUsesTwoColorsAgainstDistantCurrentPlayer()
  run(function(room, p, _, _, current)
    local name = "ziqiao__retinue_skill_suwei_zhongjun"
    grant(p, "suwei_zhongjun")
    room:throwCard(current:getCardIds("h"), "test", current, current)
    local hp = current.hp
    lu.assertFalse(p:inMyAttackRange(current))
    fixture.withSkillRequests(room, name, { askToSkillInvoke = function() return true end }, function()
      runTurnWindow(room, current, "ziqiao_test_nu_suwei_turn", function()
        for _, equip in ipairs({ "ziqiao__eight_diagram", "ziqiao__dark_armor" }) do
          room:useCard { from = p, tos = { p }, card = card(room, p, equip) }
        end
        local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
        local count = table.find(status.forPlayer(p), function(item) return item.id == "card_count" end)
        lu.assertEquals(count.value, "2")
        for _, suit in ipairs({ Card.Heart, Card.Club }) do
          local judge = room:printCard("ziqiao__jink", suit, 3)
          room:moveCards { ids = { judge.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
        end
      end)
    end)
    lu.assertEquals(current.hp, hp - 2)
  end)
end


function T:testHuanjiaReturnsBothSaddlesAfterBorrowedDualMountWasReplaced()
  run(function(room, gao, other)
    general(room, gao, "qun029")
    local mount = room:printCard("ziqiao__liulongcanjia", Card.Heart, 13)
    local attack = room:printCard("ziqiao__chitu", Card.Heart, 5)
    local defense = room:printCard("ziqiao__jueying", Card.Spade, 5)
    local Placement = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mount_placement"
    local prior = room:printCard("ziqiao__zixing", Card.Diamond, 13)
    Placement.put(room, gao, prior.id, "test")
    room:moveCardIntoEquip(other, mount.id)
    room:throwCard(other:getCardIds("h"), "test", other, other)
    local damage, exchanged = room.damage, false
    room.damage = function(self, data)
      if data.to == other and not exchanged then
        exchanged = true
        lu.assertTrue(room:getCardOwner(mount.id) == gao)
        lu.assertEquals(room:getCardArea(prior.id), Card.DiscardPile)
        Placement.put(room, gao, attack.id, "test")
        Placement.put(room, gao, defense.id, "test")
      end
      return damage(self, data)
    end
    fixture.withSkillRequests(room, id("qun029_2"), {
      askToSkillInvoke = function() return true end,
      askToChooseCard = function() return mount.id end,
    }, function()
      room:useCard { from = gao, tos = { other }, card = Fk:cloneCard("ziqiao__slash") }
    end)
    room.damage = damage
    lu.assertTrue(exchanged)
    lu.assertEquals(room:getCardArea(mount.id), Card.DiscardPile)
    lu.assertTrue(room:getCardOwner(attack.id) == other)
    lu.assertTrue(room:getCardOwner(defense.id) == other)
  end)
end


local bajia = id("han043_1")
local Yu = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.bajia"
local function pickYu(room, yang, owner, equip, deputy)
  if (deputy and yang.deputyGeneral or yang.general) ~= "anjiang" then yang:hideGeneral(deputy == true) end
  fixture.withSkillRequests(room, bajia, {
    askToChoosePlayers = function() return { owner } end,
    askToChooseCard = function() return equip.id end,
  }, function() yang:revealGeneral(deputy == true) end)
  lu.assertTrue(table.contains(yang:getTableMark(Yu.mark), equip.id))
end

local function withBajiaReveal(room, yang, accept, fn)
  local original, asks = room.askToSkillInvoke, 0
  room.askToSkillInvoke = function(self, actor, params)
    local sk = Fk.skills[params.skill_name]
    if actor == yang and sk and sk:getSkeleton().name == bajia then
      asks = asks + 1
      return accept
    end
    return original(self, actor, params)
  end
  fn()
  room.askToSkillInvoke = original
  return asks
end

local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local function owned(player)
  return table.find(Status.forPlayer(player), function(entry) return entry.action == "derivedSkills" end)
end

function T:testBajiaSharesOwnedLabelWithGeneralAndEquipmentSkills()
  run(function(room, yang, ally, source, enemy)
    general(room, yang, "han043")
    local clientRoom = __dofile("../../../tests/support/client_room.lua")
    lu.assertTrue(Status.watches(Yu.mark))
    lu.assertTrue(Status.watchesSkill(bajia))
    local horse = room:printCard("ziqiao__chitu", Card.Heart, 5)
    local sword = room:printCard("ziqiao__qinggang_sword", Card.Spade, 6)
    room:moveCardIntoEquip(source, horse.id)
    room:moveCardIntoEquip(source, sword.id)
    pickYu(room, yang, source, horse)
    lu.assertEquals(owned(ally).value, "赤兔")
    pickYu(room, yang, source, sword)
    clientRoom.run(room, function(players)
      local label = owned(players[ally.seat])
      lu.assertEquals({label.title, label.value}, {"拥有", "赤兔 青釭剑"})
      for i, card in ipairs({horse, sword}) do
        local row = label.skills[i]
        lu.assertEquals(row.description, Fk:getDescription(card.name))
        lu.assertStrContains(row.heading, Fk:translate("seat#" .. yang.seat) .. "〖拔驾〗")
      end
      lu.assertNil(owned(players[yang.seat]))
      lu.assertNil(owned(players[enemy.seat]))
    end)
    room:handleAddLoseSkills(ally, "ziqiao__skill_shu003_1", nil, false, true)
    lu.assertEquals(owned(ally).value, "衍生技能×3")
    room:throwCard(horse, "test", yang, yang)
    lu.assertEquals(owned(ally).value, "咆哮 青釭剑")
    room:throwCard(sword, "test", yang, yang)
    lu.assertEquals(owned(ally).value, "咆哮")
  end)
end

function T:testExtraEquipmentSkillsUseCardNamesWithoutCountingPhysicalEquipment()
  run(function(room, p)
    for _, name in ipairs({ "ziqiao__chitu", "ziqiao__qinggang_sword", "ziqiao__zixing", "ziqiao__luminous_pearl" }) do
      local card = room:printCard(name, Card.Heart, 5)
      local skill = card:getEquipSkills(p)[1].name
      room:moveCardIntoEquip(p, card.id)
      lu.assertNil(owned(p))
      room:throwCard(card, "test", p, p)
      room:handleAddLoseSkills(p, skill, "ziqiao__skill_shu003_1", false, true)
      local label = owned(p)
      lu.assertEquals(label.value, Fk:translate(name))
      lu.assertEquals(label.skills[1].description, Fk:getDescription(name))
      lu.assertStrContains(label.skills[1].heading, "自己的〖咆哮〗")
      room:handleAddLoseSkills(p, "-" .. skill, "ziqiao__skill_shu003_1", false, true)
      lu.assertNil(owned(p))
    end
  end)
end

function T:testDirectEquipmentAndVirtualEquipmentMergeSources()
  run(function(room, p)
    room:handleAddLoseSkills(p, "ziqiao__eight_diagram_skill", nil, false, true)
    lu.assertEquals(owned(p).value, "八卦阵")
    lu.assertStrContains(owned(p).skills[1].heading, "直接获得")
    room:handleAddLoseSkills(p, "ziqiao__skill_shu011_1", nil, false, true)
    local entry = owned(p)
    lu.assertEquals(#entry.skills, 2)
    lu.assertStrContains(entry.skills[1].heading, "自己的〖八阵〗")
    lu.assertStrContains(entry.skills[1].heading, "另有直接获得")
    room:handleAddLoseSkills(p, "-ziqiao__skill_shu011_1", nil, false, true)
    lu.assertEquals(owned(p).value, "八卦阵")
    room:handleAddLoseSkills(p, "-ziqiao__eight_diagram_skill", nil, false, true)
    lu.assertNil(owned(p))
  end)
end

function T:testBajiaYuPersistsAndBothSharedEffectsRequireShownEffectiveSkill()
  run(function(room, yang, ally, source, enemy)
    general(room, yang, "han043")
    local shu = room.players[5]
    room:setPlayerProperty(shu, "kingdom", "shu")
    local sword = room:printCard("ziqiao__chixiao_sword", Card.Heart, 9)
    local armour = room:printCard("ziqiao__jinxiu_zhengpao", Card.Spade, 2)
    room:moveCardIntoEquip(source, sword.id)
    room:moveCardIntoEquip(source, armour.id)
    pickYu(room, yang, source, sword)
    local function check(active, both)
      local use = UseCardData:new { from = yang, tos = { enemy }, card = Fk:cloneCard("ziqiao__slash") }
      room.logic:trigger(fk.CardUsing, yang, use)
      lu.assertEquals(table.contains(use.disresponsiveList or {}, ally), active)
      lu.assertFalse(table.contains(use.disresponsiveList or {}, enemy))
      lu.assertEquals(table.contains(use.disresponsiveList or {}, shu), active and both)
      lu.assertEquals(ally:hasSkill(sword:getEquipSkills(ally)[1]), active)
      lu.assertEquals(ally:hasSkill(armour:getEquipSkills(ally)[1]), active and both)
      lu.assertEquals(#Yu.cards(yang), both and 2 or 1)
      local entry = owned(ally)
      lu.assertEquals(entry and #entry.skills or 0, active and (both and 2 or 1) or 0)
      if active then lu.assertEquals(entry.skills[1].name, "赤霄剑") end
      lu.assertEquals(sword:getMark("@ziqiao_bajia_yu"), 1)
    end
    check(true, false)
    yang:hideGeneral(false)
    check(false, false)
    fixture.withSkillRequests(room, bajia, {
      askToChoosePlayers = function() return { source } end,
      askToChooseCard = function() return armour.id end,
    }, function() yang:revealGeneral(false) end)
    check(true, true)
    room:invalidateSkill(yang, bajia)
    check(false, true)
    room:validateSkill(yang, bajia)
    check(true, true)
    room:handleAddLoseSkills(yang, "-" .. bajia)
    check(false, true)
    room:handleAddLoseSkills(yang, bajia)
    check(true, true)
    room:handleAddLoseSkills(yang, "-" .. bajia)
    room:moveCardIntoEquip(source, sword.id)
    lu.assertEquals(sword:getMark("@ziqiao_bajia_yu"), 0)
    lu.assertEquals(#Yu.cards(yang), 1)
    lu.assertEquals(#Yu.cards(source), 0)
    room:moveCardIntoEquip(yang, sword.id)
    lu.assertEquals(sword:getMark("@ziqiao_bajia_yu"), 0)
  end)
end

function T:testBajiaHiddenDeputyMayRevealOnLossAndTakeNewYuBeforePayment()
  run(function(room, yang, ally, source)
    fixture.installDualGenerals(room, yang, { main = "ziqiao_test__han_2", deputy = Yu.general, kingdom = "han" })
    local sword = room:printCard("ziqiao__spear", Card.Spade, 12)
    local armour = room:printCard("ziqiao__eight_diagram", Card.Club, 2)
    room:moveCardIntoEquip(source, sword.id)
    room:moveCardIntoEquip(source, armour.id)
    pickYu(room, yang, source, sword, true)
    yang:hideGeneral(true)
    yang:prelightSkill(bajia, true)
    local hp = yang.hp
    runTurnWindow(room, ally, "ziqiao_test_bajia_hidden_deputy", function()
      fixture.withSkillRequests(room, bajia, {
        askToChoosePlayers = function() return { source } end,
        askToChooseCard = function() return armour.id end,
      }, function()
        local asks = withBajiaReveal(room, yang, true, function() room:throwCard(sword, "test", yang, yang) end)
        lu.assertEquals(asks, 1)
      end)
      lu.assertEquals(yang.deputyGeneral, Yu.general)
      lu.assertEquals(yang:getTableMark(Yu.mark), { armour.id })
      lu.assertTrue(ally:hasSkill(armour:getEquipSkills(ally)[1]))
      lu.assertEquals(yang.hp, hp)
    end)
    lu.assertEquals(yang.hp, hp - 1)
    lu.assertEquals(yang.deputyGeneral, "anjiang")
    lu.assertEquals(armour:getMark("@ziqiao_bajia_yu"), 1)
    lu.assertFalse(ally:hasSkill(armour:getEquipSkills(ally)[1]))
  end)
end

function T:testBajiaHiddenDeclineOrInvalidityDoesNotSchedulePayment()
  run(function(room, yang, current, source)
    general(room, yang, "han043")
    local hp = yang.hp
    for i = 1, 2 do
      local equip = room:printCard("ziqiao__spear", Card.Spade, 12)
      room:moveCardIntoEquip(source, equip.id)
      pickYu(room, yang, source, equip)
      yang:hideGeneral(false)
      yang:prelightSkill(bajia, true)
      if i == 2 then room:invalidateSkill(yang, bajia) end
      runTurnWindow(room, current, "ziqiao_test_bajia_pass_" .. i, function()
        local asks = withBajiaReveal(room, yang, false, function() room:throwCard(equip, "test", yang, yang) end)
        lu.assertEquals(asks, i == 1 and 1 or 0)
        lu.assertEquals(equip:getMark("@ziqiao_bajia_yu"), 0)
        lu.assertEquals(yang.general, "anjiang")
      end)
      lu.assertEquals(yang.hp, hp)
    end
  end)
end

function T:testBajiaTwoYuLostInOneMoveOnlyChargeTheirOwner()
  run(function(room, yang, ally, source)
    general(room, yang, "han043")
    local sword = room:printCard("ziqiao__spear", Card.Spade, 12)
    local armour = room:printCard("ziqiao__eight_diagram", Card.Club, 2)
    room:moveCardIntoEquip(source, sword.id)
    room:moveCardIntoEquip(source, armour.id)
    pickYu(room, yang, source, sword)
    pickYu(room, yang, source, armour)
    -- 另一名角色也有自己的「舆」，同一阵营共享装备效果仍各自计算失去。
    local otherYu = room:printCard("ziqiao__chixiao_sword", Card.Heart, 9)
    general(room, ally, "han043")
    room:moveCardIntoEquip(source, otherYu.id)
    pickYu(room, ally, source, otherYu)
    local hp, allyHp = yang.hp, ally.hp
    runTurnWindow(room, ally, "ziqiao_test_bajia_batch_loss", function()
      room:throwCard({ sword.id, armour.id }, "test", yang, yang)
      lu.assertEquals(#Yu.cards(yang), 0)
      lu.assertEquals(yang.hp, hp)
      room:invalidateSkill(yang, bajia)
    end)
    lu.assertEquals(yang.hp, hp - 2)
    lu.assertEquals(yang.general, "anjiang")
    lu.assertEquals(ally.hp, allyHp)
    lu.assertEquals(ally.general, Yu.general)
    lu.assertEquals(ally:getTableMark(Yu.mark), { otherYu.id })
  end)
end

function T:testBajiaTurnEndRevealPaysAtNextPlayersStartPhaseEnd()
  run(function(room, yang, ally, source)
    general(room, yang, "han043")
    local sword = room:printCard("ziqiao__spear", Card.Spade, 12)
    local armour = room:printCard("ziqiao__eight_diagram", Card.Club, 2)
    room:moveCardIntoEquip(source, sword.id)
    room:moveCardIntoEquip(source, armour.id)
    pickYu(room, yang, source, sword)
    yang:hideGeneral(false)
    yang:prelightSkill(bajia, true)
    local hp = yang.hp
    runTurnWindow(room, ally, "ziqiao_test_bajia_turn_end", function()
      fixture.withSkillRequests(room, bajia, {
        askToChoosePlayers = function() return { source } end,
        askToChooseCard = function() return armour.id end,
      }, function()
        local asks = withBajiaReveal(room, yang, true, function() room:throwCard(sword, "test", yang, yang) end)
        lu.assertEquals(asks, 1)
      end)
    end, fk.TurnEnd)
    lu.assertEquals(yang.general, Yu.general)
    lu.assertEquals(yang:getTableMark(Yu.mark), { armour.id })
    lu.assertEquals(yang.hp, hp)
    local function pending()
      return table.find(Status.forPlayer(yang), function(state) return state.id == "ziqiao_bajia_lost" end)
    end
    lu.assertTrue(Status.watches("ziqiao_bajia_lost"))
    lu.assertStrContains(pending().description, "结算1次")
    runTurnWindow(room, source, "ziqiao_test_bajia_outside", function()
      lu.assertEquals(yang.hp, hp)
      lu.assertEquals(yang.general, Yu.general)
    end)
    lu.assertEquals(yang.hp, hp - 1)
    lu.assertEquals(yang.general, "anjiang")
    lu.assertNil(pending())
  end)
end


-- 在原生事件中插入一次嵌套动作，仍由引擎执行两次用牌或整批移动。
local function onceAt(room, name, timing, accepts, action)
  local probe = fk.CreateSkill { name = name }
  local ran = false
  probe:addEffect(timing, {
    global = true,
    can_refresh = function(self, event, target, player, data)
      return not ran and accepts(target, player, data)
    end,
    on_refresh = function(self, event, target, player, data)
      ran = true
      action(data)
    end,
  })
  local installed = probe:createSkill()
  Fk.skills[name] = installed
  room:addSkill(installed)
  return function() return ran end
end

function T:testBajiaLossDuringOwnPlayPaysAtThisPhaseEnd()
  run(function(room, yang, source)
    general(room, yang, "han043")
    local sword = room:printCard("ziqiao__spear", Card.Spade, 12)
    room:moveCardIntoEquip(source, sword.id)
    pickYu(room, yang, source, sword)
    local hp = yang.hp
    runTurnWindow(room, yang, "ziqiao_test_bajia_play", function()
      room:throwCard(sword, "test", yang, yang)
      lu.assertEquals(yang.hp, hp)
      lu.assertEquals(yang.general, Yu.general)
    end, fk.EventPhaseProceeding, Player.Play)
    lu.assertEquals(yang.hp, hp - 1)
    lu.assertEquals(yang.general, "anjiang")
  end)
end

local function checkBajiaBeforeDraw(skip)
  run(function(room, current, yang, source)
    general(room, yang, "han043")
    local sword = room:printCard("ziqiao__spear", Card.Spade, 12)
    room:moveCardIntoEquip(source, sword.id)
    pickYu(room, yang, source, sword)
    local hp = yang.hp
    local name = skip and "ziqiao_test_bajia_skip" or "ziqiao_test_bajia_draw"
    local function at(phase)
      return function(target, p, data) return target == current and p == current and data.phase == phase end
    end
    local lost = onceAt(room, name, fk.EventPhaseChanging, at(Player.Draw), function(data)
      room:throwCard(sword, "test", yang, yang)
      lu.assertEquals(yang.hp, hp)
      lu.assertEquals(yang.general, Yu.general)
      data.skipped = skip
    end)
    local skipped = onceAt(room, name .. "_skipped", fk.EventPhaseSkipped, at(Player.Draw), function() end)
    local played = onceAt(room, name .. "_play", fk.EventPhaseStart, at(Player.Play), function(data)
      lu.assertEquals(yang.hp, skip and hp or hp - 1)
      lu.assertEquals(yang.general, skip and Yu.general or "anjiang")
      data.phase_end = true
    end)
    GameEvent.Turn:create(TurnData:new(current, "game_rule", { Player.Draw, Player.Play })):exec()
    lu.assertTrue(lost() and played())
    lu.assertEquals(skipped(), skip)
    lu.assertEquals(yang.hp, hp - 1)
    lu.assertEquals(yang.general, "anjiang")
  end)
end

function T:testBajiaBeforeDrawPaysAtDrawEnd() checkBajiaBeforeDraw(false) end
function T:testBajiaBeforeSkippedDrawWaitsForPlayEnd() checkBajiaBeforeDraw(true) end

function T:testBajiaLossAtPhaseEndWaitsForFollowingEnd()
  run(function(room, current, yang, source)
    general(room, yang, "han043")
    local sword = room:printCard("ziqiao__spear", Card.Spade, 12)
    room:moveCardIntoEquip(source, sword.id)
    pickYu(room, yang, source, sword)
    local hp = yang.hp
    runTurnWindow(room, current, "ziqiao_test_bajia_during_end", function()
      room:throwCard(sword, "test", yang, yang)
    end, fk.EventPhaseEnd)
    lu.assertEquals(yang.hp, hp)
    lu.assertEquals(yang.general, Yu.general)
    runTurnWindow(room, current, "ziqiao_test_bajia_following_end", function() end)
    lu.assertEquals(yang.hp, hp - 1)
    lu.assertEquals(yang.general, "anjiang")
  end)
end

local function checkNestedHubaoqi(addTarget)
  run(function(room, user, first, nested, extra)
    grant(user, "hubaoqi")
    card(room, user, "ziqiao__slash")
    local outer = Fk:cloneCard("ziqiao__slash")
    local ran = onceAt(room, addTarget and "#ziqiao_test_hubao_multi" or "#ziqiao_test_hubao_single",
      fk.TargetConfirmed, function(target, player, data)
        return player == first and target == first and data.card == outer
      end, function(aim)
        room:useCard { from = user, tos = { nested }, card = Fk:cloneCard("ziqiao__slash"), extraUse = true }
        if addTarget then aim:addTarget(extra) end
      end)
    local offers = {}
    fixture.withSkillRequests(room, "ziqiao__retinue_skill_hubaoqi", {
      askToUseCard = function(_, _, params)
        table.insert(offers, params.extra_data.exclusive_targets[1])
        return nil
      end,
    }, function() room:useCard { from = user, tos = { first }, card = outer, extraUse = true } end)
    lu.assertTrue(ran())
    lu.assertEquals(offers, { addTarget and nested.id or first.id })
  end)
end
function T:testHubaoqiNestedSlashKeepsFirstDeclaredTarget() checkNestedHubaoqi(false) end
function T:testHubaoqiFallsBackWhenFirstSlashGainsATarget() checkNestedHubaoqi(true) end

local function equip(room, owner, name)
  local equipment = card(room, owner, name)
  room:moveCardIntoEquip(owner, equipment.id)
  return equipment
end

function T:testProtectedTreasureExcludedFromHuanjiaAndBajia()
  run(function(room, gao, yang, sun)
    general(room, gao, "qun029")
    general(room, yang, "han043")
    general(room, sun, "em_wu001")
    local treasure = equip(room, sun, "ziqiao__bronze_sparrow")
    local original = equip(room, gao, "ziqiao__luminous_pearl")
    fixture.withSkillRequests(room, id("qun029_2"), {
      askToSkillInvoke = function() error("只有受保护的宝物时不能发动擐甲") end,
    }, function()
      room:useCard { from = gao, tos = { sun }, card = Fk:cloneCard("ziqiao__slash"), extraUse = true }
    end)
    lu.assertEquals(gao:getEquipments(Card.SubtypeTreasure), { original.id })
    local weapon = equip(room, sun, "ziqiao__spear")
    yang:hideGeneral(false)
    local asked = false
    fixture.withSkillRequests(room, id("han043_1"), {
      askToChoosePlayers = function() return { sun } end,
      askToChooseCard = function(_, _, params)
        lu.assertEquals(params.flag.card_data[1][2], { weapon.id })
        asked = true
        return weapon.id
      end,
    }, function() yang:revealGeneral(false) end)
    lu.assertTrue(asked)
    lu.assertIs(room:getCardOwner(weapon.id), yang)
    lu.assertEquals(sun:getEquipments(Card.SubtypeTreasure), { treasure.id })
  end)
end

function T:testTijunCannotReplaceSunsProtectedTreasure()
  run(function(room, li, sun)
    general(room, li, "jin067")
    general(room, sun, "em_wu001")
    local old = equip(room, sun, "ziqiao__luminous_pearl")
    local new = card(room, li, "ziqiao__bronze_sparrow")
    local offered = false
    local phase = { phase = Player.Judge }
    fixture.withSkillRequests(room, id("jin067_1"), {
      askToSkillInvoke = function() return true end,
      askToChooseCard = function() return new.id end,
      askToChoosePlayers = function(_, _, params)
        lu.assertFalse(table.contains(params.targets, sun))
        offered = true
        return { sun } -- 过期回复也不能强行置入。
      end,
    }, function() room.logic:trigger(fk.EventPhaseChanging, li, phase) end)
    lu.assertTrue(offered)
    lu.assertEquals(phase.phase, Player.Judge)
    lu.assertEquals(sun:getEquipments(Card.SubtypeTreasure), { old.id })
    lu.assertEquals(room:getCardArea(new.id), Card.PlayerHand)
  end)
end

local function checkTijunReplacement(block)
  run(function(room, li)
    general(room, li, "jin067")
    local new = card(room, li, "ziqiao__bronze_sparrow")
    local old = equip(room, li, "ziqiao__luminous_pearl")
    local ran
    if block then
      ran = onceAt(room, "#ziqiao_test_tijun_block_" .. block, fk.BeforeCardsMove,
        function(_, player, moves)
          return player == li and table.find(moves, function(move) return move.skillName == id("jin067_1") end)
        end, function(moves) room:cancelMove(moves, { block == "incoming" and new.id or old.id }) end)
    end
    local phase = { phase = Player.Judge }
    fixture.withSkillRequests(room, id("jin067_1"), {
      askToSkillInvoke = function() return true end,
      askToChooseCard = function() return new.id end,
      askToChoosePlayers = function() return { li } end,
    }, function() room.logic:trigger(fk.EventPhaseChanging, li, phase) end)
    if block then
      lu.assertTrue(ran())
      lu.assertEquals(phase.phase, Player.Judge)
      lu.assertEquals(room:getCardArea(new.id), Card.PlayerHand)
      if block == "incoming" then
        -- 新装入栏被取消，旧装离栏仍独立执行。
        lu.assertEquals(room:getCardArea(old.id), Card.DiscardPile)
        lu.assertEquals(li:getEquipments(Card.SubtypeTreasure), {})
      else
        -- 旧装离栏被取消后复核：目标栏仍满，新装留在原区域。
        lu.assertEquals(room:getCardArea(old.id), Card.PlayerEquip)
        lu.assertEquals(li:getEquipments(Card.SubtypeTreasure), { old.id })
      end
    else
      lu.assertEquals(phase.phase, Player.Play)
      lu.assertEquals(room:getCardArea(old.id), Card.DiscardPile)
      lu.assertEquals(li:getEquipments(Card.SubtypeTreasure), { new.id })
    end
  end)
end
function T:testTijunCommitsActualReplacement() checkTijunReplacement() end
function T:testTijunIncomingBlockedStillDiscardsOldEquipment() checkTijunReplacement("incoming") end
function T:testTijunOutgoingBlockedRechecksFullSlot() checkTijunReplacement("outgoing") end

local function checkJinuSpear(storedFirst)
  run(function(room, meng, target)
    general(room, meng, "jin076")
    equip(room, meng, "ziqiao__spear")
    local stored = card(room, meng, "ziqiao__jink")
    local hand = card(room, meng, "ziqiao__jink")
    fixture.withSkillRequests(room, id("jin076_1"), {
      askToCards = function() return { stored.id } end,
    }, function() room.logic:trigger(fk.EventPhaseStart, meng, { phase = Player.Finish }) end)
    local materials = storedFirst and { stored.id, hand.id } or { hand.id, stored.id }
    local spear = Fk.skills["ziqiao__spear_skill"]
    lu.assertTrue(spear:cardFilter(meng, materials[1], {}, {}))
    lu.assertTrue(spear:cardFilter(meng, materials[2], { materials[1] }, {}))
    local judge = room.judge
    room.judge = function(self, data)
      lu.assertNotEquals(data.reason, id("jin076_1"), "丈八转化的杀不应触发积弩判定")
      return judge(self, data)
    end
    room:useCard { from = meng, tos = { target }, card = spear:viewAs(meng, materials), extraUse = true }
    room.judge = judge
    lu.assertEquals(room:getCardArea(stored.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(hand.id), Card.DiscardPile)
  end)
end
function T:testJinuSpearWithStoredMaterialFirst() checkJinuSpear(true) end
function T:testJinuSpearWithStoredMaterialLast() checkJinuSpear(false) end

local jiefanwei = "ziqiao__retinue_skill_jiefanwei"
local function healWithRetinue(room, user, target)
  local a, b = card(room, user, "ziqiao__slash"), card(room, user, "ziqiao__slash")
  playSkill(room, user, jiefanwei, { target }, { a.id, b.id })
end

function T:testJiefanweiCannotRestoreItsOwnLimitedUseByHealingSelf()
  run(function(room, user)
    grant(user, "jiefanwei")
    user.hp = user.maxHp - 2
    fixture.withSkillRequests(room, jiefanwei, {
      askToChoice = function() error("自己没有用过出牌阶段限一次的技能") end,
    }, function() healWithRetinue(room, user, user) end)
    lu.assertEquals(user.hp, user.maxHp - 1)
    lu.assertFalse(Fk.skills[jiefanwei]:canUse(user))
  end)
end


function T:testJiefanweiTwoAlliesRestoreTwoSpentCopies()
  run(function(room, holder, first, second)
    grant(holder, "jiefanwei", "main")
    grant(holder, "jiefanwei", "deputy")
    grant(first, "jiefanwei")
    grant(second, "jiefanwei")
    holder.hp = holder.maxHp - 2
    first.hp = first.maxHp - 2
    healWithRetinue(room, holder, first)
    healWithRetinue(room, holder, first)
    lu.assertFalse(Fk.skills[jiefanwei]:canUse(holder))
    local restored = 0
    fixture.withSkillRequests(room, jiefanwei, {
      askToChoice = function(_, _, params)
        lu.assertTrue(table.contains(params.choices, jiefanwei))
        restored = restored + 1
        return jiefanwei
      end,
    }, function()
      healWithRetinue(room, first, holder)
      healWithRetinue(room, second, holder)
    end)
    lu.assertEquals(restored, 2)
    for _, instance in ipairs(R.instancesForSkill(holder, jiefanwei)) do lu.assertEquals(instance.uses, 0) end
  end)
end

local function checkLordReset(key, activate)
  run(function(room, user, lord)
    general(room, lord, key)
    grant(user, "jiefanwei")
    local limited = id(key .. "_3")
    local invoked = 0
    local function useLimitedSkill()
      fixture.withSkillRequests(room, limited, {
        askToSkillInvoke = function(_, _, params)
          if not params.prompt:find("invoke", 1, true) then return false end
          invoked = invoked + 1
          return true
        end,
      }, function() activate(room, lord) end)
    end
    useLimitedSkill()
    lu.assertEquals(invoked, 1)
    lord.hp = 1
    fixture.withSkillRequests(room, jiefanwei, {
      askToChoice = function(_, chooser, params)
        lu.assertIs(chooser, user)
        lu.assertTrue(table.contains(params.choices, limited))
        return limited
      end,
    }, function() healWithRetinue(room, user, lord) end)
    useLimitedSkill()
    lu.assertEquals(invoked, 2)
    useLimitedSkill()
    lu.assertEquals(invoked, 2)
  end)
end
function T:testJiefanweiRestoresJizhaoForNextDying()
  checkLordReset("em_shu001", function(room, lord)
    lord.hp = 0
    room.logic:trigger(fk.EnterDying, lord, { who = lord })
  end)
end
function T:testJiefanweiRestoresDingfeiForNextFinish()
  checkLordReset("em_jin001", function(room, lord)
    room:setPlayerProperty(lord, "kingdom", "jin")
    lord.phase = Player.Finish
    lord.hp = 1
    room.logic:trigger(fk.EventPhaseStart, lord, { phase = Player.Finish })
  end)
end

function T:testCombinedRevealDispatchesBajiaAndMifurenOnce()
  run(function(room, player, source)
    fixture.installDualGenerals(room, player, {
      main = Yu.general, deputy = "ziqiao_heg__shu021", kingdom = "han",
    })
    local armor = room:printCard("ziqiao__eight_diagram", Card.Club, 2)
    room:moveCardIntoEquip(source, armor.id)
    player:hideGeneral(false)
    player:hideGeneral(true)
    local before, asks = player:getHandcardNum(), 0
    fixture.withSkillRequests(room, bajia, {
      askToChoosePlayers = function() return { source } end,
      askToChooseCard = function()
        asks = asks + 1
        return armor.id
      end,
    }, function()
      runTurnWindow(room, player, "ziqiao_test_nu_combined_reveal", function() player:revealGenerals() end)
    end)
    lu.assertEquals(asks, 1)
    lu.assertEquals(player:getTableMark(Yu.mark), { armor.id })
    lu.assertEquals(player:getHandcardNum(), before + 2)
  end)
end

function T:testJiefanweiUsesSanchensOwnPhaseRestoration()
  run(function(room, player, first, second)
    local Jin = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_jin"
    local jiefan = "ziqiao__retinue_skill_jiefanwei"
    general(room, player, "jin006")
    grant(player, "jiefanwei")
    fixture.withSkillRequests(room, Jin.CHEN_SKILL, {
      askToDiscard = function() return {} end,
    }, function() playSkill(room, player, Jin.CHEN_SKILL, { first }, {}) end)
    lu.assertEquals(Jin.sanChenRemaining(player), 0)
    lu.assertTrue(Jin.sanChenTargeted(player, first))

    player.hp = player.maxHp - 1
    fixture.withSkillRequests(room, jiefan, {
      askToChoice = function(_, _, params)
        lu.assertTrue(table.contains(params.choices, Jin.CHEN_SKILL))
        return Jin.CHEN_SKILL
      end,
    }, function()
      playSkill(room, player, jiefan, { player },
        { card(room, player, "ziqiao__slash").id, card(room, player, "ziqiao__slash").id })
    end)
    lu.assertEquals(Jin.sanChenRemaining(player), 1)
    lu.assertTrue(Jin.sanChenTargeted(player, first))
    fixture.withSkillRequests(room, Jin.CHEN_SKILL, {
      askToDiscard = function() return {} end,
    }, function() playSkill(room, player, Jin.CHEN_SKILL, { second }, {}) end)
    lu.assertTrue(Jin.sanChenTargeted(player, second))
    lu.assertEquals(Jin.sanChenRemaining(player), 0)
  end)
end

function T:testJiefanweiRestoresOneFeixiongInstance()
  run(function(room, player, target)
    local Bian = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.bian_common"
    local name = "ziqiao__retinue_skill_jiefanwei"
    grant(player, "jiefanwei")
    for _, position in ipairs({ "main", "deputy" }) do
      local instance = grant(target, "feixiongjun", position)
      lu.assertTrue(Bian.spendLimitedRetinue(target, instance, Bian.FEIXIONG_SKILL))
    end
    lu.assertFalse(Bian.canUseLimitedRetinue(target, Bian.FEIXIONG_SKILL))
    target.hp = target.maxHp - 1
    fixture.withSkillRequests(room, name, {
      askToChoice = function(_, _, params)
        lu.assertTrue(table.contains(params.choices, Bian.FEIXIONG_SKILL))
        return Bian.FEIXIONG_SKILL
      end,
    }, function()
      playSkill(room, player, name, { target },
        { card(room, player, "ziqiao__slash").id, card(room, player, "ziqiao__slash").id })
    end)
    lu.assertEquals(#Bian.availableLimitedRetinues(target, Bian.FEIXIONG_SKILL), 1)
    lu.assertEquals(#Bian.usedLimitedRetinues(target, Bian.FEIXIONG_SKILL), 1)
  end)
end

return { name = "ziqiao_nu_generals" }
