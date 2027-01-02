local support = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
Testziqiao_robot_skill_decisions = {setup = support.initZiqiaoRoom, tearDown = support.clearRoom}
local suite = Testziqiao_robot_skill_decisions

local function scenario(fn)
  local ok, err
  FkTest.runInRoom(function()
    local room = FkTest.room
    fixture.installBlankGenerals(room, {"wei", "shu", "wei", "wu", "wu", "qun", "han", "jin"})
    for _, p in ipairs(room.players) do
      p.ai.personalityAxes = nil
      if not p:isKongcheng() then room:throwCard(p:getCardIds("h"), "test", p, p) end
    end
    room.current = room.players[1]
    room.current.phase = Player.Play
    room.current.serverplayer:setState(fk.Player_Robot)
    ok, err = xpcall(fn, debug.traceback, room, table.unpack(room.players))
  end)
  assert(ok, err or "Robot scenario did not reach its assertions")
end

local function give(room, to, name, number, suit)
  local c = room:printCard(name, suit or Card.Heart, number or 4)
  room:obtainCard(to, c, true)
  return c
end

local function play(room, bot, name)
  room:handleAddLoseSkills(bot, name, nil, false, true)
  local reply = Request:new(bot, "PlayCard"):getResult(bot)
  lu.assertIsTable(reply)
  lu.assertIsTable(reply.card)
  lu.assertEquals(reply.card.skill, name)
  room:handleUseCardReply(bot, reply)
  return reply
end

