return function(suite, scenario, give, fixture)
  function suite:testCooperationJianglueRevealsAndDistributes()
    scenario(function(room, wp, hidden)
      fixture.installBlankGenerals(room, {"wei", "wu", "jin", "jin", "han", "qun", "wu", "wei"})
      fixture.installDualGenerals(room, wp, {main = "qiao_heg__shu023", deputy = "qiao_test__shu_2", kingdom = "shu"})
      fixture.installDualGenerals(room, hidden, {main = "qiao_heg__shu002", deputy = "qiao_test__shu_2", kingdom = "shu"})
      hidden:hideGeneral(true)
      hidden:hideGeneral(false)
      room:setPlayerProperty(hidden, "kingdom", "unknown")
      room:setPlayerMark(hidden, "__heg_kingdom", "shu")
      for _, bot in ipairs({wp, hidden}) do bot.serverplayer:setState(fk.Player_Robot) end
      give(room, wp, "qiao__slash")
      give(room, wp, "qiao__slash")
      local old = hidden.maxHp
      local name, gave = "qiao__skill_shu023_1", false
      fixture.withSkillRequests(room, "#qiao__skill_shu023_1_give", {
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
      local name = "qiao__skill_jinhan092_2"
      lu.assertTrue(room:askToSkillInvoke(bot, {skill_name = name, prompt = "#qiao_jiecao-aid:" .. ally.id}))
      lu.assertFalse(room:askToSkillInvoke(bot, {skill_name = name, prompt = "#qiao_jiecao-aid:" .. enemy.id}))
      for _, suit in ipairs({Card.Heart, Card.Heart, Card.Club, Card.Diamond, Card.Spade}) do
        give(room, bot, "qiao__slash", 5, suit)
      end
      local cards = room:askToDiscard(bot, {skill_name = name, min_num = 4, max_num = 4, skip = true,
        prompt = "#qiao_gongqin-discard::" .. ally.id, cancelable = false})
      local suits = {}
      for _, id in ipairs(cards) do table.insertIfNeed(suits, Fk:getCardById(id).suit) end
      lu.assertEquals(#suits, 4)
      lu.assertTrue(room:askToSkillInvoke(bot, {skill_name = "qiao__skill_wei037_1",
        prompt = "#qiao-xinggong-chain::" .. ally.id}))
    end)
  end
end
