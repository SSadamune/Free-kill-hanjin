local C = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
local Retinue = require "packages.qiao.pkg.qiao_mode.ai.retinue_value"
local Instances = require "packages.qiao.pkg.qiao_generals.util.retinue_instances"
local Sources = require "packages.qiao.pkg.qiao_generals.util.retinue_instance_sources"

return function(suite, scenario, give, fixture)
  local function offer(room, holder, main, deputy)
    fixture.installDualGenerals(room, holder, { main = main, deputy = deputy or "qiao_test__wei_2", kingdom = "wei" })
    C.reset(room)
    C.onPublicGeneralsChanged(room, holder)
  end

  function suite:testCommanderKeepsPairWithOrdinarySlashThenPaysForLethalSlash()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, ally, "qiao_heg__wei004")
      for _, other in ipairs(room.players) do
        if other ~= enemy then room:setPlayerProperty(other, "kingdom", "wei") end
      end
      room:setPlayerProperty(room.players[5], "kingdom", "qun")
      enemy:throwAllCards("h")
      room:setPlayerProperty(enemy, "hp", 1)
      room:setPlayerProperty(enemy, "shield", 0)
      local card = give(room, player, "qiao__slash")
      local first = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(first.card, card.id)
      room:throwCard(card, "test", player, player)
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(action.interaction_data, "qiao_heg__wei004")
      lu.assertEquals(action.targets, { enemy.id })
      room:handleUseCardReply(player, action)
      lu.assertTrue(enemy.dead or enemy.hp <= 0)
      lu.assertTrue(C.hasSoldier(player))
    end)
  end

  function suite:testCommanderNullificationSavesDyingAllyAndKeepsItsOwnSource()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, player, "qiao_heg__wei011")
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      room:setPlayerProperty(ally, "hp", 1)
      room:setPlayerProperty(ally, "shield", 0)
      room:useCard { from = enemy, tos = { ally }, card = give(room, enemy, "qiao__duel") }
      lu.assertEquals(ally.hp, 1)
      lu.assertEquals(player.general, "qiao_heg__wei011")
      lu.assertEquals(player.deputyGeneral, "qiao_heg__retinue_niujin")
      lu.assertTrue(C.limitedAbilityUsed(room, "qiao_heg__wei011"))
    end)
  end

  function suite:testCommanderRanksEveryRegisteredRetinueAndCountsTeamCopies()
    scenario(function(room, player, enemy, ally)
      local approved = {}
      for name in pairs(C.retinues) do
        if name:startsWith("qiao_heg__") then table.insert(approved, name) end
      end
      lu.assertEquals(#approved, 26)
      for _, general in ipairs(approved) do
        local pick, value = Retinue.best(player.ai, { general })
        lu.assertEquals(pick, general, general)
        lu.assertEquals(type(value), "number", general)
      end
      local general = "qiao_heg__retinue_danyang_qingjin"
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
      offer(room, ally, "qiao_heg__wei004", "qiao_heg__wei011")
      room:setPlayerProperty(room.players[5], "kingdom", "wei")
      give(room, player, "qiao__jink")
      local available = C.availableRetinues(room, C.factionOf(player))
      lu.assertEquals(available, { "qiao_heg__retinue_bingzhou_langqi", "qiao_heg__retinue_niujin" })
      room:setDeputyGeneral(player, "blank_shibing")
      room:setPlayerMark(player, "__heg_deputy", "blank_shibing")
      lu.assertTrue(C.convertPosition(player, true))
      lu.assertEquals(player.deputyGeneral, available[2])
    end)
  end

  function suite:testCommanderKeepsPairWhenNationalNullificationInHandProtectsBothAllies()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, player, "qiao_heg__wei011")
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      local partner = room.players[4]
      room:setPlayerProperty(partner, "kingdom", "wei")
      for _, target in ipairs({ ally, partner }) do
        room:setPlayerProperty(target, "hp", 1)
        room:setPlayerProperty(target, "shield", 0)
      end
      local counter = give(room, player, "qiao__guozhan__nullification")
      room:useCard { from = enemy, tos = { ally, partner }, card = give(room, enemy, "qiao__duel") }
      lu.assertEquals(room:getCardArea(counter.id), Card.DiscardPile)
      lu.assertEquals(ally.hp, 1)
      lu.assertEquals(partner.hp, 1)
      lu.assertFalse(C.hasSoldier(player))
      lu.assertFalse(C.limitedAbilityUsed(room, "qiao_heg__wei011"))
    end)
  end

  function suite:testCommanderInvestsInDanyangWhenAlliesCanDrawFromTheNewHolder()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, ally, "qiao_heg__han055")
      enemy:throwAllCards("h")
      room:setPlayerProperty(enemy, "hp", 4)
      for _ = 1, 4 do give(room, enemy, "qiao__jink") end
      local function requestSlash()
        return room:askToUseCard(player, { skill_name = "game_rule", pattern = "slash",
          cancelable = true, extra_data = { exclusive_targets = { enemy.id } } })
      end
      lu.assertNil(requestSlash())
      local general = "qiao_heg__retinue_danyang_qingjin"
      for _ = 1, 6 do
        Instances.grant(ally, { general = general, skill = Sources.skillFor(general), origin = "granted" })
      end
      local use = requestSlash()
      lu.assertNotNil(use)
      lu.assertEquals(use.card:getMark(C.CARD_SOURCE_MARK), "qiao_heg__han055")
      room:useCard(use)
      lu.assertTrue(player.deputyGeneral == general or player.general == general)
    end)
  end

  function suite:testCommanderChuanxinTargetAcceptsRetinueToAvoidLethalDamage()
    scenario(function(room, player, enemy)
      fixture.installDualGenerals(room, player, { main = "qiao_heg__qun024", deputy = "qiao_test__qun_2" })
      player.serverplayer:setState(fk.Player_Robot)
      enemy.serverplayer:setState(fk.Player_Robot)
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      room:setPlayerProperty(enemy, "hp", 2)
      room:setPlayerProperty(enemy, "shield", 0)
      room:useCard { from = player, tos = { enemy }, card = give(room, player, "qiao__duel") }
      lu.assertTrue(C.isRetinue(enemy.deputyGeneral))
      lu.assertEquals(enemy.hp, 1)
    end)
  end

  function suite:testCommanderPaysForAJinkAgainstLethalSlash()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      offer(room, ally, "qiao_heg__shu012")
      fixture.installDualGenerals(room, player, { main = "qiao_heg__wei001", deputy = "qiao_heg__wei002", hp = 1 })
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      room:setPlayerProperty(player, "shield", 0)
      room:useCard { from = enemy, tos = { player }, card = give(room, enemy, "qiao__slash") }
      lu.assertEquals(player.hp, 1)
      lu.assertTrue(C.hasSoldier(player))
    end)
  end
end
