local Visibility = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_visibility"

return function(suite, scenario, give, _, keepPublicOpponents)
  -- 并州狼骑：对方无手牌时，一张实体【杀】即可让【决斗】落在其身上。
  function suite:testBingzhouDuelBeatsCardlessEnemy()
    scenario(function(room, player, enemy)
      keepPublicOpponents(room, player, enemy)
      player.serverplayer:setState(fk.Player_Robot)
      local name = "ziqiao__retinue_skill_bingzhou_langqi"
      room:handleAddLoseSkills(player, name, nil, false, true)
      room:setPlayerProperty(enemy, "hp", 2)
      local enemyHand = enemy:getCardIds("h")
      if #enemyHand > 0 then room:throwCard(enemyHand, "test", enemy, enemy) end
      give(room, player, "ziqiao__slash")
      give(room, player, "ziqiao__jink")
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(action.card.skill, name)
      lu.assertEquals(action.targets, { enemy.id })
      room:handleUseCardReply(player, action)
      lu.assertEquals(enemy.hp, 1)
      lu.assertEquals(player:getMark("ziqiao_bingzhou_direct-phase"), 1)
    end)
  end

  -- 西园军：同势力角色出牌阶段开始时，只封锁确定敌人的手牌，不锁己方。
  function suite:testXiyuanjunLocksEnemyHandOnly()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      local name = "ziqiao__retinue_skill_xiyuanjun"
      room:handleAddLoseSkills(player, name, nil, false, true)
      for _, actor in ipairs(room.players) do
        local hand = actor:getCardIds("h")
        if actor ~= ally and #hand > 0 then room:throwCard(hand, "test", actor, actor) end
      end
      local enemyCard = give(room, enemy, "ziqiao__peach")
      local allyCard = give(room, ally, "ziqiao__jink")
      ally.phase = Player.Play
      room.current = ally
      room.logic:trigger(fk.EventPhaseStart, ally, {})
      lu.assertEquals(Fk:getCardById(enemyCard.id):getMark(Visibility.XIYUAN_OPEN), 1)
      lu.assertEquals(Fk:getCardById(allyCard.id):getMark(Visibility.XIYUAN_OPEN), 0)
      lu.assertEquals(room:getCardOwner(enemyCard.id).id, enemy.id)
    end)
  end

  -- 穆顺：值得取得的高价弃牌才接受，取得后建立本回合下一次弃牌的失血罚。
  function suite:testMushunTakesHighValueDiscardAndSetsPenalty()
    scenario(function(room, player)
      player.serverplayer:setState(fk.Player_Robot)
      local name = "ziqiao__retinue_skill_mushun"
      room:handleAddLoseSkills(player, name, nil, false, true)
      player.hp = 3
      local peach = give(room, player, "ziqiao__peach")
      room:throwCard(peach, "test", player, player)
      lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
      lu.assertEquals(player:getMark(name .. "-used-turn"), 1)
      lu.assertEquals(player:getMark("ziqiao_mushun_punish-turn"), 1)
    end)
  end

  -- 白马义从：打出【闪】后获得来源的公开装备，暗手牌交由引擎随机。
  function suite:testBaimaTakesPublicEquipmentAfterJink()
    scenario(function(room, player, enemy)
      player.serverplayer:setState(fk.Player_Robot)
      local name = "ziqiao__retinue_skill_baima_yicong"
      room:handleAddLoseSkills(player, name, nil, false, true)
      local enemyHand = enemy:getCardIds("h")
      if #enemyHand > 0 then room:throwCard(enemyHand, "test", enemy, enemy) end
      give(room, player, "ziqiao__jink")
      local slash = give(room, enemy, "ziqiao__slash")
      local armor = give(room, enemy, "ziqiao__nioh_shield")
      room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
      room:useCard { from = enemy, tos = { player }, card = Fk:getCardById(slash.id) }
      lu.assertEquals(room:getCardOwner(armor.id).id, player.id)
    end)
  end

  -- 文虎：实际弃置判定区、回答虚拟【决斗】请求并造成伤害。
  function suite:testWenhuDiscardsJudgeZoneAndDealsDuelDamage()
    scenario(function(room, player, enemy)
      player.serverplayer:setState(fk.Player_Robot)
      local name = "ziqiao__retinue_skill_wenhu"
      room:handleAddLoseSkills(player, name, nil, false, true)
      local enemyHand = enemy:getCardIds("h")
      if #enemyHand > 0 then room:throwCard(enemyHand, "test", enemy, enemy) end
      room:setPlayerProperty(enemy, "hp", 3)
      local delay = give(room, player, "ziqiao__indulgence")
      room:moveCardTo(delay, Card.PlayerJudge, player, fk.ReasonPut)
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(action.card.skill, name)
      lu.assertEquals(action.interaction_data, "#ziqiao__retinue_skill_wenhu-judge")
      room:handleUseCardReply(player, action)
      lu.assertEquals(room:getCardArea(delay.id), Card.DiscardPile)
      lu.assertEquals(enemy.hp, 2)
    end)
  end

  -- 文虎：没有判定区时，可用一张低价手牌换一次【决斗】伤害。
  function suite:testWenhuTradesCheapHandCardForDuelDamage()
    scenario(function(room, player, enemy)
      for _, target in ipairs(room:getOtherPlayers(player)) do
        if target ~= enemy and player.ai:isEnemy(target) then room:setPlayerProperty(target, "kingdom", "unknown") end
      end
      player.serverplayer:setState(fk.Player_Robot)
      local name = "ziqiao__retinue_skill_wenhu"
      room:handleAddLoseSkills(player, name, nil, false, true)
      local enemyHand = enemy:getCardIds("h")
      if #enemyHand > 0 then room:throwCard(enemyHand, "test", enemy, enemy) end
      room:setPlayerProperty(enemy, "hp", 2)
      local equipped = give(room, player, "ziqiao__nioh_shield")
      room:moveCardTo(equipped, Card.PlayerEquip, player, fk.ReasonPut)
      local cheap = give(room, player, "ziqiao__nioh_shield")
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(action.card.skill, name)
      lu.assertEquals(action.interaction_data, "#ziqiao__retinue_skill_wenhu-hand")
      room:handleUseCardReply(player, action)
      lu.assertEquals(room:getCardArea(cheap.id), Card.DiscardPile)
      lu.assertEquals(enemy.hp, 1)
    end)
  end
end
