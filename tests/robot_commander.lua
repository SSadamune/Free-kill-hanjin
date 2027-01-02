local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Retinue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.retinue_value"
local Instances = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local Sources = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.commander"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Duanchang = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.qun_duanchang"

return function(suite, scenario, give, fixture)
  local function offer(room, holder, main, deputy)
    fixture.installDualGenerals(room, holder, { main = main, deputy = deputy or "ziqiao_test__wei_2", kingdom = "wei" })
    C.reset(room)
    C.onPublicGeneralsChanged(room, holder)
  end

  function suite:testCommanderKeepsPairWithOrdinarySlashThenPaysForLethalSlash()
    scenario(function(room, player, enemy)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, player, "ziqiao_heg__wei004", "ziqiao_heg__wei009")
      for _, other in ipairs(room.players) do
        if other ~= enemy then room:setPlayerProperty(other, "kingdom", "wei") end
      end
      room:setPlayerProperty(room.players[5], "kingdom", "shu")
      enemy:throwAllCards("h")
      room:setPlayerProperty(enemy, "hp", 1)
      room:setPlayerProperty(enemy, "shield", 0)
      local card = give(room, player, "ziqiao__slash")
      local first = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(first.card, card.id)
      room:throwCard(card, "test", player, player)
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(action.interaction_data, "ziqiao_heg__wei004")
      lu.assertEquals(action.targets, { enemy.id })
      room:handleUseCardReply(player, action)
      lu.assertTrue(enemy.dead or enemy.hp <= 0)
      lu.assertTrue(C.hasSoldier(player))
    end)
  end

  function suite:testCommanderCannotPayWithJiananDeputy()
    scenario(function(room, player, enemy)
      local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, player, "ziqiao_heg__wei004", "ziqiao_heg__wei009")
      player:hideGeneral(true)
      Wei.bind(room, player, true, "ziqiao_heg__wei009")
      room:setPlayerProperty(enemy, "hp", 1)
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertTrue(action == "" or type(action.card) ~= "table" or action.card.skill ~= C.ABILITY_SKILL)
      lu.assertFalse(C.hasAvailableMark(player))
      Wei.expire(room, player)
      lu.assertTrue(C.hasAvailableMark(player))
    end)
  end

  function suite:testCommanderNullificationSavesDyingAllyAndKeepsItsOwnSource()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, player, "ziqiao_heg__wei011")
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      room:setPlayerProperty(ally, "hp", 1)
      room:setPlayerProperty(ally, "shield", 0)
      room:useCard { from = enemy, tos = { ally }, card = give(room, enemy, "ziqiao__duel") }
      lu.assertEquals(ally.hp, 1)
      lu.assertEquals(player.general, "ziqiao_heg__wei011")
      lu.assertEquals(player.deputyGeneral, "ziqiao_heg__retinue_niujin")
      lu.assertTrue(C.limitedAbilityUsed(room, "ziqiao_heg__wei011"))
    end)
  end

  function suite:testCommanderRanksEveryRegisteredRetinueAndCountsTeamCopies()
    scenario(function(room, player, enemy, ally)
      local approved = {}
      for name in pairs(C.retinues) do
        if name:startsWith("ziqiao_heg__") then table.insert(approved, name) end
      end
      lu.assertEquals(#approved, 27)
      for _, general in ipairs(approved) do
        local pick, value = Retinue.best(player.ai, { general })
        lu.assertEquals(pick, general, general)
        lu.assertEquals(type(value), "number", general)
      end
      local general = "ziqiao_heg__retinue_danyang_qingjin"
      local spec = { general = general, skill = Sources.skillFor(general), origin = "granted" }
      local function score()
        local _, value = Retinue.best(player.ai, { general })
        return value
      end
      local alone = score()
      Instances.grant(ally, spec)
      local partner = score()
      Instances.grant(ally, spec)
      local twoCopies = score()
      lu.assertTrue(partner > alone)
      lu.assertTrue(twoCopies > partner)
      room:setPlayerProperty(ally, "kingdom", enemy.kingdom)
      lu.assertTrue(score() < partner)
    end)
  end

  function suite:testCommanderChoosesRetinueAcrossTwoSourcesThroughGeneralRequest()
    scenario(function(room, player, _, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, ally, "ziqiao_heg__wei004", "ziqiao_heg__wei011")
      room:setPlayerProperty(room.players[5], "kingdom", "wei")
      give(room, player, "ziqiao__jink")
      local available = C.availableRetinues(room, C.factionOf(player))
      lu.assertEquals(available, { "ziqiao_heg__retinue_bingzhou_langqi", "ziqiao_heg__retinue_niujin" })
      room:setDeputyGeneral(player, "blank_shibing")
      room:setPlayerMark(player, "__heg_deputy", "blank_shibing")
      lu.assertTrue(C.convertPosition(player, true))
      lu.assertEquals(player.deputyGeneral, available[2])
    end)
  end

  function suite:testCommanderKeepsPairWhenNationalNullificationInHandProtectsBothAllies()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, player, "ziqiao_heg__wei011")
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      local partner = room.players[4]
      room:setPlayerProperty(partner, "kingdom", "wei")
      for _, target in ipairs({ ally, partner }) do
        room:setPlayerProperty(target, "hp", 1)
        room:setPlayerProperty(target, "shield", 0)
      end
      local counter = give(room, player, "ziqiao__guozhan__nullification")
      room:useCard { from = enemy, tos = { ally, partner }, card = give(room, enemy, "ziqiao__duel") }
      lu.assertEquals(room:getCardArea(counter.id), Card.DiscardPile)
      lu.assertEquals(ally.hp, 1)
      lu.assertEquals(partner.hp, 1)
      lu.assertFalse(C.hasSoldier(player))
      lu.assertFalse(C.limitedAbilityUsed(room, "ziqiao_heg__wei011"))
    end)
  end

  function suite:testCommanderInvestsInDanyangWhenAlliesCanDrawFromTheNewHolder()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      fixture.installDualGenerals(room, player, { main = "ziqiao_heg__han055", deputy = "ziqiao_heg__han010" })
      room:setPlayerProperty(ally, "kingdom", "han")
      C.reset(room)
      C.onPublicGeneralsChanged(room, player)
      enemy:throwAllCards("h")
      room:setPlayerProperty(enemy, "hp", 4)
      for _ = 1, 4 do give(room, enemy, "ziqiao__jink") end
      local function requestSlash()
        return room:askToUseCard(player, { skill_name = "game_rule", pattern = "slash",
          cancelable = true, extra_data = { exclusive_targets = { enemy.id } } })
      end
      lu.assertNil(requestSlash())
      local general = "ziqiao_heg__retinue_danyang_qingjin"
      for _ = 1, 6 do
        Instances.grant(ally, { general = general, skill = Sources.skillFor(general), origin = "granted" })
      end
      local use = requestSlash()
      lu.assertNotNil(use)
      lu.assertEquals(use.card:getMark(C.CARD_SOURCE_MARK), "ziqiao_heg__han055")
      room:useCard(use)
      lu.assertTrue(player.deputyGeneral == general or player.general == general)
    end)
  end

  function suite:testCommanderSpendsZhangHeOnlyAfterDuanchangTakesQiaobian()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, player, "ziqiao_heg__wei004", "ziqiao_heg__wei009")
      enemy:throwAllCards("h")
      room:setPlayerProperty(enemy, "hp", 4)
      room:setPlayerProperty(enemy, "shield", 0)
      local function requestSlash()
        return room:askToUseCard(player, { skill_name = "game_rule", pattern = "slash", cancelable = true,
          extra_data = { exclusive_targets = { enemy.id } } })
      end
      local healthyPrice = Commander.positionPrice(player.ai, true)
      lu.assertNil(requestSlash())
      fixture.withSkillRequests(room, Duanchang.SKILL, {
        askToChoice = function() return "ziqiao_heg__wei009" end,
      }, function() lu.assertTrue(Duanchang.resolve(room, ally, player)) end)
      lu.assertFalse(player:hasSkill("ziqiao__skill_wei009_1", true, true))
      local strippedPrice = Commander.positionPrice(player.ai, true)
      lu.assertTrue(strippedPrice < 1)
      lu.assertTrue(healthyPrice - strippedPrice > 2 * Income.unknown(player.ai, player))
      -- A skill granted to the character survives replacing the deputy.
      local grant = "ziqiao__skill_wu001_1"
      room:handleAddLoseSkills(player, grant, nil, false, true)
      lu.assertEquals(Commander.positionPrice(player.ai, true), strippedPrice)
      local use = requestSlash()
      lu.assertNotNil(use)
      room:useCard(use)
      lu.assertEquals(player.deputyGeneral, "ziqiao_heg__retinue_bingzhou_langqi")
      lu.assertTrue(player:hasSkill(grant))
      lu.assertEquals(enemy.hp, 3)
    end)
  end

  function suite:testCommanderCountsLimitedSkillUntilItsUseIsSpent()
    scenario(function(room, player)
      fixture.installDualGenerals(room, player, { main = "ziqiao_test__shu_1", deputy = "ziqiao_heg__shu010" })
      local skill = "ziqiao__skill_shu010_2" -- 涅槃
      local both = Commander.positionPrice(player.ai, true)
      player:setSkillUseHistory(skill, 1, Player.HistoryGame)
      local lianhuan = Commander.positionPrice(player.ai, true)
      player:clearSkillHistory(skill, Player.HistoryGame)
      lu.assertTrue(Duanchang.loseCardSkill(room, player, true, "ziqiao__skill_shu010_1"))
      local niepan = Commander.positionPrice(player.ai, true)
      player:setSkillUseHistory(skill, 1, Player.HistoryGame)
      local bare = Commander.positionPrice(player.ai, true)
      local twoCards = 2 * Income.unknown(player.ai, player)
      lu.assertTrue(lianhuan - bare >= twoCards)
      lu.assertTrue(niepan > bare)
      lu.assertTrue(both > math.max(lianhuan, niepan))
      lu.assertTrue(both < lianhuan + niepan - bare)
    end)
  end

  function suite:testCommanderPricesIndependentLimitedUsesOnTheTwoCards()
    scenario(function(room, player)
      local grants = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
      local same = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
      local skill = "ziqiao__skill_shu010_2" -- 涅槃
      grants.grant(room, player.general, skill)
      grants.grant(room, player.deputyGeneral, skill)
      local mainHistory = same.historyKey(player, player.general, skill)
      local deputyHistory = same.historyKey(player, player.deputyGeneral, skill)
      lu.assertNotEquals(mainHistory, deputyHistory)
      local twoCards = 2 * Income.unknown(player.ai, player)
      lu.assertTrue(Commander.positionPrice(player.ai, false) > twoCards)
      lu.assertTrue(Commander.positionPrice(player.ai, true) > twoCards)
      player:setSkillUseHistory(mainHistory, 1, Player.HistoryGame)
      lu.assertTrue(Commander.positionPrice(player.ai, false) < 1)
      lu.assertTrue(Commander.positionPrice(player.ai, true) > twoCards)
      player:setSkillUseHistory(deputyHistory, 1, Player.HistoryGame)
      lu.assertTrue(Commander.positionPrice(player.ai, true) < 1)
    end)
  end

  function suite:testCommanderValuesLastingCardGrantsAndDoesNotPayToKeepBenghuai()
    scenario(function(room, player)
      local grants = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
      local function price() return Commander.positionPrice(player.ai, true) end
      local blank = price()
      grants.grant(room, player.deputyGeneral, "ziqiao__skill_qun006_3") -- 崩坏
      local drawback = price()
      lu.assertTrue(drawback <= blank)
      grants.grant(room, player.deputyGeneral, "ziqiao__skill_shu001_1") -- 仁德
      lu.assertTrue(price() - drawback >= 2 * Income.unknown(player.ai, player))
    end)
  end

  function suite:testCommanderKeepsIndependentCharacterSourceOfTheSameSkill()
    scenario(function(room, player)
      local name = "ziqiao__skill_wei009_1"
      offer(room, player, "ziqiao_heg__wei004", "ziqiao_heg__wei009")
      local original = Commander.positionPrice(player.ai, true)
      room:handleAddLoseSkills(player, name, nil, false, true)
      lu.assertTrue(original - Commander.positionPrice(player.ai, true) > 2 * Income.unknown(player.ai, player))
    end)
  end

  function suite:testCommanderChuanxinTargetAcceptsRetinueToAvoidLethalDamage()
    scenario(function(room, player, enemy)
      fixture.installDualGenerals(room, player, { main = "ziqiao_heg__qun024", deputy = "ziqiao_test__qun_2" })
      player.serverplayer:setState(fk.Player_Robot)
      enemy.serverplayer:setState(fk.Player_Robot)
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      room:setPlayerProperty(enemy, "hp", 2)
      room:setPlayerProperty(enemy, "shield", 0)
      room:useCard { from = player, tos = { enemy }, card = give(room, player, "ziqiao__duel") }
      lu.assertTrue(C.isRetinue(enemy.deputyGeneral))
      lu.assertEquals(enemy.hp, 1)
    end)
  end

  function suite:testCommanderPaysForAJinkAgainstLethalSlash()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, ally, "ziqiao_heg__shu012")
      fixture.installDualGenerals(room, player, { main = "ziqiao_heg__wei001", deputy = "ziqiao_heg__wei002", hp = 1 })
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      room:setPlayerProperty(player, "shield", 0)
      room:useCard { from = enemy, tos = { player }, card = give(room, enemy, "ziqiao__slash") }
      lu.assertEquals(player.hp, 1)
      lu.assertTrue(C.hasSoldier(player))
    end)
  end
end
