local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local Sources = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"
local Retinue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.retinue_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"

local BAZHEN = "ziqiao__retinue_skill_bazhenbing"
local LURE = "ziqiao__lure_tiger"

local function playPhase(room, target)
  room.logic:trigger(fk.EventPhaseStart, target, PhaseData:new {
    who = target, reason = "game_rule", phase = Player.Play,
  })
end

return function(suite, scenario, give, _, keepPublicOpponents)
  function suite:testRetinueDanyangPricesDistinctHoldersAndFurtherAlliedCopies()
    scenario(function(room, player, _, ally)
      local wing = "ziqiao_heg__retinue_danyang_qingjin"
      local src = { general = wing, skill = Sources.skillFor(wing), origin = "granted" }
      local partner = room.players[5]
      room:setPlayerProperty(partner, "kingdom", player.kingdom)
      local function value()
        local _, score = Retinue.best(player.ai, { wing })
        return score
      end
      local empty = value()
      R.grant(ally, src)
      local single = value()
      local duplicate = R.grant(ally, src)
      local together = value()
      R.remove(ally, duplicate.id)
      R.grant(partner, src)
      local split = value()
      lu.assertTrue(empty < single and single < together and together < split)
      lu.assertTrue(split >= 2 * Income.unknown(player.ai, player))
      for _ = 1, 5 do R.grant(ally, src) end
      local stacked = value()
      R.grant(ally, src)
      lu.assertTrue(value() > stacked and stacked > split)
    end)
  end

  function suite:testRetinueFeixiongPricesOnlyTheBestSingleTarget()
    scenario(function(room, player, enemy, ally)
      local second = room.players[5]
      room:setPlayerProperty(second, "kingdom", enemy.kingdom)
      keepPublicOpponents(room, player, enemy, second)
      local function value()
        local _, score = Retinue.best(player.ai, { "ziqiao_heg__retinue_feixiongjun" })
        return score
      end
      for _, p in ipairs(room.players) do
        p:throwAllCards("hej")
        room:setPlayerProperty(p, "hp", 4)
        room:setPlayerProperty(p, "shield", 0)
      end
      room:setPlayerProperty(player, "hp", 3)
      lu.assertEquals(value(), 0)
      room:setPlayerProperty(enemy, "hp", 3)
      local one = value()
      lu.assertTrue(one > 0)
      room:setPlayerProperty(room.players[5], "hp", 3)
      room:setPlayerProperty(ally, "hp", 3)
      lu.assertAlmostEquals(value(), one, 1e-8)
    end)
  end

  function suite:testRetinueJiefanweiNeedsAWoundedTargetAndAffordableCards()
    scenario(function(room, player, _, ally)
      local function value()
        local _, score = Retinue.best(player.ai, { "ziqiao_heg__retinue_jiefanwei" })
        return score
      end
      room:setPlayerProperty(ally, "hp", 1)
      lu.assertEquals(value(), 0)
      give(room, player, "ziqiao__lightning")
      give(room, player, "ziqiao__lure_tiger")
      lu.assertTrue(value() > 0)
      room:setPlayerProperty(ally, "hp", ally.maxHp)
      lu.assertEquals(value(), 0)
    end)
  end

  local function captureLure(room, uses)
    local original = room.useCard
    room.useCard = function(self, use)
      if use.card and use.card.name == LURE then
        table.insert(uses, table.map(use.tos, Util.IdMapper))
      end
      return original(self, use)
    end
    return function() room.useCard = original end
  end

  --- 敌方出牌阶段：把本回合可能被打倒的队友移出保护，不选当前回合角色；
  --- 实际使用后同一实例本轮的轮次机会被消费。
  function suite:testBazhenbingProtectsWoundedAllyOnEnemyPlayPhase()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      local instance = R.grant(player, {
        general = "ziqiao_heg__retinue_bazhenbing", skill = BAZHEN, origin = "granted",
      })
      room:setPlayerProperty(ally, "hp", 1)
      room:setPlayerProperty(ally, "shield", 0)
      room.current = enemy
      local uses = {}
      local restore = captureLure(room, uses)
      playPhase(room, enemy)
      -- 轮次技：同一实例本回合再次询问时应直接取消。
      playPhase(room, enemy)
      restore()

      lu.assertEquals(#uses, 1, "八阵兵每实例每轮只应使用一次调虎离山")
      lu.assertItemsEquals(uses[1], { ally.id })
      lu.assertEquals(ally:getMark("@@lure_tiger-turn"), 1)
      lu.assertEquals(enemy:getMark("@@lure_tiger-turn"), 0)
      lu.assertNotNil(instance.bazhen_round, "实际使用后应消费该实例的轮次机会")
    end)
  end

  --- 己方出牌阶段：不把敌人移出（会屏蔽我方后续用牌）；取消不消费轮次，
  --- 之后敌方出牌阶段仍可发动。
  function suite:testBazhenbingDeclinesOnOwnPlayPhaseAndKeepsRound()
    scenario(function(room, player, enemy, ally)
      player.serverplayer:setState(fk.Player_Robot)
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      local instance = R.grant(player, {
        general = "ziqiao_heg__retinue_bazhenbing", skill = BAZHEN, origin = "granted",
      })
      room:setPlayerProperty(ally, "hp", 1)
      room:setPlayerProperty(ally, "shield", 0)
      local uses = {}
      local restore = captureLure(room, uses)
      room.current = player
      playPhase(room, player)
      lu.assertEquals(#uses, 0, "己方回合不应主动把敌人移出")
      lu.assertEquals(ally:getMark("@@lure_tiger-turn"), 0)
      lu.assertNil(instance.bazhen_round, "取消不应消费该实例的轮次机会")
      room.current = enemy
      playPhase(room, enemy)
      restore()

      lu.assertEquals(#uses, 1)
      lu.assertItemsEquals(uses[1], { ally.id })
      lu.assertEquals(ally:getMark("@@lure_tiger-turn"), 1)
    end)
  end

  function suite:testBazhenbingSetsUpAnAreaAttackOnOwnTurn()
    scenario(function(room, player, _, ally)
      player.serverplayer:setState(fk.Player_Robot)
      for _, actor in ipairs(room.players) do
        if actor ~= player and actor ~= ally then room:setPlayerProperty(actor, "kingdom", "shu") end
      end
      room:setPlayerProperty(ally, "hp", 1)
      room:setPlayerProperty(ally, "shield", 0)
      R.grant(player, { general = "ziqiao_heg__retinue_bazhenbing", skill = BAZHEN, origin = "granted" })
      local arrows = give(room, player, "ziqiao__archery_attack")
      playPhase(room, player)
      lu.assertEquals(ally:getMark("@@lure_tiger-turn"), 1)
      lu.assertEquals(Request:new(player, "PlayCard"):getResult(player).card, arrows.id)
    end)
  end

  function suite:testFeixiongjunUsesLethalSlashOnAnEmptyEnemy()
    scenario(function(room, player, enemy)
      keepPublicOpponents(room, player, enemy)
      player.serverplayer:setState(fk.Player_Robot)
      for _, actor in ipairs(room.players) do actor:throwAllCards("h") end
      room:setPlayerProperty(player, "hp", 1)
      room:setPlayerProperty(enemy, "hp", 1)
      room:setPlayerProperty(enemy, "shield", 0)
      local skill = "ziqiao__retinue_skill_feixiongjun"
      R.grant(player, { general = "ziqiao_heg__retinue_feixiongjun", skill = skill, origin = "granted" })
      local action = Request:new(player, "PlayCard"):getResult(player)
      lu.assertEquals(action.card.skill, skill)
      lu.assertEquals(action.targets, { enemy.id })
      room:handleUseCardReply(player, action)
      lu.assertTrue(enemy.dead or enemy.hp <= 0)
    end)
  end
end
