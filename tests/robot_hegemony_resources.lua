local support = __dofile("../../../tests/support/hegemony.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")
local Heg = require "packages.hegemony.util"
local Hidden = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hidden_targets"
local Qun = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_qun"
local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local Sun = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local Bafang = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_yuanshao"
local Shu = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_shu"
local CardRules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local SameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"

Testziqiao_robot_hegemony_resources = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function scenario(fn, kingdoms)
  local ok, err
  FkTest.runInRoom(function()
    ok, err = xpcall(function()
      local room = FkTest.room
      skillTest.installBlankGenerals(room, kingdoms or { "wei", "wei", "shu", "wu", "qun", "jin", "han", "shu" })
      for _, player in ipairs(room.players) do
        player.ai.personalityAxes = nil
        local hand = player:getCardIds("h")
        if #hand > 0 then room:throwCard(hand, "test", player, player) end
      end
      local player = room.players[1]
      player.serverplayer:setState(fk.Player_Robot)
      room.current = player
      room:setPlayerProperty(player, "phase", Player.Play)
      fn(room, table.unpack(room.players, 1, 3))
    end, debug.traceback)
  end)
  assert(ok, err or "Robot resource scenario did not reach its assertions")
end

local function give(room, player, name, suit)
  local card = room:printCard(name, suit or Card.Heart, 5)
  room:obtainCard(player, card, true)
  return card.id
end

local function play(room, player, skill, option)
  local response = Request:new(player, "PlayCard"):getResult(player)
  lu.assertIsTable(response, "No PlayCard reply for " .. skill)
  lu.assertIsTable(response.card)
  lu.assertEquals(response.card.skill, skill)
  lu.assertEquals(response.interaction_data, option)
  room:handleUseCardReply(player, response)
  return response
end

function Testziqiao_robot_hegemony_resources:testGrantedZhihengHasItsOwnPlayRequest()
  scenario(function(room, player)
    local root = "ziqiao__skill_wu001_1"
    local extra = SameName.grantInstances(root)[1]
    skillTest.installDualGenerals(room, player, {main = "ziqiao_heg__wu001", deputy = "ziqiao_test__wu_2"})
    room:handleAddLoseSkills(player, root, nil, false, true)
    for _, button in ipairs({root, extra}) do
      if not player:isKongcheng() then player:throwAllCards("h") end
      local id = give(room, player, "ziqiao__lightning")
      lu.assertTrue(Fk.skills[button]:canUse(player))
      local reply = play(room, player, button)
      lu.assertEquals(reply.card.subcards, {id})
      lu.assertEquals(room:getCardArea(id), Card.DiscardPile)
      lu.assertEquals(player:usedSkillTimes(button, Player.HistoryPhase), 1)
      lu.assertFalse(Fk.skills[button]:canUse(player))
    end
    lu.assertEquals(player:usedSkillTimes(root, Player.HistoryPhase), 1)
  end)
end

function Testziqiao_robot_hegemony_resources:testVanguardAndWildChoosePresentHiddenTarget()
  scenario(function(room, player, _, enemy)
    enemy:hideGeneral(true)
    for _, mark in ipairs({ "vanguard", "wild" }) do
      Heg.addHegMark(player, mark)
      local response = play(room, player, mark .. "_skill&", mark == "wild" and "wild_vanguard" or nil)
      lu.assertEquals(response.targets, { enemy.id })
      lu.assertEquals(player:getMark("@!!" .. mark), 0)
      lu.assertEquals(player:getHandcardNum(), 4)
      room:throwCard(player:getCardIds("h"), "test", player, player)
    end
  end)
end

