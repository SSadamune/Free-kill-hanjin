return function(suite, scenario, give, fixture)
  function suite:testHumanSupportAcrossCooperationAxes()
    scenario(function(room, bot, enemy, ally)
      local D = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
      for _, axis in ipairs({-1, -0.35, 0, 0.5, 1}) do
        bot.ai.personalityAxes = { cooperation = axis, humanAttitude = -1 }
        ally.serverplayer:setState(fk.Player_Robot)
        local base = D.supportWeight(bot.ai, ally)
        ally.serverplayer:setState(fk.Player_Online)
        lu.assertTrue(D.supportWeight(bot.ai, ally) > math.max(1, base))
        lu.assertEquals(D.supportWeight(bot.ai, enemy), 1)
      end
    end)
  end

  function suite:testAiwuCompletesHumanAllyPaymentAfterDamage()
    scenario(function(room, bot, enemy, ally)
      bot.serverplayer:setState(fk.Player_Robot)
      bot.ai.personalityAxes = { cooperation = -0.75 }
      local name = "ziqiao__skill_han011_1"
      room:handleAddLoseSkills(ally, name, nil, false, true)
      ally:throwAllCards("he")
      local paid = give(room, ally, "ziqiao__slash")
      for _ = 1, 2 do give(room, bot, "ziqiao__jink") end
      room:setPlayerProperty(bot, "hp", bot.maxHp)
      room:setPlayerProperty(ally, "hp", ally.maxHp)
      fixture.withSkillRequests(room, name, {
        askToDiscard = function(r, who, params, original)
          if who == ally then return {paid.id} end
          return original(r, who, params)
        end,
      }, function() room:damage { from = enemy, to = bot, damage = 1 } end)
      lu.assertEquals(bot.hp, bot.maxHp)
      lu.assertEquals(bot:getHandcardNum(), 0)
      lu.assertEquals(room:getCardArea(paid.id), Card.DiscardPile)
    end)
  end

  function suite:testCooperationJianglueRevealsAndDistributes()
    scenario(function(room, wp, hidden)
      -- The fixed Shu pair must be eligible to reveal even if the random
      -- opening excluded Shu before the test installed its own generals.
      room:setBanner("all_kingdoms", table.connectIfNeed(room:getBanner("all_kingdoms") or {}, { "shu" }))
      fixture.installBlankGenerals(room, {"wei", "wu", "jin", "jin", "han", "qun", "wu", "wei"})
      fixture.installDualGenerals(room, wp, {main = "ziqiao_heg__shu023", deputy = "ziqiao_test__shu_2", kingdom = "shu"})
      fixture.installDualGenerals(room, hidden, {main = "ziqiao_heg__shu002", deputy = "ziqiao_test__shu_2", kingdom = "shu"})
      hidden:hideGeneral(true)
      hidden:hideGeneral(false)
      room:setPlayerProperty(hidden, "kingdom", "unknown")
      room:setPlayerMark(hidden, "__heg_kingdom", "shu")
      for _, bot in ipairs({wp, hidden}) do bot.serverplayer:setState(fk.Player_Robot) end
      give(room, wp, "ziqiao__slash")
      give(room, wp, "ziqiao__slash")
      local old = hidden.maxHp
      local name, gave = "ziqiao__skill_shu023_1", false
      fixture.withSkillRequests(room, "#ziqiao__skill_shu023_1_give", {
        askToUseActiveSkill = function(r, who, params, original)
          local ok, effect = original(r, who, params)
          if ok and effect.targets[1] == hidden then gave = true end
          return ok, effect
        end,
      }, function()
        local skill = Fk.skills[name]
        local use = {from = wp, cards = {}, tos = {}}
        room:useSkill(wp, skill, function() skill:onUse(room, use) end, use)
      end)
      lu.assertEquals(hidden.kingdom, "shu")
      lu.assertEquals(hidden.maxHp, old + 1)
      lu.assertTrue(gave)
    end)
  end

  function suite:testCooperationSupportPaysWithFourSuitsAndAcceptsChain()
    scenario(function(room, bot, enemy, ally)
      bot.serverplayer:setState(fk.Player_Robot)
      room:setPlayerProperty(ally, "hp", 0)
      local name = "ziqiao__skill_jinhan092_2"
      lu.assertTrue(room:askToSkillInvoke(bot, {skill_name = name, prompt = "#ziqiao_jiecao-aid:" .. ally.id}))
      lu.assertFalse(room:askToSkillInvoke(bot, {skill_name = name, prompt = "#ziqiao_jiecao-aid:" .. enemy.id}))
      for _, suit in ipairs({Card.Heart, Card.Heart, Card.Club, Card.Diamond, Card.Spade}) do
        give(room, bot, "ziqiao__slash", 5, suit)
      end
      local cards = room:askToDiscard(bot, {skill_name = name, min_num = 4, max_num = 4, skip = true,
        prompt = "#ziqiao_gongqin-discard::" .. ally.id, cancelable = false})
      local suits = {}
      for _, id in ipairs(cards) do table.insertIfNeed(suits, Fk:getCardById(id).suit) end
      lu.assertEquals(#suits, 4)
      lu.assertTrue(room:askToSkillInvoke(bot, {skill_name = "ziqiao__skill_wei037_1",
        prompt = "#ziqiao-xinggong-chain::" .. ally.id}))
    end)
  end
  function suite:testCooperationReplacementAndRevealedDamageAreOptional()
    scenario(function(room, bot, enemy, ally)
      bot.serverplayer:setState(fk.Player_Robot)
      enemy:throwAllCards("he")
      for _ = 1, 3 do give(room, enemy, "ziqiao__slash") end
      local skill = "ziqiao__skill_wu045_1"
      local function replace(count)
        return room:askToSkillInvoke(bot, {skill_name = skill, prompt = "#ziqiao-canshi-other::" .. enemy.id .. ":" .. count})
      end
      lu.assertTrue(replace(1))
      lu.assertFalse(replace(20))
      local picked = room:askToChooseCards(bot, {skill_name = skill, flag = "hej", target = enemy, min = 2, max = 2,
        prompt = "#ziqiao-canshi-cards::" .. enemy.id})
      lu.assertEquals(#picked, 2)
      lu.assertNotEquals(picked[1], picked[2])
      local ids = {}
      for i = 1, 4 do ids[i] = give(room, ally, "ziqiao__duel").id end
      local function takeDamage()
        return room:askToSkillInvoke(bot, {skill_name = "ziqiao__skill_shujin083_1",
          prompt = "#ziqiao_huiming-damage:::" .. table.concat(ids, "+")})
      end
      lu.assertTrue(takeDamage())
      room:setPlayerProperty(bot, "hp", 1)
      lu.assertFalse(takeDamage())
      lu.assertTrue(room:askToSkillInvoke(bot, {skill_name = "ziqiao__skill_wei041_2",
        prompt = "#ziqiao_shezhao-change:::ziqiao_heg__wei001"}))
    end)
  end

  function suite:testCooperationPingyuUsesARealJinkForAnAlly()
    scenario(function(room, bot, enemy, ally)
      for _, p in ipairs({bot, ally}) do
        p:throwAllCards("he")
        p.serverplayer:setState(fk.Player_Robot)
      end
      fixture.installDualGenerals(room, bot, {main = "ziqiao_test__wei_2", deputy = "ziqiao_heg__wei032", kingdom = "wei"})
      room:setPlayerProperty(ally, "hp", 1)
      local jink = give(room, bot, "ziqiao__jink")
      room:useCard {from = enemy, tos = {ally}, card = give(room, enemy, "ziqiao__slash")}
      lu.assertEquals(ally.hp, 1)
      lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
    end)
  end
  for _, armour in ipairs({ "ziqiao__eight_diagram", "ziqiao__zouyu_fan" }) do
    suite["testCooperationPingyuWithoutHand_" .. armour] = function()
      scenario(function(room, bot, enemy, ally)
        fixture.installDualGenerals(room, bot, {main = "ziqiao_test__wei_2", deputy = "ziqiao_heg__wei032", kingdom = "wei"})
        for _, p in ipairs({bot, ally}) do
          p:throwAllCards("he")
          p.serverplayer:setState(fk.Player_Robot)
        end
        room.current = enemy
        room:setPlayerProperty(ally, "hp", 1)
        room:moveCardIntoEquip(bot, give(room, bot, armour).id, "test", true, bot)
        room:moveCardTo(room:printCard("ziqiao__slash", Card.Heart, 3), Card.DrawPile)
        room:useCard {from = enemy, tos = {ally}, card = give(room, enemy, "ziqiao__slash")}
        lu.assertEquals(ally.hp, 1)
        if armour == "ziqiao__zouyu_fan" then
          lu.assertEquals(bot:getMark("ziqiao_zouyu_pending"), 1)
        end
      end)
    end
  end

  function suite:testCooperationTongfaPaysForAnUnmetCondition()
    scenario(function(room, bot, enemy, owner)
      fixture.installDualGenerals(room, owner, {main = "ziqiao_heg__jin004", deputy = "ziqiao_test__jin_2", kingdom = "jin"})
      room:setPlayerProperty(bot, "kingdom", "jin")
      room:setPlayerProperty(bot, "hp", 2)
      bot.serverplayer:setState(fk.Player_Robot)
      local gift = give(room, bot, "ziqiao__lightning")
      local card = Fk:cloneCard("ziqiao__slash")
      local rules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
      rules.setCardEntries(card, {{id = "tongfa_robot_draw", condition = "canqu", effect = "draw"}})
      room:useCard {from = bot, tos = {enemy}, card = card}
      lu.assertIs(room:getCardOwner(gift.id), owner)
      lu.assertEquals(bot:getHandcardNum(), 1)
    end)
  end

  function suite:testCooperationDushiPaysForAnEnemyFormation()
    scenario(function(room, bot, enemy)
      bot.serverplayer:setState(fk.Player_Robot)
      room:setPlayerProperty(enemy, "hp", 1)
      for _, to in ipairs(room:getOtherPlayers(bot)) do
        if to ~= enemy and bot.ai:isEnemy(to) then room:setPlayerProperty(to, "kingdom", "unknown") end
      end
      local card = give(room, bot, "ziqiao__lightning", 3, Card.Heart)
      local victims = Fk.skills.ziqiao__skill_wu007_2:getSkeleton().ziqiaoBurningTargets(bot)
      lu.assertEquals(table.map(victims, Util.IdMapper), {enemy.id})
      local chosen = room:askToCards(bot, {skill_name = "ziqiao__skill_wu007_2", min_num = 1, max_num = 1,
        pattern = ".|.|red", prompt = "#ziqiao__skill_wu007_2-burn:::1", cancelable = true})
      lu.assertEquals(chosen, {card.id})
    end)
  end
end
