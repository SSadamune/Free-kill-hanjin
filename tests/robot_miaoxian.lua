local T = __dofile("../../../tests/support/miaoxian.lua")
local function bot(p, code)
  T.install(p, code)
  p.serverplayer:setState(fk.Player_Robot)
  T.clear(p)
end

return function(suite, scenario, give, reply)
  function suite:testMiaoxianZhengyiAndDaofa()
    scenario(function(room, player, enemy, ally)
      bot(player, "han061")
      T.clear(ally)
      T.clear(enemy)
      room.current, ally.phase = ally, Player.Play
      for _ = 1, ally.maxHp do give(room, ally, "ziqiao__jink") end
      ally:addCardUseHistory("slash", 1)
      T.play(room, ally, give(room, ally, "ziqiao__blade"), {ally})
      lu.assertEquals(ally:usedCardTimes("slash", Player.HistoryPhase), 0)
      room.current, player.phase = player, Player.Play
      room:moveCardTo(give(room, enemy, "ziqiao__blade"), Card.PlayerEquip, enemy, fk.ReasonPut)
      local material = give(room, player, "ziqiao__lightning", 3, Card.Club)
      local use = reply(player, "PlayCard", {})
      lu.assertEquals(use.card.skill, "ziqiao__skill_han061_2")
      lu.assertEquals(use.targets, {enemy.id})
      room:handleUseCardReply(player, use)
      lu.assertEquals(player:usedSkillTimes("ziqiao__skill_han061_2", Player.HistoryPhase), 1)
      lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
    end)
  end

  function suite:testMiaoxianYingyanRemembersOnlyViewedCards()
    scenario(function(room, player, actor, victim)
      bot(player, "wu100")
      T.clear(actor)
      T.clear(victim)
      room.current, actor.phase = actor, Player.Play
      local duel = give(room, actor, "ziqiao__duel")
      room.logic:trigger(fk.EventPhaseStart, actor, {phase = Player.Play})
      lu.assertEquals(player:getMark("ziqiao_yingyan_target-turn"), actor.id)
      -- 猜对时先摸牌，再结算【决斗】。随机摸到【无懈可击】会立即用于保护队友。
      local reward = T.top(room, {{"ziqiao__jink", Card.Club, 2}})[1]
      local seen = T.play(room, actor, duel, {victim})
      lu.assertTrue(seen.ziqiao_yingyan[player.id])
      lu.assertEquals(player:getCardIds("h"), {reward})
      local hidden = give(room, actor, "ziqiao__snatch")
      local unseen = T.play(room, actor, hidden, {player})
      lu.assertEquals(player:getMark("ziqiao_yingyan_count-turn"), 2)
      lu.assertNil((unseen.ziqiao_yingyan or {})[player.id])
      lu.assertEquals(player:getHandcardNum(), 0)
    end)
  end

  function suite:testMiaoxianPrefersFreshWeaponAgainstYingyan()
    scenario(function(room, actor, watcher)
      bot(watcher, "wu100")
      actor.serverplayer:setState(fk.Player_Robot)
      local old = give(room, actor, "ziqiao__blade")
      local fresh = T.top(room, {{"ziqiao__spear", Card.Spade, 8}})[1]
      T.with(room, "ziqiao__skill_wu100_1", {
        viewCards = function(r, who, params, original)
          original(r, who, params)
          actor:drawCards(1, "test")
        end,
      }, function()
        GameEvent.Turn:create(TurnData:new(actor, "game_rule", {Player.Play})):exec()
      end)
      lu.assertEquals(room:getCardArea(fresh), Card.PlayerEquip)
      lu.assertEquals(room:getCardArea(old.id), Card.PlayerHand)
      lu.assertEquals(watcher:getHandcardNum(), 0)
    end)
  end

  function suite:testMiaoxianQirangSwapsTopAndMatchesAllThree()
    scenario(function(room, player, enemy)
      bot(player, "shu061")
      local low = give(room, player, "ziqiao__lightning")
      room.current, enemy.phase = enemy, Player.Play
      T.top(room, {{"ziqiao__slash", Card.Diamond, 8}, {"ziqiao__peach", Card.Heart, 9}, {"ziqiao__jink", Card.Club, 2}})
      room.logic:trigger(fk.EventPhaseStart, enemy, {phase = Player.Play})
      lu.assertEquals(room.draw_pile[1], low.id)
      room.logic:trigger(fk.TurnEnd, enemy, {})
      lu.assertEquals(player:getHandcardNum(), 4)
    end)
  end

  function suite:testMiaoxianBorrowSpearResponseFromAlliedFalu()
    scenario(function(room, player, enemy, owner)
      T.install(owner, "qun073")
      player.serverplayer:setState(fk.Player_Robot)
      for _ = 1, 2 do give(room, player, "ziqiao__lightning") end
      room:moveCardTo(give(room, enemy, "ziqiao__spear", 5, Card.Spade), Card.PlayerEquip, enemy, fk.ReasonPut)
      local fu = room:printCard("ziqiao__slash", Card.Club, 8)
      owner:addToPile("$ziqiao_falu", fu.id, true, "ziqiao__skill_qun073_1")
      local result = room:askToResponse(player, {pattern = "slash", skill_name = "test"})
      lu.assertNotNil(result)
      room:responseCard(result)
      lu.assertEquals(room:getCardArea(fu.id), Card.DiscardPile)
      lu.assertEquals(player:getHandcardNum(), 0)
    end)
  end

  function suite:testMiaoxianDianhuaActivelyBorrowsSpear()
    scenario(function(room, player, enemy, owner)
      T.install(owner, "qun073")
      T.clear(enemy)
      player.serverplayer:setState(fk.Player_Robot)
      local materials = {give(room, player, "ziqiao__jink").id, give(room, player, "ziqiao__jink").id}
      room:moveCardTo(give(room, enemy, "ziqiao__spear", 5, Card.Spade), Card.PlayerEquip, enemy, fk.ReasonPut)
      local fu = room:printCard("ziqiao__slash", Card.Club, 8)
      owner:addToPile("$ziqiao_falu", fu.id, true, "ziqiao__skill_qun073_1")
      enemy.hp, enemy.shield = 1, 0
      for i = 4, #room.players do room:setPlayerProperty(room.players[i], "kingdom", "unknown") end
      lu.assertTrue(player:hasSkill("ziqiao_dianhua&"))
      local action = reply(player, "PlayCard", {})
      lu.assertEquals(action.card.skill, "ziqiao_dianhua&")
      local logs, broadcast = {}, room.doBroadcastNotify
      function room:doBroadcastNotify(cmd, msg, ...)
        if cmd == "GameLog" and (msg.arg == "ziqiao_dianhua&" or msg.arg == "ziqiao__skill_qun073_2")
          and msg.type:startsWith("#InvokeSkill") then
          table.insert(logs, {msg.type, msg.from, msg.to})
        end
        return broadcast(self, cmd, msg, ...)
      end
      room:handleUseCardReply(player, action)
      room.doBroadcastNotify = broadcast
      lu.assertEquals(logs, {{"#InvokeSkillZiqiaoOther", player.id, {owner.id}}})
      lu.assertEquals(room:getCardArea(fu.id), Card.DiscardPile)
      for _, id in ipairs(materials) do lu.assertEquals(room:getCardArea(id), Card.DiscardPile) end
      lu.assertTrue(enemy.dead)
    end)
  end

  function suite:testMiaoxianChongxuUnlocksThenHelpsHuman()
    scenario(function(room, p, _, ally)
      bot(p, "wu081")
      T.clear(ally)
      ally.serverplayer:setState(fk.Player_Online)
      for _ = 1, p.hp do give(room, p, "ziqiao__jink") end
      local got = {}
      for i = 1, 4 do
        local to = room:askToChoosePlayers(p, {
          targets = {p, ally}, min_num = 1, max_num = 1, cancelable = false,
          skill_name = "ziqiao__skill_wu081_1", prompt = "#ziqiao-chongxu:::" .. i,
        })[1]
        got[i] = to.id
      end
      lu.assertEquals(got[1], p.id)
      lu.assertEquals(got[2], ally.id)
    end)
  end

  function suite:testMiaoxianTuiyanGiftAndExchange()
    scenario(function(room, player, _, ally)
      bot(player, "wei059")
      room:handleAddLoseSkills(player, "-ziqiao__skill_wei059_2", nil, false, true)
      ally.serverplayer:setState(fk.Player_Robot)
      T.clear(ally)
      local low = give(room, ally, "ziqiao__lightning")
      room.current, ally.phase = ally, Player.Start
      local ids = T.top(room, {{"ziqiao__peach", Card.Heart, 9}, {"ziqiao__slash", Card.Spade, 8}})
      room.logic:trigger(fk.EventPhaseStart, ally, {phase = Player.Start})
      lu.assertEquals(room:getCardArea(low.id), Card.DrawPile)
      lu.assertEquals(player:getCardIds("h"), {ids[1]})
      lu.assertEquals(room.draw_pile[1], ids[2])
    end)
  end

  function suite:testMiaoxianXundaoUsesRevealedCard()
    scenario(function(room, p)
      bot(p, "jin101")
      T.top(room, {{"ziqiao__jink", Card.Heart, 3}, {"ex_nihilo", Card.Heart, 9}, {"ziqiao__jink", Card.Club, 8}})
      room.current, p.phase = p, Player.Finish
      room.logic:trigger(fk.EventPhaseStart, p, {phase = Player.Finish})
      lu.assertEquals(p:getHandcardNum(), 2)
    end)
  end

  function suite:testMiaoxianHuilingUnlocksUse()
    scenario(function(room, p, _, ally)
      bot(p, "wu081")
      ally.serverplayer:setState(fk.Player_Robot)
      T.clear(ally)
      local gift = give(room, ally, "ziqiao__lightning")
      for _ = 1, p.hp do give(room, p, "ziqiao__jink") end
      local use = reply(p, "PlayCard", {})
      lu.assertEquals(use.card.skill, "ziqiao__skill_wu081_2")
      room:handleUseCardReply(p, use)
      lu.assertEquals(room:getCardOwner(gift.id).id, p.id)
      lu.assertEquals(p:getHandcardNum(), p.hp + 1)
    end)
  end

  function suite:testMiaoxianYuhuaCancelsHostileSlash()
    scenario(function(room, p, from)
      bot(p, "shu061")
      room:throwCard(give(room, p, "ziqiao__jink"), "test", p)
      T.top(room, {{"ziqiao__jink", Card.Club, 5}})
      local before = p.hp
      room:useVirtualCard("ziqiao__slash", nil, from, {p}, "test", true)
      lu.assertEquals(p.hp, before)
      lu.assertEquals(p:usedSkillTimes("ziqiao__skill_shu061_2", Player.HistoryTurn), 1)
    end)
  end

  function suite:testMiaoxianDujieReservesProtectionAtOneHp()
    scenario(function(room, p)
      bot(p, "jin101")
      p.hp = 1
      T.top(room, {{"ziqiao__jink", Card.Heart, 4}, {"ziqiao__jink", Card.Club, 2},
        {"ziqiao__jink", Card.Heart, 6}, {"ex_nihilo", Card.Heart, 10}})
      local picked
      T.with(room, "ziqiao__skill_jin101_1", {
        askToChoice = function(r, who, params, original)
          picked = original(r, who, params)
          return picked
        end,
      }, function()
        GameEvent.Turn:create(TurnData:new(p, "game_rule", {Player.Judge, Player.Finish})):exec()
      end)
      lu.assertEquals(picked, "ziqiao-dujie-0")
      lu.assertEquals(p.hp, 1)
      lu.assertEquals(p:usedSkillTimes("ziqiao__skill_jin101_1", Player.HistoryGame), 1)
    end)
  end

  function suite:testMiaoxianYindanUsesDistinctFactions()
    scenario(function(room, p)
      bot(p, "qun240")
      local played
      T.with(room, "#ziqiao_yindan_select", {
        askToUseActiveSkill = function(r, who, params, original)
          local ok, result = original(r, who, params)
          if ok then played = result.targets end
          return ok, result
        end,
      }, function()
        GameEvent.Turn:create(TurnData:new(p, "game_rule", {Player.Draw, Player.Play})):exec()
      end)
      lu.assertNotNil(played)
      lu.assertTrue(require("packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.yindan").valid(p, played))
    end)
  end

  function suite:testMiaoxianChiguiAddsEligibleEnemy()
    scenario(function(room, p, enemy, extra)
      bot(p, "qun240")
      room:setPlayerProperty(extra, "kingdom", "shu")
      room:setPlayerProperty(room.players[5], "kingdom", "shu")
      room:killPlayer {who = room.players[5]}
      T.clear(extra)
      T.clear(enemy)
      local use = {from = p, tos = {enemy}, card = Fk:cloneCard("ziqiao__duel")}
      room:useCard(use)
      lu.assertTrue(table.contains(use.tos, extra))
    end)
  end

  function suite:testMiaoxianPricesWangqiOnceForOffTurnDraw()
    scenario(function(room, p, enemy, ally)
      T.install(enemy, "han059")
      room:setPlayerProperty(room.players[5], "kingdom", "wei")
      local income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
      local own = income.drawScore(p.ai, p, 1)
      local shared = income.drawScore(p.ai, ally, 1)
      enemy:setSkillUseHistory("ziqiao__skill_han059_1", 1, Player.HistoryTurn)
      lu.assertEquals(income.drawScore(p.ai, p, 1), own)
      lu.assertTrue(income.drawScore(p.ai, ally, 1) > shared)
    end)
  end

  function suite:testMiaoxianWangqiDrawsForOffTurnAlly()
    scenario(function(room, p, enemy, ally)
      bot(p, "han059")
      room.current = enemy
      room:setPlayerProperty(room.players[5], "kingdom", "wei")
      ally:drawCards(1, "test")
      lu.assertEquals(p:getHandcardNum(), 1)
    end)
  end

  function suite:testMiaoxianEnemyFaluThreatensChainedAllyOnlyOnMatchingSuit()
    scenario(function(room, p, enemy, ally)
      T.install(enemy, "qun073")
      T.clear(enemy)
      T.clear(ally)
      ally.hp, ally.shield = 1, 0
      enemy:setChainState(true)
      ally:setChainState(true)
      local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
      local fu = room:printCard("ziqiao__jink", Card.Club, 6)
      enemy:addToPile("$ziqiao_falu", fu.id, true, "ziqiao__skill_qun073_1")
      local matching = give(room, p, "ziqiao__slash", 5, Card.Club)
      local safe = give(room, p, "ziqiao__slash", 5, Card.Heart)
      lu.assertTrue(cards.safeDamage(p.ai, safe, enemy))
      lu.assertFalse(cards.safeDamage(p.ai, matching, enemy))
      room:setPlayerMark(enemy, "ziqiao_zhenyi-turn", {fk.FireDamage, fk.ThunderDamage, fk.IceDamage})
      lu.assertTrue(cards.safeDamage(p.ai, matching, enemy))
    end)
  end

  function suite:testMiaoxianZhenyiExploitsEnemyChain()
    scenario(function(room, p, a, b)
      bot(p, "qun073")
      room:setPlayerProperty(b, "kingdom", "shu")
      T.clear(a)
      T.clear(b)
      local fu = give(room, p, "ex_nihilo", 4, Card.Club)
      T.play(room, p, fu, {p})
      lu.assertTrue(table.contains(p:getPile("$ziqiao_falu"), fu.id))
      a:setChainState(true)
      b:setChainState(true)
      local hp = b.hp
      T.play(room, p, give(room, p, "ziqiao__slash", 5, Card.Club), {a})
      lu.assertEquals(b.hp, hp - 1)
    end)
  end

  function suite:testMiaoxianWumeiFavorsAllyAndKeepsDyingEnemyInPlay()
    scenario(function(room, p, enemy, ally)
      bot(p, "wei100")
      T.clear(ally)
      T.clear(enemy)
      ally.serverplayer:setState(fk.Player_Robot)
      enemy.hp = 1
      give(room, enemy, "ziqiao__jink")
      give(room, ally, "ziqiao__jink")
      local duel = give(room, ally, "ziqiao__duel")
      local chosen = room:askToChoosePlayers(p, {targets = {enemy, ally}, min_num = 1, max_num = 1,
        cancelable = true, skill_name = "ziqiao__skill_wei100_1", prompt = "#ziqiao-wumei"})
      lu.assertIs(chosen[1], ally)
      local paid = room:askToDiscard(ally, {min_num = 1, max_num = 1, cancelable = false,
        skill_name = "ziqiao__skill_wei100_1", prompt = "#ziqiao-wumei-discard"})
      lu.assertEquals(paid, {duel.id})
    end)
  end

  function suite:testMiaoxianDreamDoesNotDiscountDyingOrArmor()
    scenario(function(room, p, enemy)
      local health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
      enemy.hp, enemy.shield = 2, 0
      local normal = health.harm(p.ai, enemy, 1)
      local lethal = health.harm(p.ai, enemy, 2)
      room:setPlayerMark(enemy, "ziqiao_wumei-turn", 2)
      lu.assertTrue(health.harm(p.ai, enemy, 1) < normal)
      lu.assertEquals(health.harm(p.ai, enemy, 2), lethal)
      lu.assertEquals(health.recovery(p.ai, enemy, 1), 0)
      enemy.shield = 1
      lu.assertEquals(health.harm(p.ai, enemy, 1), normal)
    end)
  end

  function suite:testMiaoxianCunsiDiscardsExactExcess()
    scenario(function(room, p, from)
      bot(p, "jin061")
      p.hp = 2
      for _ = 1, 3 do give(room, p, "ziqiao__lightning") end
      room:damage {from = from, to = p, damage = 1}
      lu.assertEquals({p.hp, p:getHandcardNum()}, {2, 2})
      room:damage {from = from, to = p, damage = 1}
      lu.assertEquals(p.hp, 1)
    end)
  end

  function suite:testMiaoxianQiuqianUsesFreeCardThenStops()
    scenario(function(room, p)
      bot(p, "shu056")
      local id = room:printCard("ex_nihilo", Card.Heart, 8).id
      p:addToPile("$ziqiao_qian", id, false, "ziqiao__skill_shu056_1")
      local use = reply(p, "PlayCard", {})
      lu.assertEquals(use.card.skill, "ziqiao__skill_shu056_2")
      room:handleUseCardReply(p, use)
      lu.assertEquals(p:getHandcardNum(), 2)
      T.clear(p)
      local again = reply(p, "PlayCard", {})
      lu.assertFalse(type(again) == "table" and type(again.card) == "table" and again.card.skill == use.card.skill)
    end)
  end
end