function Testziqiao_robot_hegemony_resources:testInspectionIsPrivateAndTracksOnlyViewedSlots()
  scenario(function(room, viewer, target, observer)
    room:setPlayerProperty(observer, "kingdom", "wei")
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun", "jin", "han" })
    skillTest.installDualGenerals(room, target, {
      main = "ziqiao_heg__wei014", deputy = "ziqiao_heg__wei007", hp = 1,
    })
    target:hideGeneral(false)
    target:hideGeneral(true)
    room:setPlayerProperty(target, "kingdom", "unknown")
    observer.serverplayer:setState(fk.Player_Robot)
    lu.assertEquals(Hidden.side(viewer.ai, target), "unknown")
    Heg.addHegMark(viewer, "vanguard")
    local reply = play(room, viewer, "vanguard_skill&")
    lu.assertEquals(reply.targets, { target.id })
    lu.assertEquals(Hidden.side(viewer.ai, target), "friend")
    lu.assertFalse(viewer.ai:isFriend(target))
    lu.assertNil(viewer.ai:hostileScore(target, 20))
    lu.assertEquals(Hidden.side(observer.ai, target), "unknown")
    room:throwCard(viewer:getCardIds("h"), "test", viewer, viewer)
    give(room, viewer, "ziqiao__fire__slash")
    lu.assertTrue(viewer:inMyAttackRange(target))
    local action = Request:new(viewer, "PlayCard"):getResult(viewer)
    if type(action) == "table" then
      lu.assertFalse(table.contains(action.targets or {}, target.id))
    end
    local seen = viewer.ai.inspectedGenerals[target]
    lu.assertTrue((seen[1] == nil) ~= (seen[2] == nil))
    local slot = seen[1] and "__heg_general" or "__heg_deputy"
    room:setPlayerMark(target, slot, "ziqiao_heg__wei001")
    lu.assertEquals(Hidden.side(viewer.ai, target), "unknown")
    room:useVirtualCard("ziqiao__known_both", nil, viewer, target)
    lu.assertEquals(Hidden.side(viewer.ai, target), "friend")
    lu.assertEquals(Hidden.side(observer.ai, target), "unknown")
    room:setPlayerProperty(room.players[4], "kingdom", "wei")
    room:setPlayerProperty(room.players[5], "kingdom", "wei")
    lu.assertEquals(Hidden.side(viewer.ai, target), "enemy")
  end)
end

function Testziqiao_robot_hegemony_resources:testInspectionsNarrowMixedFactionsWithoutReadingTheOtherSlot()
  scenario(function(room, viewer, _, target)
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun", "jin", "han" })
    skillTest.installDualGenerals(room, target, {
      main = "ziqiao_heg__weishu079", deputy = "ziqiao_heg__wei014", kingdom = "wei",
    })
    target:hideGeneral(false)
    target:hideGeneral(true)
    room:setPlayerProperty(target, "kingdom", "unknown")
    target.serverplayer:setState(fk.Player_Robot)
    local baseline = viewer.ai:attitude(target)
    Heg.viewGeneral(viewer, target, "vanguard_skill&", true, false)
    lu.assertEquals(Hidden.side(viewer.ai, target), "unknown")
    lu.assertAlmostEquals(viewer.ai:attitude(target), (1 + baseline) / 2, 1e-8)
    lu.assertFalse(viewer.ai:isFriend(target))
    room:setBanner("all_kingdoms", { "wei", "wu" })
    lu.assertEquals(Hidden.side(viewer.ai, target), "friend")
    room:setBanner("all_kingdoms", { "wei", "qun" })
    local settings = room.settings._mode or room.settings
    settings.ziqiao_guest_replacement = true
    lu.assertAlmostEquals(viewer.ai:attitude(target), (1 + baseline) / 2, 1e-8)
    settings.ziqiao_guest_replacement = false
    lu.assertEquals(Hidden.side(viewer.ai, target), "friend")
    room:setBanner("all_kingdoms", { "shu", "wu" })
    lu.assertEquals(Hidden.side(viewer.ai, target), "enemy")
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun", "jin", "han" })
    Heg.viewGeneral(viewer, target, "vanguard_skill&", false, true)
    lu.assertEquals(Hidden.side(viewer.ai, target), "friend")
    room:setPlayerMark(target, "__heg_deputy", "ziqiao_heg__shu001")
    lu.assertEquals(Hidden.side(viewer.ai, target), "unknown")
    Heg.viewGeneral(viewer, target, "vanguard_skill&", false, true)
    lu.assertEquals(Hidden.side(viewer.ai, target), "enemy")
    room:setPlayerProperty(target, "kingdom", "wei")
    lu.assertTrue(viewer.ai:isFriend(target))
    lu.assertNil(Hidden.side(viewer.ai, target))
  end)
