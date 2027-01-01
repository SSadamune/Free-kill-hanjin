local Common = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"

return function(suite, scenario, give, fixture)
  local function giveSkill(room, player, name)
    room:handleAddLoseSkills(player, name, nil, false, true)
  end

  local function clearMarks(room, player)
    for _, mark in ipairs(Common.HEG_MARKS) do
      room:setPlayerMark(player, Common.hegMarkKey(mark), 0)
    end
  end

  local function setup(room, player, enemy)
    for _, p in ipairs(room.players) do
      p:throwAllCards("hej")
      clearMarks(room, p)
      room:setPlayerProperty(p, "kingdom", p == enemy and "shu" or "wei")
      p.ai.personalityAxes = nil
    end
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(enemy, "shield", 0)
  end

  local function play(room, player)
    local reply = Request:new(player, "PlayCard"):getResult(player)
    if type(reply) == "table" then
      local use = room:handleUseCardReply(player, reply)
      if type(use) == "table" then room:useCard(use) end
    end
    return reply
  end

  function suite:testSpDanshouUsesDamageWhenThreeDiscardsPayOff()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      local name = "ziqiao__skill_wu031_1"
      giveSkill(room, player, name)
      give(room, player, "ziqiao__lure_tiger", 2)
      give(room, player, "ziqiao__lure_tiger", 3)
      give(room, player, "ziqiao__lure_tiger", 4)
      room:setPlayerMark(player, Common.LOST_COUNT_MARK, 2)
      room:setPlayerProperty(enemy, "hp", 1)
      room:setPlayerProperty(room.players[5], "kingdom", "jin")
      local reply = play(room, player)
      lu.assertEquals(reply.card.skill, name)
      lu.assertEquals(reply.targets, { enemy.id })
      lu.assertEquals(player:usedSkillTimes(name, Player.HistoryPhase), 1)
      lu.assertTrue(enemy.dead)
    end)
  end

  function suite:testSpYaowuMakesTheRobotPreferARedAttack()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      giveSkill(room, enemy, "ziqiao__skill_qun019_2")
      give(room, player, "ziqiao__slash", 4, Card.Spade)
      local red = give(room, player, "ziqiao__slash", 8, Card.Heart)
      local hp = enemy.hp
      local reply = play(room, player)
      lu.assertEquals(reply.card, red.id)
      lu.assertEquals(enemy.hp, hp - 1)
      lu.assertEquals(player:getHandcardNum(), 2)
    end)
  end

  function suite:testSpMingshiChangesTargetsUntilTheAttackerRevealsBoth()
    scenario(function(room, player, enemy, _, second)
      setup(room, player, enemy)
      room:setPlayerProperty(second, "kingdom", "qun")
      giveSkill(room, enemy, "ziqiao__skill_han035_1")
      player:hideGeneral(true)
      local slash = give(room, player, "ziqiao__slash", 8, Card.Heart)
      local hp = enemy.hp
      local reply = Request:new(player, "PlayCard"):getResult(player)
      if type(reply) == "table" then lu.assertNotEquals(reply.targets, { enemy.id }) end
      Ascension.on_turn_start(room, player)
      lu.assertNotEquals(player.deputyGeneral, "anjiang")
      clearMarks(room, player)
      local hit = play(room, player)
      lu.assertEquals(hit.card, slash.id)
      lu.assertEquals(hit.targets, { enemy.id })
      lu.assertEquals(enemy.hp, hp - 1)
    end)
  end

  function suite:testSpYuanyuPromptsTheRobotToEquipRangeBeforeAttacking()
    scenario(function(room, player, _, _, enemy)
      setup(room, player, enemy)
      giveSkill(room, enemy, "ziqiao__skill_qun058_1")
      room:setPlayerProperty(enemy, "hp", 2)
      lu.assertFalse(player:inMyAttackRange(enemy))
      local weapon = give(room, player, "ziqiao__kylin_bow", 8, Card.Spade)
      local duel = give(room, player, "ziqiao__duel", 10, Card.Club)
      player.ai.personalityAxes = { tactics = 1 }
      lu.assertEquals(play(room, player).card, weapon.id)
      lu.assertTrue(player:inMyAttackRange(enemy))
      local hit = play(room, player)
      lu.assertEquals(hit.card, duel.id)
      lu.assertEquals(hit.targets, { enemy.id })
      lu.assertEquals(enemy.hp, 1)
    end)
  end

  function suite:testSpCountersExistingMizhongByTakingHandEvenWithAnEquipmentCandidate()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      giveSkill(room, enemy, "ziqiao__skill_wu032_1")
      room:setPlayerProperty(enemy, "hp", 1)
      room:setPlayerProperty(room.players[5], "kingdom", "jin")
      give(room, enemy, "ziqiao__jink", 2, Card.Club)
      local weapon = room:printCard("ziqiao__qinggang_sword", Card.Spade, 7)
      room:useCard { from = enemy, tos = { enemy }, card = weapon }
      local slash = give(room, player, "ziqiao__slash", 9, Card.Heart)
      local dismantle = give(room, player, "ziqiao__dismantlement", 6, Card.Spade)
      lu.assertEquals(play(room, player).card, dismantle.id)
      lu.assertEquals(enemy:getHandcardNum(), 0)
      lu.assertEquals(room:getCardArea(weapon.id), Card.PlayerEquip)
      lu.assertEquals(play(room, player).card, slash.id)
      lu.assertTrue(enemy.dead)
    end)
  end

  function suite:testSpMizhongHandValueRewardsGiftingAndDiscountsRestoringTheGuard()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      giveSkill(room, enemy, "ziqiao__skill_wu032_1")
      room:setPlayerProperty(enemy, "hp", 1)
      give(room, enemy, "ziqiao__lure_tiger", 2, Card.Club)
      give(room, player, "ziqiao__slash", 9, Card.Heart)
      local gift = give(room, player, "ziqiao__lure_tiger", 3, Card.Heart)
      room:setCardMark(gift, "@@alliance", 1)
      local draw = Income.unknown(player.ai, enemy)
      lu.assertTrue(Income.drawValue(player.ai, enemy, 1) < draw)
      lu.assertTrue(Removal.handLoss(player.ai, enemy) > draw + 1.5)
      local reply = play(room, player)
      lu.assertEquals(reply.card.skill, "ziqiao__alliance")
      lu.assertEquals(reply.targets, { enemy.id })
      local owner = room:getCardOwner(gift.id)
      lu.assertEquals(owner and owner.id, enemy.id)
      lu.assertEquals(enemy:getHandcardNum(), 2)
      lu.assertTrue(Removal.handLoss(player.ai, enemy) < draw + 0.75)
    end)
  end

  function suite:testSpCountersExistingZhuanpengByRemovingItsLastPayment()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      giveSkill(room, enemy, "ziqiao__skill_em_han001_2")
      room:setPlayerProperty(enemy, "hp", 2)
      give(room, enemy, "ziqiao__jink", 2, Card.Club)
      local slash = give(room, player, "ziqiao__slash", 9, Card.Heart)
      local dismantle = give(room, player, "ziqiao__dismantlement", 6, Card.Spade)
      lu.assertEquals(play(room, player).card, dismantle.id)
      lu.assertTrue(enemy:isNude())
      lu.assertEquals(play(room, player).card, slash.id)
      lu.assertEquals(enemy.hp, 1)
    end)
  end

  function suite:testSpCountersExistingZhuanpengWithALegalSecondTarget()
    scenario(function(room, player, enemy, _, other)
      setup(room, player, enemy)
      room:setPlayerProperty(other, "kingdom", "qun")
      room:setPlayerProperty(enemy, "hp", 2)
      room:setPlayerProperty(other, "hp", 2)
      room:setPlayerProperty(other, "shield", 0)
      giveSkill(room, enemy, "ziqiao__skill_em_han001_2")
      give(room, enemy, "ziqiao__lure_tiger", 2, Card.Club)
      room:setPlayerMark(player, "ziqiao_wu012_tianyi_win-turn", 1)
      local slash = give(room, player, "ziqiao__slash", 8, Card.Heart)
      local reply = play(room, player)
      lu.assertEquals(reply.card, slash.id)
      lu.assertItemsEquals(reply.targets, { enemy.id, other.id })
      lu.assertEquals(enemy.hp, 1)
      lu.assertEquals(other.hp, 1)
      lu.assertEquals(enemy:getHandcardNum(), 1)
    end)
  end

  function suite:testSpYufuConsumesAnEnemyFieldCardAndActuallyHeals()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      giveSkill(room, player, "ziqiao__skill_han056_1")
      room:setPlayerProperty(player, "hp", player.maxHp - 1)
      local weapon = room:printCard("ziqiao__qinggang_sword", Card.Spade, 8)
      room:useCard { from = enemy, tos = { enemy }, card = weapon }
      local reply = play(room, player)
      lu.assertEquals(reply.card.skill, "ziqiao__skill_han056_1")
      lu.assertEquals(reply.card.subcards, { weapon.id })
      lu.assertEquals(player.hp, player.maxHp)
      lu.assertEquals(room:getCardArea(weapon.id), Card.DiscardPile)
    end)
  end

  function suite:testSpBaierbingReplaysTheConvertedTrickAfterSlashDamage()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      local name = "ziqiao__retinue_skill_baierbing"
      giveSkill(room, player, name)
      local trick = give(room, player, "ziqiao__dismantlement", 6, Card.Spade)
      give(room, enemy, "ziqiao__peach", 2, Card.Heart)
      -- Make the normal Trick give way to the same effect plus damage.
      local request = Request:new(player, "AskForUseCard")
      request:setData(player, { name, "slash", "", true, { bypass_times = true } })
      local reply = request:getResult(player)
      lu.assertEquals(reply.card.skill, name)
      lu.assertEquals(reply.card.subcards, { trick.id })
      local hp = enemy.hp
      local use = room:handleUseCardReply(player, reply)
      if use and use.card then room:useCard(use) end
      lu.assertEquals(enemy.hp, hp - 1)
      lu.assertEquals(enemy:getHandcardNum(), 0)
    end)
  end

  function suite:testSpXunrenPaysTwoCheapCardsToAnAllyToDodge()
    scenario(function(room, player, enemy, ally)
      setup(room, player, enemy)
      giveSkill(room, player, "ziqiao__skill_qun094_2")
      give(room, player, "ziqiao__lure_tiger", 3)
      give(room, player, "ziqiao__lure_tiger", 5)
      room.current = enemy
      room:setPlayerProperty(player, "phase", Player.NotActive)
      room:setPlayerProperty(enemy, "phase", Player.Play)
      local hp = player.hp
      room:useCard { from = enemy, tos = { player }, card = give(room, enemy, "ziqiao__slash", 9, Card.Spade) }
      lu.assertEquals(player.hp, hp)
      lu.assertEquals(player:getHandcardNum(), 0)
      lu.assertEquals(player:usedSkillTimes("ziqiao__skill_qun094_2", Player.HistoryTurn), 1)
      local recipients = table.filter(room:getPresentPlayers(), function(p)
        return p ~= player and p:getHandcardNum() == 2
      end)
      lu.assertEquals(#recipients, 1)
      lu.assertTrue(player.ai:isFriend(recipients[1]))
    end)
  end

  function suite:testSpXunrenPaysAnEnemyToAvoidLethalDamageWithoutAllies()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      local skill = "ziqiao__skill_qun094_2"
      giveSkill(room, player, skill)
      for _, other in ipairs(room:getOtherPlayers(player)) do
        room:setPlayerProperty(other, "kingdom", other == enemy and "shu" or "wu")
        lu.assertTrue(player.ai:isEnemy(other))
      end
      room:setPlayerProperty(player, "hp", 1)
      room:setPlayerProperty(player, "shield", 0)
      room:setPlayerProperty(player, "phase", Player.NotActive)
      room:setPlayerProperty(enemy, "phase", Player.Play)
      room.current = enemy
      local first = give(room, player, "ziqiao__lure_tiger", 3)
      local second = give(room, player, "ziqiao__lure_tiger", 5)
      room:useCard { from = enemy, tos = { player }, card = give(room, enemy, "ziqiao__slash", 9, Card.Spade) }
      lu.assertEquals(player.hp, 1)
      lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryTurn), 1)
      local receiver = room:getCardOwner(first.id)
      lu.assertNotNil(receiver)
      lu.assertTrue(player.ai:isEnemy(receiver))
      lu.assertIs(room:getCardOwner(second.id), receiver)
    end)
  end

  function suite:testSpShuoshanWinsToRefillAnAlly()
    scenario(function(room, player, enemy, ally)
      setup(room, player, enemy)
      local skill = "ziqiao__skill_wu015b_1"
      giveSkill(room, player, skill)
      room:setPlayerProperty(player, "hp", player.maxHp)
      local ace = give(room, player, "ziqiao__jink", 1)
      for _ = 1, 3 do give(room, player, "ziqiao__jink", 13) end
      give(room, ally, "ziqiao__jink", 7)
      local reply = play(room, player)
      lu.assertEquals(reply.card.skill, skill)
      lu.assertEquals(reply.targets, { ally.id })
      lu.assertIs(room:getCardOwner(ace.id), player)
      lu.assertEquals(ally:getHandcardNum(), 3)
    end)
  end

  function suite:testSpShuoshanLosesToRefillItself()
    scenario(function(room, player, enemy, ally)
      setup(room, player, enemy)
      local skill = "ziqiao__skill_wu015b_1"
      giveSkill(room, player, skill)
      room:setPlayerProperty(player, "hp", player.maxHp)
      local king = give(room, player, "ziqiao__jink", 13)
      give(room, player, "ziqiao__jink", 1)
      for _ = 1, 4 do give(room, ally, "ziqiao__jink", 7) end
      local reply = play(room, player)
      lu.assertEquals(reply.card.skill, skill)
      lu.assertEquals(reply.targets, { ally.id })
      lu.assertIs(room:getCardOwner(king.id), player)
      lu.assertEquals(player:getHandcardNum(), 3)
    end)
  end

  local function runweiSlash(mark)
    scenario(function(room, player, enemy, owner)
      setup(room, player, enemy)
      giveSkill(room, owner, "ziqiao__skill_wu078_1")
      local key = Common.hegMarkKey(mark)
      room:setPlayerMark(owner, key, 1)
      room:setPlayerMark(player, Common.RUNWEI_OWNERS, { owner.id })
      Common.syncRunwei(room)
      lu.assertEquals(Common.availableHegMarks(owner), { mark })
      local hp = enemy.hp
      -- The embedded test client shares the engine's response-pattern lookup.
      local previous = ClientInstance.current_request_handler
      ClientInstance.current_request_handler = room.request_handlers.AskForUseCard:new(player, {
        "test_sp", "slash", "", true, { bypass_times = true },
      })
      local ok, use = pcall(room.askToUseCard, room, player, { skill_name = "test_sp", pattern = "slash" })
      ClientInstance.current_request_handler = previous
      assert(ok, use)
      lu.assertNotNil(use)
      lu.assertEquals(use.card.skillName, Common.RUNWEI_SLASH_ATTACHED)
      room:useCard(use)
      lu.assertEquals(owner:getMark(key), 0)
      lu.assertEquals(enemy.hp, hp - 1)
    end)
  end

  function suite:testSpRunweiConsumesTheAuthorizingAllysMarkForSlash()
    runweiSlash("yinyangfish")
  end

  function suite:testSpRunweiConsumesDianhouWhenItIsTheOnlyMark()
    runweiSlash("dianhou")
  end

  function suite:testSpHeyiBorrowsAnUnusedActionForASecondAlliance()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      fixture.installDualGenerals(room, player, { main = "ziqiao_heg__wu054", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
      for _, p in ipairs(room:getOtherPlayers(enemy)) do room:setPlayerProperty(p, "kingdom", "wu") end
      giveSkill(room, player, "ziqiao__skill_shu050_1")
      local material = give(room, player, "ziqiao__lure_tiger", 3, Card.Heart)
      player:setSkillUseHistory("ziqiao__alliance", 1, Player.HistoryPhase)
      local reply = play(room, player)
      lu.assertEquals(reply.card.skill, "ziqiao__skill_wu054_1")
      local owner = room:getCardOwner(material.id)
      lu.assertEquals(owner and owner.id, enemy.id)
      lu.assertEquals(player:usedSkillTimes("ziqiao__skill_shu050_1", Player.HistoryPhase), 1)
      lu.assertEquals(player:getHandcardNum(), 2)
    end)
  end

  function suite:testSpLiuzhuDeclinesTakingAnUnhelpfulJudgmentCard()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      local name = "ziqiao__skill_shu018a_2"
      giveSkill(room, player, name)
      local lightning = give(room, enemy, "ziqiao__lightning", 3, Card.Spade)
      room:useCard { from = enemy, tos = { enemy }, card = lightning }
      room.current = enemy
      room:setPlayerProperty(enemy, "phase", Player.Finish)
      room:setPlayerMark(enemy, Common.TARGETED_IDS, { player.id })
      room.logic:trigger(fk.EventPhaseStart, enemy, { phase = Player.Finish })
      lu.assertEquals(player:usedSkillTimes(name, Player.HistoryTurn), 0)
      lu.assertEquals(room:getCardArea(lightning.id), Card.PlayerJudge)
      lu.assertEquals(room:getCardOwner(lightning.id).id, enemy.id)
    end)
  end

  function suite:testSpJinqiChoosesALegalFemalePartnerFromTheNativeSelection()
    scenario(function(room, player, enemy)
      setup(room, player, enemy)
      local selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
      local guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
      room:setBanner("all_kingdoms", { "shu", "wei" })
      room:setTag(guest.key, {})
      local lan, male, female = "ziqiao_heg__shuxxx", "ziqiao_test__shu_2", "ziqiao_heg__shu042"
      local pairs = selection.choose(room, { player }, { [player] = { lan, male, female } }, { [player] = "shu" })
      lu.assertItemsEquals(pairs[player], { lan, female })
    end)
  end
end