function suite:testLiuzhuanCollectsForTwoFriendsAndStopsBeforeFundingOpponents()
  scenario(function(room, bot, enemy, ally)
    fixture.installBlankGenerals(room, {"shu", "wei", "shu", "wu", "wu", "jin", "han", "qun"})
    fixture.installDualGenerals(room, bot, {main = "ziqiao_heg__shu086", deputy = "ziqiao_test__shu_2", kingdom = "shu"})
    bot.serverplayer:setState(fk.Player_Robot)
    local ids = {}
    for i = 1, 3 do table.insert(ids, give(room, enemy, "ziqiao__slash", i, Card.Diamond).id) end
    room:throwCard(ids, "test", enemy, enemy)
    lu.assertEquals(#bot:getPile("ziqiao_liuba_bi"), 2)
    local extra = give(room, enemy, "jink", 4, Card.Diamond)
    room:throwCard({extra.id}, "test", enemy, enemy)
    lu.assertEquals(room:getCardArea(extra.id), Card.DiscardPile)
    local mine, theirs = bot:getHandcardNum(), ally:getHandcardNum()
    room:setPlayerProperty(bot, "phase", Player.Finish)
    room.logic:trigger(fk.EventPhaseStart, bot, {phase = Player.Finish})
    lu.assertEquals(#bot:getPile("ziqiao_liuba_bi"), 0)
    lu.assertEquals(bot:getHandcardNum(), mine + 2)
    lu.assertEquals(ally:getHandcardNum(), theirs + 2)
  end)
end

function suite:testGongqinPrefersFourSuitsForDyingFriend()
  scenario(function(room, bot, enemy, ally)
    bot.serverplayer:setState(fk.Player_Robot)
    fixture.installDualGenerals(room, bot, {main = "ziqiao_heg__jinhan092", deputy = "ziqiao_test__jin_2", kingdom = "jin"})
    room:setPlayerProperty(ally, "kingdom", "jin")
    for _, suit in ipairs({Card.Diamond, Card.Club, Card.Spade, Card.Heart}) do
      give(room, bot, "ziqiao__slash", 4, suit)
    end
    room:setPlayerProperty(ally, "hp", 0)
    room.logic:trigger(fk.EnterDying, ally, {who = ally})
    lu.assertEquals(ally.hp, 1)
  end)
end

function suite:testDimengTransfersTheLargerHandAndPaysTheExactGap()
  scenario(function(room, bot, enemy, ally)
    give(room, bot, "ziqiao__lightning")
    local card = give(room, enemy, "ziqiao__peach")
    local reply = play(room, bot, "ziqiao__skill_wu014_2")
    lu.assertEquals(#reply.card.subcards, 1)
    lu.assertEquals(room:getCardOwner(card.id).id, ally.id)
  end)
end

function suite:testShangyiDiscardsOnePerBlackSuit()
  scenario(function(room, bot, enemy)
    for _, suit in ipairs({Card.Spade, Card.Spade, Card.Club}) do give(room, enemy, "ziqiao__slash", 4, suit) end
    play(room, bot, "ziqiao__skill_wu017_1")
    lu.assertEquals(enemy:getHandcardNum(), 1)
  end)
end

function suite:testTairanNeverSpendsLastHp()
  scenario(function(room, bot)
    local name = "ziqiao__skill_jin002_1"
    room:setPlayerProperty(bot, "hp", 1)
    give(room, bot, "ziqiao__slash")
    lu.assertEquals(room:askToNumber(bot, {min = 0, max = 1, skill_name = name, prompt = "#ziqiao__skill_jin002_1-loss"}), 0)
    lu.assertEquals(room:askToNumber(bot, {min = 1, max = 3, skill_name = "ziqiao__skill_jin022b_1",
      prompt = "#ziqiao__skill_jin022b_1-range:::3"}), 3)
  end)
end

function suite:testWuhuoDeclaresAndJudgesAtPlay()
  scenario(function(room, bot)
    local reply = play(room, bot, "ziqiao__skill_am_jin039_1")
    lu.assertIsString(reply.interaction_data)
    lu.assertEquals(#bot:getPile("ziqiao_wu"), 1)
    lu.assertEquals(bot:getMark("ziqiao_wuhuo-turn"), 1)
  end)
end

function suite:testMoumoConsumesOnlyTheTargetsPower()
  scenario(function(room, bot, enemy)
    local c = give(room, enemy, "ziqiao__jink")
    enemy:addToPile("ziqiao_quan", {c.id}, true, "test")
    local reply = play(room, bot, "ziqiao__skill_am_weishujin028_3")
    lu.assertEquals(reply.targets, {enemy.id})
    lu.assertEquals(#enemy:getPile("ziqiao_quan"), 0)
    lu.assertTrue(table.contains(bot:getTableMark("ziqiao_moumo_names-turn"), reply.interaction_data))
  end)
end

function suite:testXumingUsesTheSelectedMaterial()
  scenario(function(room, bot)
    local material = give(room, bot, "ziqiao__lightning")
    local reply = play(room, bot, "ziqiao__skill_shuhan053_1")
    lu.assertEquals(reply.card.subcards, {material.id})
    lu.assertTrue(bot:getHandcardNum() >= 3)
  end)
end

function suite:testFangquanOnlyPaysForAnAlly()
  scenario(function(room, bot, enemy, ally)
    give(room, bot, "ziqiao__lightning")
    local name = "ziqiao__skill_shu013_2"
    local function offer(targets)
      return room:askToChooseCardsAndPlayers(bot, {targets = targets, min_num = 1, max_num = 1,
        min_card_num = 1, max_card_num = 1, pattern = ".|.|.|hand", will_throw = true,
        prompt = "#ziqiao__skill_shu013_2-pay", skill_name = name, cancelable = true})
    end
    local refused = offer({enemy})
    lu.assertEquals(#refused, 0)
    local tos, cards = offer({enemy, ally})
    lu.assertEquals(tos[1].id, ally.id)
    lu.assertEquals(#cards, 1)
  end)
end

function suite:testZhuLingTargetsEnemyAndDrawsBeforeSlash()
  scenario(function(room, bot, enemy)
    room:handleAddLoseSkills(bot, "ziqiao__skill_wei060_1", nil, false, true)
    room:setPlayerProperty(bot, "hp", 3)
    local before = bot:getHandcardNum()
    room.logic:trigger(fk.EventPhaseStart, bot, {phase = Player.Play})
    lu.assertTrue(bot:getHandcardNum() > before)
    lu.assertEquals(bot:usedSkillTimes("ziqiao__skill_wei060_1", Player.HistoryTurn), 1)
  end)
end

function suite:testImperialOrderPhysicalCardRevealsOnlyHiddenSeat()
  scenario(function(room, bot, enemy)
    enemy:hideGeneral(true)
    enemy:hideGeneral(false)
    room:setPlayerProperty(enemy, "kingdom", "unknown")
    enemy.serverplayer:setState(fk.Player_Robot)
    local order = give(room, bot, "ziqiao__imperial_order")
    local reply = Request:new(bot, "PlayCard"):getResult(bot)
    lu.assertIsTable(reply)
    lu.assertEquals(reply.card, order.id)
    local use = room:handleUseCardReply(bot, reply)
    if use then room:useCard(use) end
    lu.assertTrue(enemy.general ~= "anjiang" or enemy.deputyGeneral ~= "anjiang")
    lu.assertEquals(enemy:getHandcardNum(), 1)
  end)
end

function suite:testQuanjiPutsDiscardedCardOnEnemy()
  scenario(function(room, bot)
    room:handleAddLoseSkills(bot, "ziqiao__skill_am_weishujin028_1", nil, false, true)
    local c = give(room, bot, "ziqiao__jink")
    room:throwCard({c.id}, "test", bot, bot)
    local holder = table.find(room.players, function(to) return table.contains(to:getPile("ziqiao_quan"), c.id) end)
    lu.assertNotNil(holder)
    lu.assertTrue(bot.ai:isEnemy(holder))
  end)
end

function suite:testHuailunUsesDistributionRequestUntilAllCardsAreGiven()
  scenario(function(room, bot, enemy, ally)
    room:handleAddLoseSkills(bot, "ziqiao__skill_am_jin039_2", nil, false, true)
    for i = 1, 4 do bot:addToPile("ziqiao_wu", {give(room, bot, "ziqiao__jink", i).id}, true, "test") end
    room.logic:trigger(fk.RoundStart, bot, {})
    lu.assertEquals(#bot:getPile("ziqiao_wu"), 0)
    lu.assertEquals(ally:getHandcardNum(), 4)
  end)
end

function suite:testBotongUsesThreeTypesToRecoverThenGivesMaterials()
  scenario(function(room, bot, enemy, ally)
    room:setPlayerProperty(bot, "hp", 1)
    give(room, bot, "ziqiao__slash")
    give(room, bot, "ziqiao__lightning")
    room:moveCardTo(give(room, bot, "ziqiao__nioh_shield"), Card.PlayerEquip, bot, fk.ReasonPut)
    local reply = play(room, bot, "ziqiao__skill_han012_2")
    lu.assertEquals(#reply.card.subcards, 3)
    lu.assertEquals(reply.interaction_data, "ziqiao__peach")
    lu.assertEquals(bot.hp, 2)
    lu.assertEquals(ally:getHandcardNum(), 3)
  end)
end

function suite:testFenmingChainsAnEnemyAndDiscardsOnSecondAction()
  scenario(function(room, bot, enemy)
    give(room, enemy, "ziqiao__jink")
    local name = "ziqiao__skill_wu023_1"
    play(room, bot, name)
    lu.assertTrue(bot.chained and enemy.chained)
    local reply = Request:new(bot, "PlayCard"):getResult(bot)
    lu.assertIsTable(reply)
    lu.assertEquals(reply.interaction_data, name .. "-discard-all")
    room:handleUseCardReply(bot, reply)
    lu.assertTrue(enemy:isKongcheng())
  end)
end

function suite:testZhefuVictimPaysMatchingCardInsteadOfDying()
  scenario(function(room, bot)
    room:setPlayerProperty(bot, "hp", 1)
    local c = give(room, bot, "ziqiao__jink")
    give(room, bot, "ziqiao__slash")
    local cards = room:askToDiscard(bot, {min_num = 1, max_num = 1, include_equip = true, pattern = "jink",
      skill_name = "ziqiao__skill_jin026_1", prompt = "#ziqiao-zhefu-discard:::jink", cancelable = true})
    lu.assertEquals(cards, {c.id})
  end)
end

function suite:testHandLossUsesOnlyVisibleInformation()
  scenario(function(room, bot, enemy)
    give(room, enemy, "ziqiao__jink", 8, Card.Club)
    give(room, enemy, "ziqiao__slash", 8, Card.Club)
    local ids = room:askToChooseCards(bot, {target = enemy, flag = "h", min = 1, max = 2,
      skill_name = "ziqiao__skill_jin026_2", prompt = "#ziqiao_yidu-reveal::" .. enemy.id .. ":ziqiao__skill_jin026_2"})
    lu.assertEquals(#ids, 1)
  end)
end

function suite:testTaoluanPrefersHidingZhangRangAsDeputy()
  scenario(function(room, bot)
    fixture.installDualGenerals(room, bot, {main = "ziqiao_test__han_2", deputy = "ziqiao_heg__han004", kingdom = "han"})
    local choice = room:askToChoice(bot, {
      choices = {"mainGeneral", "deputyGeneral"}, skill_name = "ziqiao__skill_han004_1",
      prompt = "#ziqiao__skill_han004_1-hide",
    })
    lu.assertEquals(choice, "deputyGeneral")
  end)
end

function suite:testTaoluanUsesHiddenGeneralForJink()
  scenario(function(room, bot, enemy)
    fixture.installDualGenerals(room, bot, {main = "ziqiao_heg__han004", deputy = "ziqiao_test__han_2", kingdom = "han"})
    bot:hideGeneral(false)
    local hp = bot.hp
    room:setPlayerMark(bot, MarkEnum.RevealProhibited, {"m"})
    room:useVirtualCard("ziqiao__slash", nil, enemy, bot, "test", true)
    lu.assertEquals(bot.hp, hp - 1)
    lu.assertEquals(bot.general, "anjiang")
    room:setPlayerMark(bot, MarkEnum.RevealProhibited, 0)
    room:useVirtualCard("ziqiao__slash", nil, enemy, bot, "test", true)
    lu.assertEquals(bot.hp, hp - 1)
    lu.assertEquals(bot.general, "ziqiao_heg__han004")
  end)
end

function suite:testPiananUsesOppositeColorAndStopsSlash()
  scenario(function(room, bot, enemy)
    room:handleAddLoseSkills(bot, "ziqiao__skill_qunhan030_2", nil, false, true)
    local c = give(room, bot, "ziqiao__lightning", 5, Card.Spade)
    local slash = give(room, enemy, "ziqiao__slash", 2, Card.Heart)
    local hp = bot.hp
    room:useCard{from = enemy, tos = {bot}, card = slash}
    lu.assertEquals(room:getCardArea(c.id), Card.DiscardPile)
    lu.assertEquals(bot.hp, hp)
    lu.assertTrue(table.contains(bot:getTableMark("ziqiao_pianan_colors-turn"), Card.Black))
  end)
end

function suite:testSijuUsesTranslatedChoiceAndTurnsOver()
  scenario(function(room, bot, enemy)
    fixture.installBlankGenerals(room, {"shu", "wei", "wei", "wei", "wei", "wei", "wei", "wei"})
    room:setPlayerProperty(enemy, "hp", 1)
    local reply = play(room, bot, "ziqiao__skill_shujin096_2")
    lu.assertIsString(reply.interaction_data)
    lu.assertFalse(bot.faceup)
  end)
end

function suite:testKuangfuTradesAnEquipmentForAnAttack()
  scenario(function(room, bot, enemy)
    local c = give(room, enemy, "ziqiao__nioh_shield")
    room:moveCardTo(c, Card.PlayerEquip, enemy, fk.ReasonPut)
    local before = {}
    for _, to in ipairs(room.players) do before[to] = to.hp end
    play(room, bot, "ziqiao__skill_qun017_1")
    lu.assertEquals(room:getCardArea(c.id), Card.DiscardPile)
    local hit = table.find(room.players, function(to) return to.hp < before[to] end)
    lu.assertNotNil(hit)
    lu.assertTrue(bot.ai:isEnemy(hit))
  end)
end

function suite:testZongxuanPutsBadDrawOnEnemyDeckTop()
  scenario(function(room, bot)
    room:handleAddLoseSkills(bot, "ziqiao__skill_wuhan030_1", nil, false, true)
    local c = give(room, bot, "ziqiao__lightning")
    room:throwCard({c.id}, "test", bot, bot)
    lu.assertEquals(room.draw_pile[1], c.id)
  end)
end

function suite:testYibianChoosesEnemiesOnVirtualSlashRequest()
  scenario(function(room, bot)
    local use = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets").selectVirtualCard(room, bot, {
      name = "ziqiao__slash", skill_name = "ziqiao__skill_qun044045_2", prompt = "#ziqiao_yibian-slash", cancelable = true})
    lu.assertNotNil(use)
    lu.assertTrue(bot.ai:isEnemy(use.tos[1]))
  end)
end

function suite:testWendaoTakesEquipmentFromEnemy()
  scenario(function(room, bot, enemy)
    fixture.installBlankGenerals(room, {"wei", "shu", "wei", "shu", "shu", "qun", "han", "jin"})
    -- 清空随机起手牌时可能已有【太平要术】入弃牌堆，〖问道〗会优先取得它。
    local existing = table.filter(room.discard_pile, function(id)
      return Fk:getCardById(id).name == "ziqiao__peace_spell"
    end)
    if #existing > 0 then room:moveCardTo(existing, Card.Void, nil, fk.ReasonJustMove) end
    local spell = give(room, enemy, "ziqiao__peace_spell")
    room:moveCardTo(spell, Card.PlayerEquip, enemy, fk.ReasonPut)
    give(room, bot, "ziqiao__slash")
    give(room, bot, "ziqiao__slash")
    play(room, bot, "ziqiao__skill_em_qun010_3")
    lu.assertTrue(table.contains(bot:getCardIds("h"), spell.id))
  end)
end

function suite:testJiezhaoCancelsHostileArcheryOnAllies()
  scenario(function(room, bot, caster, ally)
    local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    room:handleAddLoseSkills(bot, "ziqiao__skill_jin038_1", nil, false, true)
    local use = UseCardData:new {
      from = caster, card = Fk:cloneCard("ziqiao__archery_attack"),
      tos = {bot, ally}, subTos = {{}, {}},
    }
    room.logic:trigger(A.SupportFinished, caster, {use = use, entry = {support = {player = bot.id}}})
    lu.assertEquals(use.tos, {})
  end)
end

function suite:testChengliuRevealsToHitTwoChainedEnemies()
  scenario(function(room, bot, first, _, second)
    fixture.installDualGenerals(room, bot, {main = "ziqiao_heg__jin013", deputy = "ziqiao_test__jin_2", kingdom = "jin"})
    bot:hideGeneral(false)
    first:setChainState(true)
    second:setChainState(true)
    local hp = second.hp
    room:useVirtualCard("ziqiao__slash", nil, bot, first, "test", true)
    lu.assertEquals(second.hp, hp - 1)
    lu.assertEquals(bot.general, "ziqiao_heg__jin013")
  end)
end

function suite:testWukuReplaysArcheryWithTreasure()
  scenario(function(room, bot, enemy)
    fixture.installBlankGenerals(room, {"wei", "shu", "shu", "shu", "shu", "wei", "wei", "wei"})
    for i = 6, 8 do
      local ally = room.players[i]
      room:moveCardTo(give(room, ally, "ziqiao__vine"), Card.PlayerEquip, ally, fk.ReasonPut)
    end
    local U = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_jin"
    local seal = give(room, bot, "ziqiao__jade_seal")
    room:moveCardTo(seal, Card.PlayerEquip, bot, fk.ReasonPut)
    U.recordUse(bot, Fk:cloneCard("ziqiao__archery_attack"))
    local hp = enemy.hp
    play(room, bot, "ziqiao__skill_jin006_3")
    lu.assertEquals(room:getCardArea(seal.id), Card.DiscardPile)
    lu.assertEquals(enemy.hp, hp - 1)
  end)
end

function suite:testDuanliangSharesDrawOnlyWithOwnSide()
  scenario(function(room, bot, enemy, ally)
    room:handleAddLoseSkills(bot, "ziqiao__skill_wei010_1", nil, false, true)
    room.logic:trigger(fk.EventPhaseSkipped, enemy, {phase = Player.Draw})
    lu.assertEquals(bot:getHandcardNum() + ally:getHandcardNum(), 1)
    lu.assertEquals(enemy:getHandcardNum(), 0)
  end)
end

function suite:testPiaoluPaysOwnEquipmentForLethalDamage()
  scenario(function(room, bot, enemy)
    fixture.installBlankGenerals(room, {"wei", "shu", "wei", "shu", "shu", "shu", "wei", "wei"})
    room:handleAddLoseSkills(bot, "ziqiao__skill_qun081_1", nil, false, true)
    local treasure = give(room, bot, "ziqiao__jade_seal")
    room:moveCardTo(treasure, Card.PlayerEquip, bot, fk.ReasonPut)
    room:setPlayerProperty(enemy, "hp", 2)
    room:useVirtualCard("ziqiao__slash", nil, bot, enemy, "test", true)
    lu.assertEquals(room:getCardArea(treasure.id), Card.DiscardPile)
    lu.assertTrue(enemy.dead)
  end)
end

function suite:testPiaoluValuesKnownTreasureInEnemyHand()
  scenario(function(room, bot, enemy)
    fixture.installBlankGenerals(room, {"wei", "shu", "wei", "shu", "shu", "shu", "wei", "wei"})
    room:handleAddLoseSkills(bot, "ziqiao__skill_qun081_1", nil, false, true)
    local treasure = give(room, enemy, "ziqiao__jade_seal")
    room:setPlayerProperty(enemy, "hp", 4)
    room:useVirtualCard("ziqiao__slash", nil, bot, enemy, "test", true)
    lu.assertEquals(room:getCardArea(treasure.id), Card.DiscardPile)
    lu.assertEquals(enemy.hp, 2)
  end)
end

function suite:testPiaoluKeepsTreasureAgainstWeakFaction()
  scenario(function(room, bot, enemy)
    room:handleAddLoseSkills(bot, "ziqiao__skill_qun081_1", nil, false, true)
    local treasure = give(room, bot, "ziqiao__jade_seal")
    room:moveCardTo(treasure, Card.PlayerEquip, bot, fk.ReasonPut)
    room:setPlayerProperty(enemy, "hp", 2)
    room:useVirtualCard("ziqiao__slash", nil, bot, enemy, "test", true)
    lu.assertEquals(room:getCardArea(treasure.id), Card.PlayerEquip)
    lu.assertEquals(enemy.hp, 1)
  end)
end

local function twoSides(room)
  fixture.installBlankGenerals(room, {"wei", "shu", "wei", "shu", "wei", "shu", "wei", "shu"})
end

function suite:testMizhaoGivesToAllyBeforeChoosingOpponent()
  scenario(function(room, bot, enemy)
    twoSides(room)
    local card = give(room, bot, "ziqiao__slash", 13)
    give(room, enemy, "ziqiao__slash", 1)
    local hp = enemy.hp
    local reply = play(room, bot, "ziqiao__skill_han001_2")
    lu.assertEquals(reply.card.subcards, {card.id})
    lu.assertTrue(bot.ai:isFriend(room:getPlayerById(reply.targets[1])))
    lu.assertEquals(enemy.hp, hp - 1)
  end)
end

function suite:testKannanWinsAndChoosesCardForBonus()
  scenario(function(room, bot, enemy)
    twoSides(room)
    local loot = give(room, enemy, "ziqiao__slash", 1)
    give(room, bot, "ziqiao__slash", 13)
    play(room, bot, "ziqiao__skill_han017_1")
    lu.assertEquals(bot:getMark("@[ziqiao_kannan_damage]-turn"), 1)
    lu.assertTrue(table.contains(bot:getCardIds("h"), loot.id))
  end)
end

function suite:testMouzhuTakesFromLargerEnemyHand()
  scenario(function(room, bot, enemy)
    give(room, enemy, "ziqiao__jink")
    give(room, enemy, "ziqiao__slash")
    play(room, bot, "ziqiao__skill_han005_1")
    lu.assertEquals(bot:getHandcardNum(), 1)
    lu.assertEquals(enemy:getHandcardNum(), 1)
  end)
end

function suite:testShiduReturnsHalfOfActualCombinedHand()
  scenario(function(room, bot, enemy)
    twoSides(room)
    for i = 1, 5 do give(room, enemy, "ziqiao__slash", i) end
    give(room, bot, "ziqiao__jink", 13)
    play(room, bot, "ziqiao__skill_jin008_2")
    lu.assertEquals(bot:getHandcardNum(), 2)
    lu.assertEquals(enemy:getHandcardNum(), 2)
  end)
end

function suite:testLuyiOffersTrickAndKeepsHighCardForContest()
  scenario(function(room, bot, enemy)
    twoSides(room)
    give(room, enemy, "ziqiao__slash", 2)
    local offer = give(room, bot, "ziqiao__lightning", 1)
    give(room, bot, "ziqiao__slash", 13)
    local reply = play(room, bot, "ziqiao__skill_jinwu055_1")
    lu.assertEquals(reply.card.subcards, {offer.id})
    lu.assertTrue(table.contains(bot:getCardIds("h"), offer.id))
    lu.assertTrue(enemy:isKongcheng())
  end)
end

local function setupFangzhu(room, bot)
  twoSides(room)
  fixture.installDualGenerals(room, bot, {
    main = "ziqiao_heg__wei014", deputy = "ziqiao_test__wei_2", kingdom = "wei", hp = 2,
  })
  for _, p in ipairs(room.players) do
    if p.kingdom == "shu" then p:turnOver() end
  end
end

function suite:testHiddenFangzhuCanDenyATurnEvenWhenFourDiscardsArePossible()
  scenario(function(room, bot, enemy)
    setupFangzhu(room, bot)
    bot:hideGeneral(false)
    bot:hideGeneral(true)
    room:setPlayerProperty(bot, "kingdom", "unknown")
    enemy:turnOver()
    enemy.serverplayer:setState(fk.Player_Robot)
    give(room, enemy, "ziqiao__slash")
    give(room, enemy, "ziqiao__jink")
    room:damage { from = enemy, to = bot, damage = 1 }
    lu.assertEquals(bot.general, "ziqiao_heg__wei014")
    lu.assertEquals(bot:usedSkillTimes("ziqiao__skill_wei014_2", Player.HistoryTurn), 1)
    lu.assertEquals(enemy:getHandcardNum(), enemy.faceup and 0 or 4)
  end)
end

local function compareFangzhuTargets(delayed)
  scenario(function(room, bot, enemy, ally)
    setupFangzhu(room, bot)
    enemy:turnOver()
    ally:turnOver()
    lu.assertTrue(enemy.faceup)
    lu.assertFalse(ally.faceup)
    if delayed then
      local card = room:printCard("ziqiao__indulgence", Card.Heart, 6)
      room:moveCardTo(card, Card.PlayerJudge, enemy, fk.ReasonPut)
    end
    room:damage { from = enemy, to = bot, damage = 1 }
    lu.assertEquals(ally:getHandcardNum(), 0)
    lu.assertFalse(ally.faceup)
    lu.assertEquals(enemy:getHandcardNum(), 2)
  end)
end

function suite:testFangzhuDeniesAFullTurnToFaceupEnemy()
  compareFangzhuTargets(false)
end

function suite:testFangzhuExcludesStackedAllyEvenWhenEnemyHasIndulgence()
  compareFangzhuTargets(true)
end

function suite:testFangzhuForecastDoesNotInspectOtherHands()
  scenario(function(room, bot, enemy)
    setupFangzhu(room, bot)
    enemy:turnOver()
    local Fangzhu = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.fangzhu"
    local function forecast(name)
      local ids = {}
      for i = 1, 4 do ids[i] = room:printCard(name, Card.Heart, i).id end
      room:obtainCard(enemy, ids, false)
      local value = Fangzhu.score(bot.ai, enemy)
      room:throwCard(ids, "test", enemy, enemy)
      return value
    end
    local short = forecast("ziqiao__slash")
    lu.assertTrue(short > 0)
    lu.assertAlmostEquals(forecast("ziqiao__threaten_emperor"), short, 1e-8)
  end)
end

function suite:testFangzhuDeclinesWhenOnlyAlliesLoseTurnsAndOpponentsGainCards()
  scenario(function(room, bot, enemy)
    setupFangzhu(room, bot)
    room:damage { from = enemy, to = bot, damage = 1 }
    lu.assertEquals(bot:usedSkillTimes("ziqiao__skill_wei014_2", Player.HistoryTurn), 0)
  end)
end

function suite:testFangzhuChoosesFourShortNamesAndStaysAlive()
  scenario(function(room, bot)
    room:setPlayerProperty(bot, "hp", 1)
    bot:turnOver()
    for i = 1, 4 do give(room, bot, "ziqiao__slash", i) end
    give(room, bot, "ziqiao__threaten_emperor")
    local ids = room:askToDiscard(bot, {min_num = 4, max_num = 4, include_equip = true,
      skill_name = "ziqiao__skill_wei014_2", prompt = "#ziqiao__skill_wei014_2-discard", cancelable = true})
    lu.assertEquals(#ids, 4)
    local length = 0
    for _, id in ipairs(ids) do length = length + utf8.len(Fk:translate(Fk:getCardById(id).name)) end
    lu.assertTrue(length <= 7)
  end)
end

function suite:testQiceComparesWholeHandAndLegalNames()
  scenario(function(room, bot)
    twoSides(room)
    give(room, bot, "ziqiao__lightning")
    give(room, bot, "ziqiao__lightning")
    local reply = play(room, bot, "ziqiao__skill_wei020_1")
    lu.assertIsString(reply.interaction_data)
    lu.assertNotEquals(reply.interaction_data, "ziqiao__threaten_emperor")
    lu.assertTrue(bot:getHandcardNum() >= 2)
  end)
end

function suite:testDiaoduMovesFriendlyEquipmentAndTriggersDraw()
  scenario(function(room, bot, _, ally)
    local gear = give(room, ally, "ziqiao__eight_diagram")
    room:moveCardTo(gear, Card.PlayerEquip, ally, fk.ReasonPut)
    room:handleAddLoseSkills(bot, "ziqiao__skill_wu022_1", nil, false, true)
    local turn = GameEvent.Turn:create(TurnData:new(bot, "game_rule", {Player.Start}))
    function turn:main()
      room:setPlayerProperty(bot, "phase", Player.Start)
      room.logic:trigger(fk.EventPhaseStart, bot, {})
    end
    turn:exec()
    lu.assertEquals(room:getCardOwner(gear.id).id, bot.id)
    lu.assertEquals(room:getCardArea(gear.id), Card.PlayerEquip)
    lu.assertTrue(bot:getHandcardNum() > 0)
  end)
end

function suite:testPofuConvertsCounterAndPunishesAttacker()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room.current = enemy
    room:handleAddLoseSkills(bot, "ziqiao__skill_jinwu055_2", nil, false, true)
    local counter = give(room, bot, "ziqiao__nullification")
    local hp, other = bot.hp, enemy.hp
    -- 实体【杀】可被获得，确保机器人在两个选项之间作出选择。
    local slash = give(room, enemy, "ziqiao__slash")
    room:useCard{from = enemy, tos = {bot}, card = slash}
    lu.assertEquals(bot.hp, hp)
    lu.assertEquals(room:getCardArea(counter.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
    lu.assertEquals(enemy.hp, other - 1)
  end)
end

function suite:testLiejieCyclesLowValueRedAndKeepsPeach()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_hanwei032_2", nil, false, true)
    local red = give(room, bot, "ziqiao__lightning", 2, Card.Diamond)
    local peach = give(room, bot, "ziqiao__peach")
    room:damage {from = enemy, to = bot, damage = 1}
    lu.assertEquals(room:getCardArea(red.id), Card.DiscardPile)
    lu.assertTrue(table.contains(bot:getCardIds("h"), peach.id))
    lu.assertEquals(bot:getHandcardNum(), 3)
  end)
end

function suite:testXibiePreventsLethalDamageToAlly()
  scenario(function(room, bot, enemy, ally)
    room:handleAddLoseSkills(bot, "ziqiao__skill_shu017_2", nil, false, true)
    room:setPlayerProperty(ally, "hp", 1)
    room:damage {from = enemy, to = ally, damage = 1}
    lu.assertFalse(ally.dead)
    lu.assertEquals(ally.hp, 1)
  end)
end

function suite:testJieshouStopsAtOneHpWhenNobodyCanReveal()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_shujin082_1", nil, false, true)
    room:setPlayerProperty(bot, "hp", 1)
    give(room, enemy, "ziqiao__jink")
    give(room, bot, "ziqiao__jink")
    room:useVirtualCard("ziqiao__slash", nil, enemy, bot, "test", true)
    lu.assertTrue(enemy:isKongcheng())
    lu.assertEquals(bot:getMark("ziqiao__skill_shujin082_1-turn"), 1)
    lu.assertEquals(bot.hp, 1)
  end)
end

function suite:testJuxianDrawsWhenRivalFactionsContainOneAnother()
  scenario(function(room, bot, enemy)
    room:handleAddLoseSkills(bot, "ziqiao__skill_qunhan068_2", nil, false, true)
    local cost = give(room, bot, "ziqiao__lightning")
    room.logic:trigger(fk.CardEffectFinished, bot, CardEffectData:new{
      from = enemy, to = bot, card = Fk:cloneCard("ziqiao__indulgence")})
    lu.assertEquals(room:getCardOwner(cost.id).id, bot.id)
    lu.assertEquals(bot:getHandcardNum(), 2)
  end)
end

function suite:testJuxianPrefersOneDamageOverDrawingWithCheapCost()
  scenario(function(room, bot)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_qunhan068_2", nil, false, true)
    local cost = give(room, bot, "ziqiao__lightning")
    local sum = 0
    for _, p in ipairs(room.players) do sum = sum + p.hp end
    room.logic:trigger(fk.CardEffectFinished, bot, CardEffectData:new{
      from = room.players[2], to = bot, card = Fk:cloneCard("ziqiao__indulgence")})
    for _, p in ipairs(room.players) do sum = sum - p.hp end
    lu.assertEquals(sum, 1)
    lu.assertEquals(room:getCardArea(cost.id), Card.DiscardPile)
  end)
end

function suite:testJincaiAddsAnAllyToDrawTrick()
  scenario(function(room, bot, _, ally)
    room:handleAddLoseSkills(bot, "ziqiao__skill_shuqun072_2", nil, false, true)
    local use = UseCardData:new {from = bot, tos = {bot}, subTos = {{}}, card = Fk:cloneCard("ziqiao__foresight")}
    room.logic:trigger(fk.AfterCardTargetDeclared, bot, use)
    lu.assertTrue(table.contains(use.tos, ally))
  end)
end

function suite:testJianmuRemovesEnemyBeneficiaryAndTakesCard()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_am_qunhan068_1", nil, false, true)
    local id = give(room, enemy, "ziqiao__slash").id
    local use = UseCardData:new {from = bot, tos = {enemy}, subTos = {{}}, card = Fk:cloneCard("ziqiao__foresight")}
    room.logic:trigger(fk.AfterCardTargetDeclared, bot, use)
    lu.assertEquals(#use.tos, 0)
    lu.assertTrue(table.contains(bot:getCardIds("h"), id))
  end)
end

function suite:testJingchuRemovesWellSuppliedOpponentWithEightPresent()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_han047_2", nil, false, true)
    for _ = 1, 3 do give(room, enemy, "ziqiao__jink") end
    room:useVirtualCard("ziqiao__foresight", nil, bot, bot, "test", true)
    lu.assertTrue(enemy:isRemoved())
  end)
end

function suite:testQiongjieCanRemoveCheapDeputyAtFullHealth()
  scenario(function(room, bot, _, ally)
    local skill = "ziqiao__skill_han027_2"
    room:handleAddLoseSkills(bot, skill, nil, false, true)
    local last = give(room, ally, "ziqiao__slash")
    local old = bot.deputyGeneral
    room:throwCard(last, "test", ally, ally)
    lu.assertNotEquals(bot.deputyGeneral, old)
    lu.assertEquals(ally:getHandcardNum(), 2)
  end)
end

function suite:testWangguiHidesLowValueDeputyWithVulnerableEnemy()
  scenario(function(room, bot, enemy)
    fixture.installDualGenerals(room, bot, {main = "ziqiao_heg__wei084", deputy = "ziqiao_test__wei_2", kingdom = "wei"})
    room:setPlayerProperty(enemy, "hp", 2)
    room:damage {from = enemy, to = bot, damage = 1, card = Fk:cloneCard("ziqiao__slash", Card.Spade, 5)}
    lu.assertEquals(bot.deputyGeneral, "anjiang")
  end)
end

function suite:testRangjieRecoversByPuttingNonHeartOnTop()
  scenario(function(room, bot, enemy)
    room:handleAddLoseSkills(bot, "ziqiao__skill_han042_1", nil, false, true)
    local top = give(room, bot, "ziqiao__lightning", 2, Card.Club)
    local hp = bot.hp
    room:useVirtualCard("ziqiao__slash", nil, enemy, bot, "test", true)
    lu.assertEquals(bot.hp, hp)
    lu.assertEquals(room.draw_pile[1], top.id)
  end)
end

function suite:testChuhaiChoosesTwoUndefendedTargetsAndEarnsSkill()
  scenario(function(room, bot)
    twoSides(room)
    give(room, bot, "ziqiao__lightning")
    give(room, bot, "ziqiao__lightning")
    local reply = play(room, bot, "ziqiao__skill_wujin046_1")
    lu.assertEquals(#reply.targets, 2)
    lu.assertTrue(bot:hasSkill("ziqiao__skill_wu003_2"))
  end)
end

function suite:testJuyiPreservesStrongTeamButDrawsAsDeputy()
  scenario(function(room, bot)
    twoSides(room)
    local name = "ziqiao_heg__weiwu050"
    fixture.installDualGenerals(room, bot, {main = name, deputy = "ziqiao_test__wei_2", kingdom = "wei"})
    room:setTag("ziqiao_juyi_seen", false)
    room.logic:trigger(fk.GeneralRevealed, bot, {m = name})
    lu.assertEquals(bot.kingdom, "wei")
    lu.assertEquals(bot:getHandcardNum(), 0)
    fixture.installDualGenerals(room, bot, {main = "ziqiao_test__wei_1", deputy = name, kingdom = "wei"})
    room:setTag("ziqiao_juyi_seen", false)
    local n, hand = 0, bot:getHandcardNum()
    for _ in pairs(require("packages.hegemony.util").getKingdomPlayersNum(room)) do n = n + 1 end
    room.logic:trigger(fk.GeneralRevealed, bot, {d = name})
    lu.assertEquals(bot.kingdom, "wei")
    lu.assertEquals(bot:getHandcardNum(), hand + n)
  end)
end

function suite:testJinuFavoursStoredSlashWhenOpponentCanRespond()
  scenario(function(room, bot, enemy)
    twoSides(room)
    fixture.installDualGenerals(room, bot, {main = "ziqiao_heg__jin076", deputy = "ziqiao_test__jin_2", kingdom = "jin"})
    for _, to in ipairs(room:getOtherPlayers(bot)) do
      if to.kingdom == "wei" then room:setPlayerProperty(to, "kingdom", "jin") end
    end
    local hand = give(room, bot, "ziqiao__slash", 5)
    local stored = give(room, bot, "ziqiao__slash", 5)
    bot:addToPile("$ziqiao_nu_jinu", {stored.id}, false, "ziqiao__skill_jin076_1")
    for _, to in ipairs({enemy, bot:getLastAlive()}) do give(room, to, "ziqiao__jink") end
    local reply = Request:new(bot, "PlayCard"):getResult(bot)
    lu.assertEquals(reply.card, stored.id)
    lu.assertTrue(table.contains(bot:getCardIds("h"), hand.id))
  end)
end

function suite:testWangguiRevealsDeputyWhenAlliesBenefit()
  scenario(function(room, bot, enemy)
    fixture.installDualGenerals(room, bot, {main = "ziqiao_heg__wei084", deputy = "ziqiao_test__wei_2", kingdom = "wei"})
    bot:hideGeneral(true)
    room:damage {from = enemy, to = bot, damage = 1, card = Fk:cloneCard("ziqiao__slash", Card.Spade, 5)}
    lu.assertEquals(bot.deputyGeneral, "ziqiao_test__wei_2")
  end)
end

function suite:testXingzhuTurnsEquipmentIntoGroupDraw()
  scenario(function(room, bot)
    twoSides(room)
    for _, p in ipairs(room.players) do
      if p.kingdom == "wei" then p:setChainState(true) end
    end
    local gear = give(room, bot, "ziqiao__chitu")
    room:moveCardTo(gear, Card.PlayerEquip, bot, fk.ReasonPut)
    local reply = play(room, bot, "ziqiao__skill_wu038_1")
    lu.assertEquals(reply.interaction_data, "ziqiao_xingzhu_use")
    lu.assertEquals(bot:getHandcardNum(), 1)
  end)
end

function suite:testZhuikongStopsEnemyDamage()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_han008_1", nil, false, true)
    room:setPlayerProperty(bot, "hp", 2)
    give(room, bot, "ziqiao__slash", 13)
    give(room, enemy, "ziqiao__slash", 2)
    room.current = enemy
    room:setPlayerProperty(enemy, "phase", Player.Start)
    room.logic:trigger(fk.EventPhaseStart, enemy, {phase = Player.Start})
    lu.assertEquals(enemy:getMark("@@ziqiao__skill_han008_1_no_damage-turn"), 1)
  end)
end

function suite:testChengzhaoTriggersAfterGainingTwoCards()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_han010_1", nil, false, true)
    local turn = GameEvent.Turn:create(TurnData:new(bot, "game_rule", {Player.Play}))
    local hp = enemy.hp
    function turn:main()
      give(room, bot, "ziqiao__slash", 13)
      give(room, bot, "ziqiao__slash", 1)
      give(room, enemy, "ziqiao__slash", 2)
      room.logic:trigger(fk.TurnEnd, bot, self.data)
    end
    turn:exec()
    lu.assertEquals(enemy.hp, hp - 1)
  end)
end

function suite:testShuangrenWinsAndHitsSecondEnemy()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_qun015_1", nil, false, true)
    give(room, bot, "ziqiao__slash", 13)
    give(room, enemy, "ziqiao__slash", 1)
    local hp = 0
    for _, to in ipairs(room.players) do hp = hp + to.hp end
    room.logic:trigger(fk.EventPhaseStart, bot, {phase = Player.Play})
    for _, to in ipairs(room.players) do hp = hp - to.hp end
    lu.assertEquals(hp, 2)
  end)
end

function suite:testLierenWinsAndObtainsPublicEquipment()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_shu015_2", nil, false, true)
    give(room, bot, "ziqiao__slash", 13)
    give(room, enemy, "ziqiao__slash", 1)
    local gear = give(room, enemy, "ziqiao__crossbow")
    room:moveCardTo(gear, Card.PlayerEquip, enemy, fk.ReasonPut)
    room:useVirtualCard("ziqiao__slash", nil, bot, enemy, "test", true)
    lu.assertTrue(table.contains(bot:getCardIds("h"), gear.id))
  end)
end

function suite:testQiaobianSkipsPlayForValuableBoardMove()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_wei009_1", nil, false, true)
    local gear = give(room, enemy, "ziqiao__eight_diagram")
    room:moveCardTo(gear, Card.PlayerEquip, enemy, fk.ReasonPut)
    give(room, bot, "ziqiao__lightning")
    local data = {phase = Player.Play}
    room.logic:trigger(fk.EventPhaseChanging, bot, data)
    lu.assertTrue(data.skipped)
    lu.assertTrue(bot.ai:isFriend(room:getCardOwner(gear.id)))
  end)
end

function suite:testChujianAcceptsLimitedRiskAgainstArmedSeat()
  scenario(function(room, bot, enemy)
    twoSides(room)
    room:handleAddLoseSkills(bot, "ziqiao__skill_han023_1", nil, false, true)
    give(room, bot, "ziqiao__jink")
    give(room, enemy, "ziqiao__slash")
    room.current = enemy
    room:setPlayerProperty(enemy, "phase", Player.Play)
    room.logic:trigger(fk.EventPhaseStart, enemy, {phase = Player.Play})
    lu.assertTrue(table.contains(enemy:getTableMark("ziqiao_han023_chujian_delay-phase"), bot.id))
  end)
end

function suite:testShiluUsesReplacementWhenNoHandCanBeCycled()
  scenario(function(room, bot)
    local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
    local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
    room.disabled_generals = {}
    Discard.reset(room)
    room:setTag(Guest.key, nil)
    room:setBanner("all_kingdoms", {"wei", "shu", "wu", "qun"})
    room.general_pile = {"ziqiao_heg__shu004", "ziqiao_heg__wu012", "ziqiao_heg__qun004"}
    local old = bot.deputyGeneral
    local reply = play(room, bot, "ziqiao__skill_am_wu122_1")
    lu.assertEquals(reply.interaction_data, "ziqiao_shilu_change")
    lu.assertNotEquals(bot.deputyGeneral, old)
    lu.assertTrue(table.contains(bot:getTableMark("ziqiao_shilu-phase"), "ziqiao_shilu_change"))
  end)
end

function suite:testZhuideGivesHeartsToFriendBeforeBurial()
  scenario(function(room, bot, enemy, ally)
    room:handleAddLoseSkills(bot, "ziqiao__skill_han007_2", nil, false, true)
    give(room, bot, "ziqiao__slash", 2, Card.Heart)
    give(room, bot, "ziqiao__jink", 3, Card.Heart)
    give(room, bot, "ziqiao__slash", 4, Card.Spade)
    room:killPlayer {who = bot, killer = enemy, extra_data = {ignorePunishment = true}}
    lu.assertTrue(ally:getHandcardNum() >= 4)
  end)
end

function suite:testYingzhengUsesOnlyPublicDeputyForAlly()
  scenario(function(room, bot, _, ally)
    local function change()
      return room:askToSkillInvoke(bot, {skill_name = "ziqiao__skill_jin020_1",
        prompt = "#ziqiao__skill_jin020_1-change::" .. ally.id})
    end
    lu.assertTrue(change())
    ally:hideGeneral(true)
    lu.assertFalse(change())
  end)
end

function suite:testDiancaiChangesLowValueDeputy()
  scenario(function(room, bot)
    local choice = room:askToChoice(bot, {choices = {"changeDeputy", "Cancel"},
      skill_name = "ziqiao__skill_wu022_2", prompt = "#ziqiao__skill_wu022_2-change"})
    lu.assertEquals(choice, "changeDeputy")
  end)
end

function suite:testYujueHidesMoreValuableVisibleGeneral()
  scenario(function(room, bot, enemy)
    fixture.installDualGenerals(room, enemy, {main = "ziqiao_test__shu_1", deputy = "ziqiao_heg__shu004", kingdom = "shu"})
    local main = "ziqiao_han003_hide_main:::" .. enemy.general
    local deputy = "ziqiao_han003_hide_deputy:::" .. enemy.deputyGeneral
    local choice = room:askToChoice(bot, {choices = {main, deputy}, skill_name = "ziqiao__skill_han003_1",
      prompt = "#ziqiao__skill_han003_1-hide::" .. enemy.id})
    lu.assertEquals(choice, deputy)
  end)
end

function suite:testKanzhenReturnsOneOrderedRowBeforeFeast()
  scenario(function(room, bot)
    local name = "ziqiao__skill_qunhan030_1"
    room:handleAddLoseSkills(bot, name, nil, false, true)
    local jink = give(room, bot, "ziqiao__jink")
    local slash = give(room, bot, "ziqiao__slash")
    local order, before
    fixture.withSkillRequests(room, name, {
      askToArrangeCards = function(self, who, params, original)
        order = original(self, who, params)
        return order
      end,
      askToUseVirtualCard = function(self, who, params, original)
        before = self:getNCards(2)
        return original(self, who, params)
      end,
    }, function()
      room:handleUseCardReply(bot, FkTest.ReplyUseSkill(name, {}, {}))
    end)
    lu.assertEquals(order, {{slash.id, jink.id}})
    lu.assertEquals(before, order[1])
    lu.assertEquals(bot:usedSkillTimes(name, Player.HistoryPhase), 1)
  end)
end

return {name = "ziqiao_robot_skill_decisions"}
