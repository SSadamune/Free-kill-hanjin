local Salvation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.salvation"

return function(suite, scenario, give, skillTest, keepPublicOpponents)
  local function setup(room, player, enemy, ally, ...)
    keepPublicOpponents(room, player, enemy, ...)
    for _, p in ipairs(room.players) do
      p:throwAllCards("he")
      room:setPlayerProperty(p, "shield", 0)
      room:setPlayerProperty(p, "hp", p.maxHp)
    end
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(enemy, "hp", 1)
    room:setPlayerProperty(ally, "hp", 2)
    return give(room, player, "ziqiao__god_salvation", 1, Card.Heart)
  end

  local function play(room, player, card)
    local action = Request:new(player, "PlayCard"):getResult(player)
    local use = room:handleUseCardReply(player, action)
    lu.assertNotNil(use)
    lu.assertEquals(use.card.id, card.id)
    room:useCard(use)
  end

  function suite:testSalvationLijianThenRemoveSurvivingEnemy()
    scenario(function(room, player, enemy, ally, other)
      skillTest.installDualGenerals(room, player, {
        main = "ziqiao_heg__qun003", deputy = "ziqiao_heg__qun234", kingdom = "qun",
      })
      room:setPlayerProperty(ally, "kingdom", "qun")
      room:setPlayerProperty(other, "kingdom", "shu")
      local wu = room.players[5]
      local heal = setup(room, player, enemy, ally, other, wu)
      player.ai.personalityAxes = { tactics = -0.47, cooperation = -0.73, strategy = 0.33 }
      room:setPlayerProperty(wu, "hp", 1)
      local lure = give(room, player, "ziqiao__lure_tiger", 10, Card.Diamond)
      local material = give(room, player, "ziqiao__savage_assault", 7, Card.Club)
      give(room, player, "ziqiao__jink")
      give(room, player, "ziqiao__slash", 8, Card.Club)
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(action.card.skill, "ziqiao__skill_qun003_1")
      lu.assertEquals(action.card.subcards, { material.id })
      lu.assertEquals(action.targets[1], enemy.id)
      room:handleUseCardReply(player, action)
      lu.assertTrue(enemy.dead)
      play(room, player, lure)
      lu.assertTrue(wu:isRemoved())
      play(room, player, heal)
      lu.assertEquals(wu.hp, 1)
      lu.assertEquals(player.hp, 2)
      lu.assertEquals(ally.hp, 3)
    end)
  end

  function suite:testSalvationRemovesTwoEnemiesEvenWhenDirectHealLoses()
    scenario(function(room, player, enemy, ally, other)
      room:setPlayerProperty(other, "kingdom", "shu")
      local heal = setup(room, player, enemy, ally, other)
      room:setPlayerProperty(other, "hp", 1)
      room:setPlayerProperty(ally, "hp", ally.maxHp)
      local lure = give(room, player, "ziqiao__lure_tiger", 2, Card.Heart)
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, lure.id)
      -- If the card went away but the removal did not take effect, re-evaluate.
      room:throwCard(lure, "test", player, player)
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
      room:obtainCard(player, lure, true)
      play(room, player, lure)
      lu.assertTrue(enemy:isRemoved() and other:isRemoved())
      play(room, player, heal)
      lu.assertEquals(player.hp, 2)
      lu.assertEquals(enemy.hp, 1)
      lu.assertEquals(other.hp, 1)
    end)
  end

  function suite:testSalvationAttacksBeforeRestoringSecondHP()
    scenario(function(room, player, enemy, ally)
      local heal = setup(room, player, enemy, ally)
      local slash = give(room, player, "ziqiao__slash")
      play(room, player, slash)
      lu.assertTrue(enemy.dead)
      lu.assertEquals(room:getCardArea(heal.id), Card.PlayerHand)
    end)
  end

  function suite:testSalvationCountsGroupAttackWithSafeFriendlyDamage()
    scenario(function(room, player, enemy, ally)
      local heal = setup(room, player, enemy, ally)
      for i = 4, #room.players do room:setPlayerProperty(room.players[i], "kingdom", "shu") end
      -- Put the lethal target last so kill rewards cannot affect later responses.
      room:setPlayerProperty(enemy, "hp", enemy.maxHp)
      local last = room.players[#room.players]
      room:setPlayerProperty(last, "hp", 1)
      local attack = give(room, player, "ziqiao__archery_attack")
      room:setPlayerProperty(ally, "hp", 1)
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, heal.id)
      room:setPlayerProperty(ally, "hp", 2)
      play(room, player, attack)
      lu.assertTrue(last.dead)
      lu.assertEquals(ally.hp, 1)
    end)
  end

  function suite:testSalvationWushengKeepsHealAndUsesOtherRedCard()
    scenario(function(room, player, enemy, ally)
      local heal = setup(room, player, enemy, ally)
      room:handleAddLoseSkills(player, "ziqiao__skill_shu002_1", nil, false, true)
      local material = give(room, player, "ziqiao__lightning", 4, Card.Diamond)
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(action.card.skill, "ziqiao__skill_shu002_1")
      lu.assertEquals(action.card.subcards, { material.id })
      room:handleUseCardReply(player, action)
      lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
      lu.assertTrue(enemy.dead)
      lu.assertEquals(room:getCardArea(heal.id), Card.PlayerHand)
    end)
  end

  function suite:testSalvationQiangxiWithSpareWeapon()
    scenario(function(room, player, enemy, ally)
      local heal = setup(room, player, enemy, ally)
      local name = "ziqiao__skill_wei012_1"
      room:handleAddLoseSkills(player, name, nil, false, true)
      local weapon = give(room, player, "ziqiao__axe")
      room:moveCardTo(weapon, Card.PlayerEquip, player, fk.ReasonPut)
      give(room, player, "ziqiao__crossbow")
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(action.card.skill, name)
      room:handleUseCardReply(player, action)
      lu.assertTrue(enemy.dead)
      lu.assertEquals(player.hp, 1)
      lu.assertEquals(room:getCardArea(heal.id), Card.PlayerHand)
    end)
  end

  function suite:testSalvationChecksChainCounterFromOtherVictim()
    scenario(function(room, player, enemy, ally, other)
      skillTest.installDualGenerals(room, other, {
        main = "ziqiao_heg__shu024", deputy = "ziqiao_test__shu_2", kingdom = "shu",
      })
      local heal = setup(room, player, enemy, ally, other)
      enemy:setChainState(true)
      other:setChainState(true)
      local fire = give(room, player, "ziqiao__fire__slash", 4, Card.Diamond)
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, heal.id)
      give(room, player, "ziqiao__lightning", 6, Card.Heart)
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, fire.id)
    end)
  end

  function suite:testSalvationFudiRequiresHandAndHighestHP()
    scenario(function(room, player, enemy, ally)
      skillTest.installDualGenerals(room, enemy, {
        main = "ziqiao_heg__qun023", deputy = "ziqiao_test__qun_2", kingdom = "qun",
      })
      local heal = setup(room, player, enemy, ally)
      room:setPlayerProperty(player, "hp", 2)
      local slash = give(room, player, "ziqiao__slash")
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, slash.id)
      give(room, enemy, "ziqiao__lightning")
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, heal.id)
      room:setPlayerProperty(room.players[5], "kingdom", "wei")
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, slash.id)
    end)
  end

  function suite:testSalvationSeatAdvantageChangesActualDecision()
    scenario(function(room, player, near, ally, later)
      room:setPlayerProperty(later, "kingdom", "shu")
      local heal = setup(room, player, later, ally)
      player.ai.personalityAxes = { tactics = -1, cooperation = 0, strategy = 0 }
      room:setPlayerProperty(ally, "hp", ally.maxHp)
      give(room, player, "ziqiao__jink")
      -- With overflow the heal costs no future discard. The only difference
      -- between the two requests is whether our ally acts before the enemy.
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player), "")
      room:setPlayerProperty(later, "kingdom", "unknown")
      room:setPlayerProperty(near, "kingdom", "shu")
      room:setPlayerProperty(near, "hp", 1)
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, heal.id)
    end)
  end

  for _, code in ipairs({ "wei003", "shu024", "qun023" }) do
    suite["testSalvationAvoidsCounter_" .. code] = function()
      scenario(function(room, player, enemy, ally)
        local kingdom = code:sub(1, 3)
        skillTest.installDualGenerals(room, enemy, {
          main = "ziqiao_heg__" .. code, deputy = "ziqiao_test__" .. kingdom .. "_2", kingdom = kingdom,
        })
        if kingdom == "wei" then
          room:setPlayerProperty(player, "kingdom", "wu")
          room:setPlayerProperty(ally, "kingdom", "wu")
        end
        local heal = setup(room, player, enemy, ally)
        if code == "qun023" then
          room:setPlayerProperty(ally, "hp", 1)
          give(room, enemy, "ziqiao__lightning")
        end
        local slash = give(room, player, "ziqiao__slash", 7, Card.Spade)
        play(room, player, heal)
        lu.assertEquals(player.hp, 2)
        lu.assertEquals(room:getCardArea(slash.id), Card.PlayerHand)
      end)
    end
  end

  function suite:testSalvationPressureDependsOnNumbersOrderAndLethalWindow()
    scenario(function(room, player, enemy, ally, later)
      room:setPlayerProperty(later, "kingdom", "shu")
      setup(room, player, enemy, ally, later)
      room:setPlayerProperty(later, "hp", 1)
      local ai = player.ai
      local base = Salvation.pressure(ai, enemy, false)
      room:setPlayerProperty(room.players[5], "kingdom", "wei")
      local majority = Salvation.pressure(ai, enemy, false)
      lu.assertTrue(majority > base)
      room:setPlayerProperty(enemy, "kingdom", "unknown")
      local ahead = Salvation.pressure(ai, later, false)
      lu.assertTrue(ahead > majority)
      lu.assertTrue(Salvation.pressure(ai, later, true) > ahead)
      room:setPlayerProperty(later, "hp", 2)
      lu.assertEquals(Salvation.pressure(ai, later, true), 0)
    end)
  end
end