end

function Testziqiao_robot_hegemony_resources:testMarkersSpendOnlyWhenDrawExceedsKeepValue()
  scenario(function(room, player)
    room:setPlayerProperty(player, "hp", player.maxHp)
    give(room, player, "ziqiao__jink")
    give(room, player, "ziqiao__nullification")
    for _, mark in ipairs({ "vanguard", "companion", "yinyangfish", "wild" }) do Heg.addHegMark(player, mark) end
    player.ai.personalityAxes = { tactics = 1, strategy = 1 }
    lu.assertTrue(type(Request:new(player, "PlayCard"):getResult(player)) ~= "table")
    lu.assertEquals(player:getMark("@!!vanguard"), 1)
    player.ai.personalityAxes = { tactics = -1, strategy = -1 }
    play(room, player, "vanguard_skill&")
    lu.assertEquals(player:getHandcardNum(), 4)
    lu.assertEquals(player:getMark("@!!vanguard"), 0)
    lu.assertEquals(player:getMark("@!!companion"), 1)
    lu.assertEquals(player:getMark("@!!wild"), 1)
  end)
end

function Testziqiao_robot_hegemony_resources:testCompanionDrawAndFishDrawThroughPlayCard()
  scenario(function(room, player)
    local draws = { room:printCard("ziqiao__jink", Card.Heart, 2).id, room:printCard("ziqiao__jink", Card.Heart, 3).id }
    room:moveCards { ids = draws, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    Heg.addHegMark(player, "companion")
    play(room, player, "companion_skill&", "draw2")
    lu.assertEquals(player:getMark("@!!companion"), 0)
    lu.assertEquals(player:getHandcardNum(), 2)
    Heg.addHegMark(player, "yinyangfish")
    play(room, player, "yinyangfish_skill&")
    lu.assertEquals(player:getMark("@!!yinyangfish"), 0)
    lu.assertEquals(player:getHandcardNum(), 3)
  end)
end

function Testziqiao_robot_hegemony_resources:testDiscardKeepsMarkersUntilThereAreUsefulCardsToSave()
  scenario(function(room, player)
    Heg.addHegMark(player, "yinyangfish")
    Heg.addHegMark(player, "wild")
    room:setPlayerProperty(player, "phase", Player.Discard)
    local phase = { who = player, phase = Player.Discard }
    room.logic:trigger(fk.EventPhaseStart, player, phase)
    lu.assertEquals(player:getMark("@!!yinyangfish"), 1)
    lu.assertEquals(player:getMark("@!!wild"), 1)
    local limit = player:getMaxCards()
    for _ = 1, limit + 2 do give(room, player, "ziqiao__peach") end
    room.logic:trigger(fk.EventPhaseStart, player, phase)
    lu.assertEquals(player:getMark("@!!yinyangfish"), 0)
    lu.assertEquals(player:getMark("@!!wild"), 1)
    lu.assertEquals(player:getMaxCards(), limit + 2)
    for _ = 1, 2 do give(room, player, "ziqiao__peach") end
    room.logic:trigger(fk.EventPhaseStart, player, phase)
    lu.assertEquals(player:getMark("@!!wild"), 0)
    lu.assertEquals(player:getMaxCards(), limit + 4)
  end)
end

function Testziqiao_robot_hegemony_resources:testMarkerPeachHealsDuringPlay()
  scenario(function(room, player)
    room:setPlayerProperty(player, "hp", 1)
    Heg.addHegMark(player, "companion")
    play(room, player, "companion_skill&", "companion_peach")
    lu.assertEquals(player.hp, 2)
    lu.assertEquals(player:getMark("@!!companion"), 0)
  end)
end

function Testziqiao_robot_hegemony_resources:testMarkerPeachSavesAllyAndRefusesEnemy()
  scenario(function(room, player, ally, enemy)
    for _, mark in ipairs({ "companion", "wild" }) do
      Heg.addHegMark(player, mark)
      room:setPlayerProperty(enemy, "hp", 0)
      local request = { skill_name = "peach", pattern = "peach", prompt = "#AskForPeaches:" .. enemy.id,
        extra_data = { analepticRecover = true, must_targets = { enemy.id }, fix_targets = { enemy.id } } }
      lu.assertNil(room:askToUseCard(player, request))
      lu.assertEquals(player:getMark("@!!" .. mark), 1)
      room:setPlayerProperty(ally, "hp", 0)
      room:enterDying { who = ally }
      lu.assertEquals(ally.hp, 1)
      lu.assertEquals(player:getMark("@!!" .. mark), 0)
    end
  end)
end

local function installLord(room, lord, kingdom, name)
  skillTest.installDualGenerals(room, lord, {
    main = name, deputy = "ziqiao_test__" .. kingdom .. "_2", kingdom = kingdom,
  })
end

local function prepare(room, player, duringTurn)
  local turn = GameEvent.Turn:create(TurnData:new(player, "game_rule"))
  function turn:main()
    room:setPlayerProperty(player, "phase", Player.Start)
    room.logic:trigger(fk.EventPhaseStart, player, PhaseData:new { who = player, phase = Player.Start })
    if duringTurn then duringTurn() end
  end
  turn:exec()
end

function Testziqiao_robot_hegemony_resources:testShuFlagPaysForAnAttackSkillAndKeepsItsSlash()
  scenario(function(room, player, lord, enemy)
    installLord(room, lord, "shu", "ziqiao_heg__em_shu001")
    local first = give(room, player, "ziqiao__lure_tiger")
    local second = give(room, player, "ziqiao__lightning")
    local slash = give(room, player, "ziqiao__slash")
    room:setPlayerMark(enemy, MarkEnum.BypassDistancesLimitTo, 1)
    local response = play(room, player, "ziqiao__skill_em_shu001_flag")
    lu.assertItemsEquals(response.card.subcards, { first, second })
    lu.assertEquals(room:getCardOwner(first).id, lord.id)
    lu.assertEquals(room:getCardOwner(second).id, lord.id)
    lu.assertEquals(room:getCardOwner(slash).id, player.id)
    lu.assertTrue(player:hasSkill("ziqiao__skill_shu008_1"))
  end, { "shu", "shu", "wei", "wu", "qun", "jin", "han", "wu" })
end

local function testYanxi(spent, grantAlly)
  scenario(function(room, lord, ally, enemy)
    installLord(room, lord, "shu", "ziqiao_heg__em_shu013")
    room:setPlayerProperty(lord, "hp", 1)
    local recipients = grantAlly and { lord, ally } or { lord }
    for _, player in ipairs(recipients) do
      lu.assertEquals(player:getMark(Shu.companion), 0)
      Heg.addHegMark(player, "companion")
      if spent then Heg.removeHegMark(room, player, "companion") end
      lu.assertTrue(Shu.hasReceived(player))
    end
    Heg.addHegMark(enemy, "companion")
    lu.assertTrue(lord:hasShownSkill(Shu.yanxi))

    prepare(room, lord)

    lu.assertEquals(lord:hasSkill(Shu.yanxi), not grantAlly)
    if grantAlly then
      for _, player in ipairs(recipients) do
        lu.assertEquals(player:getMark(Shu.companion), spent and 1 or 2)
      end
    else
      lu.assertEquals(lord:getMark(Shu.companion), 0)
      lu.assertEquals(ally:getMark(Shu.companion), 0)
    end
    lu.assertEquals(enemy:getMark(Shu.companion), 1)
  end, { "shu", "shu", "wei", "wu", "qun", "jin", "han", "wu" })
end

function Testziqiao_robot_hegemony_resources:testYanxiRegrantsHeldCompanionMarks()
  testYanxi(false, true)
end

function Testziqiao_robot_hegemony_resources:testYanxiRegrantsSpentCompanionMarks()
  testYanxi(true, true)
end

function Testziqiao_robot_hegemony_resources:testYanxiRequiresTwoEligibleShuRecipients()
  testYanxi(true, false)
end

function Testziqiao_robot_hegemony_resources:testWeiFlagHidesAndBorrowsOnlyWhenWorthThePayment()
  scenario(function(room, player, lord)
    installLord(room, lord, "wei", "ziqiao_heg__em_wei001")
    local saved = give(room, player, "ziqiao__peach")
    prepare(room, player)
    lu.assertEquals(room:getCardArea(saved), Card.PlayerHand)
    lu.assertNotEquals(player.deputyGeneral, "anjiang")
    local cheap = give(room, player, "ziqiao__lure_tiger")
    prepare(room, player)
    lu.assertEquals(room:getCardArea(cheap), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(saved), Card.PlayerHand)
    lu.assertTrue(player.general == "anjiang" or player.deputyGeneral == "anjiang")
    local pools = Fk.skills[Wei.BANNER]:getSkeleton().ziqiaoPools
    lu.assertTrue(table.find(table.connect(pools.low, pools.high), function(name)
      return player:hasSkill(name)
    end) ~= nil)
  end)
end

function Testziqiao_robot_hegemony_resources:testQingziCountsEquipmentLossEvenWithShensu()
  scenario(function(room, player, ally)
    skillTest.installDualGenerals(room, player, {main = "ziqiao_heg__wei006", deputy = "ziqiao_test__wei_2"})
    skillTest.installDualGenerals(room, ally, {main = "ziqiao_heg__wei008", deputy = "ziqiao_test__wei_2"})
    ally.serverplayer:setState(fk.Player_Robot)
    local weapon = give(room, ally, "ziqiao__crossbow")
    room:moveCardTo(weapon, Card.PlayerEquip, ally, fk.ReasonJustMove)
    prepare(room, player)
    lu.assertEquals(room:getCardArea(weapon), Card.PlayerEquip)
    room:handleAddLoseSkills(ally, "ziqiao__skill_wu008_2", nil, false, true)
    prepare(room, player)
    lu.assertEquals(room:getCardArea(weapon), Card.DiscardPile)
    lu.assertEquals(ally:getHandcardNum(), 2)
    lu.assertEquals(SameName.shownCount(ally, "ziqiao__skill_wei008_1"), 2)
  end)
end

function Testziqiao_robot_hegemony_resources:testWuAllyContributesFenghuoAndAcceptsPreparationSkill()
  scenario(function(room, player, lord)
    installLord(room, lord, "wu", "ziqiao_heg__em_wu001")
    local first = give(room, player, "ziqiao__crossbow")
    room:moveCardTo(first, Card.PlayerEquip, player, fk.ReasonJustMove)
    local extra = give(room, player, "ziqiao__crossbow")
    local response = play(room, player, Wu.ENTRY)
    lu.assertEquals(response.card.subcards, { extra })
    lu.assertEquals(lord:getPile(Wu.PILE), { extra })
    lu.assertEquals(room:getCardArea(first), Card.PlayerEquip)
    prepare(room, player, function() lu.assertTrue(player:hasSkill(Wu.YINGZI)) end)
    lu.assertFalse(player:hasSkill(Wu.YINGZI))
  end, { "wu", "wu", "wei", "shu", "qun", "jin", "han", "shu" })
end

function Testziqiao_robot_hegemony_resources:testWuAllyUsesBorrowedGongxinOnKnownCandidates()
  scenario(function(room, player, lord, enemy)
    installLord(room, lord, "wu", "ziqiao_heg__em_wu001")
    for _ = 1, 3 do
      lord:addToPile(Wu.PILE, give(room, lord, "ziqiao__crossbow"), true, Wu.FLAG)
    end
    room:handleAddLoseSkills(player, { Wu.YINGZI, Wu.HAOSHI }, nil, false, true)
    local heart = give(room, enemy, "ziqiao__peach")
    local spade = give(room, enemy, "ziqiao__slash", Card.Spade)
    prepare(room, player, function()
      lu.assertTrue(player:hasSkill(Wu.GONGXIN))
      room:setPlayerProperty(player, "phase", Player.Play)
      play(room, player, Wu.GONGXIN)
    end)
    lu.assertEquals(room:getCardArea(heart), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(spade), Card.PlayerHand)
  end, { "wu", "wu", "wei", "shu", "qun", "jin", "han", "shu" })
end

function Testziqiao_robot_hegemony_resources:testTianbingIsUsedAndRespondsFromTheAlliedFlag()
  scenario(function(room, player, lord, enemy)
    installLord(room, lord, "qun", "ziqiao_heg__em_qun010")
    local first = give(room, lord, "ziqiao__jink")
    local second = give(room, lord, "ziqiao__jink")
    Qun.add(lord, { first, second })
    room:setPlayerMark(enemy, MarkEnum.BypassDistancesLimitTo, 1)
    local hp = enemy.hp
    local use = play(room, player, Qun.ENTRY)
    lu.assertEquals(use.targets, { enemy.id })
    lu.assertEquals(enemy.hp, hp - 1)
    lu.assertEquals(Qun.count(lord), 1)
    local response = room:askToResponse(player, { pattern = "slash", skill_name = "duel_skill" })
    lu.assertNotNil(response)
    lu.assertEquals(response.card.name, "ziqiao__thunder__slash")
    room:responseCard(response)
    lu.assertEquals(Qun.count(lord), 0)
  end, { "qun", "qun", "wei", "qun", "qun", "qun", "qun", "qun" })
end

function Testziqiao_robot_hegemony_resources:testBafangUsesMarkedCardsToDrawForChainedAllies()
  scenario(function(room, player, lord)
    installLord(room, lord, "qun", "ziqiao_heg__em_qun004")
    local first = give(room, player, "ziqiao__lightning")
    local second = give(room, player, "ziqiao__lure_tiger")
    for _, id in ipairs({ first, second }) do room:setCardMark(Fk:getCardById(id), CardRules.ALLIANCE_PUBLIC, 1) end
    player:setChainState(true)
    lord:setChainState(true)
    play(room, player, Bafang.entry, Bafang.results[2])
    lu.assertEquals(player:getMark("ziqiao_bafang_2-turn"), 1)
    lu.assertEquals(room:getCardArea(first), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(second), Card.DiscardPile)
    lu.assertEquals(player:getHandcardNum(), 1)
    lu.assertEquals(lord:getHandcardNum(), 1)
  end, { "qun", "qun", "wei", "qun", "wu", "jin", "han", "shu" })
end

function Testziqiao_robot_hegemony_resources:testJinglanTakesEnemyEquipmentAndUsesTheFlagInDiscard()
  scenario(function(room, player, lord, enemy)
    installLord(room, lord, "wu", "ziqiao_heg__em_wu010")
    local armor = give(room, enemy, "ziqiao__vine")
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonJustMove)
    room:damage { from = player, to = enemy, damage = 1 }
    lu.assertEquals(lord:getPile(Sun.pile), { armor })
    local limit = player:getMaxCards()
    for _ = 1, limit do give(room, player, "ziqiao__jink") end
    local valuable = give(room, player, "ziqiao__peach")
    GameEvent.Phase:create(PhaseData:new { who = player, phase = Player.Discard, reason = "game_rule" }):exec()
    lu.assertEquals(room:getCardArea(valuable), Card.PlayerHand)
    lu.assertEquals(room:getCardArea(armor), Card.DiscardPile)
    lu.assertEquals(player:getHandcardNum(), limit + 3)
  end, { "wu", "wu", "wei", "shu", "qun", "jin", "han", "shu" })
end

return { name = "ziqiao_robot_hegemony_resources" }
