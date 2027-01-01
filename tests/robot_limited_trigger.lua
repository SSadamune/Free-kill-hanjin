local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")

Testziqiao_robot_limited_trigger = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function scenario(fn)
  local ok, err
  FkTest.runInRoom(function()
    local room = FkTest.room
    room:setBanner("RoundCount", 1)
    T.installBlankGenerals(room, { "han", "han", "wei", "wu", "qun", "jin", "shu", "qun" })
    for _, actor in ipairs(room.players) do
      actor.ai.personalityAxes = nil
      local hand = actor:getCardIds("h")
      if #hand > 0 then room:throwCard(hand, "test", actor, actor) end
    end
    room.current = room.players[1]
    room.players[1].phase = Player.Start
    ok, err = xpcall(fn, debug.traceback, room, room.players[1], room.players[2], room.players[3])
  end)
  assert(ok, err or "Robot limited-skill scenario did not reach its assertions")
end

local function give(room, player, name, suit, number)
  local card = room:printCard(name, suit or Card.Heart, number or 5)
  room:obtainCard(player, card, false, fk.ReasonJustMove)
  return card
end

local function yuejianWindows(personality, future)
  scenario(function(room, player, friend, ally)
    local skill = "ziqiao__skill_wei022_2"
    T.installBlankGenerals(room, { "wei", "wei", "wei", "wu", "qun", "jin", "shu", "qun" })
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = personality
    room:handleAddLoseSkills(player, skill, nil, false, true)
    room:setPlayerProperty(friend, "maxHp", 4)
    room:setPlayerProperty(friend, "hp", 4)
    room:setPlayerProperty(ally, "maxHp", 4)
    room:setPlayerProperty(ally, "hp", 2)
    for _ = 1, 2 do give(room, ally, "ziqiao__jink") end

    local function startTurn(target)
      local applied
      room:setCurrent(target)
      local turn = GameEvent.Turn:create(TurnData:new(target, "game_rule", { Player.Start, Player.Discard }))
      function turn:main()
        room:setPlayerProperty(target, "phase", Player.Start)
        room.logic:trigger(fk.EventPhaseStart, target, { phase = Player.Start })
        applied = target:getMark("ziqiao_wei022_yuejian-turn")
      end
      turn:exec()
      return applied
    end

    local round = GameEvent.Round:create(RoundData:new { turn_table = future and { friend, ally } or { friend } })
    function round:main()
      local waits = future and personality.strategy > 0
      lu.assertEquals(startTurn(friend), waits and 0 or 1)
      lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryRound), waits and 0 or 1)
      if future then
        table.remove(self.data.turn_table, 1)
        lu.assertEquals(startTurn(ally), waits and 1 or 0)
        lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryRound), 1)
      end
    end
    round:exec()
  end)
end

function Testziqiao_robot_limited_trigger:testYuejianPatientRobotWaitsForBetterAlly()
  yuejianWindows({ strategy = 1, risk = 1 }, true)
end

function Testziqiao_robot_limited_trigger:testYuejianValuesSameFutureLessWithDifferentPersonality()
  yuejianWindows({ strategy = -1, risk = -1 }, true)
end

function Testziqiao_robot_limited_trigger:testYuejianSpendsWhenNoWindowRemains()
  yuejianWindows({ strategy = 1, risk = 1 }, false)
end

function Testziqiao_robot_limited_trigger:testYimieWaitsForDamageThatCanPutEnemyInDying()
  scenario(function(room, player, _, enemy)
    for _, actor in ipairs(room:getOtherPlayers(player)) do
      if actor ~= enemy then room:setPlayerProperty(actor, "kingdom", "unknown") end
    end
    local skill = "ziqiao__skill_jin002_2"
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__jin002", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = { strategy = 1, risk = 1 }
    room:setPlayerProperty(player, "hp", 2)
    room:setPlayerProperty(enemy, "maxHp", 4)
    room:setPlayerProperty(enemy, "hp", 4)
    room:damage { from = player, to = enemy, damage = 1 }
    lu.assertEquals(enemy.hp, 3)
    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 0)
    room:damage { from = player, to = enemy, damage = 2 }
    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 1)
    lu.assertTrue(enemy.dead)
  end)
end

local function raoxiWindows(spent)
  scenario(function(room, player, _, enemy)
    local skill = "ziqiao__skill_qunwu254_1"
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = { strategy = 1, risk = 1 }
    room:handleAddLoseSkills(player, skill, nil, false, true)
    local nextEnemy = room.players[4]
    for index = 3, #room.players do
      room:setPlayerProperty(room.players[index], "kingdom", enemy.kingdom)
    end
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(nextEnemy, "hp", 1)
    for _ = 1, 6 do give(room, enemy, "ziqiao__jink") end
    enemy.serverplayer:setState(fk.Player_Robot)

    local round = GameEvent.Round:create(RoundData:new { turn_table = { enemy, nextEnemy } })
    function round:main()
      player:setSkillUseHistory(skill, spent, Player.HistoryRound)
      room:setCurrent(enemy)
      room:setPlayerProperty(enemy, "phase", Player.Finish)
      room.logic:trigger(fk.EventPhaseStart, enemy, { phase = Player.Finish })
      lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryRound), 1)
      lu.assertEquals(enemy:getHandcardNum(), spent == 0 and 5 or 6)
      table.remove(self.data.turn_table, 1)
      room:setCurrent(nextEnemy)
      room:setPlayerProperty(nextEnemy, "phase", Player.Finish)
      room.logic:trigger(fk.EventPhaseStart, nextEnemy, { phase = Player.Finish })
      lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryRound), 2)
      lu.assertTrue(nextEnemy.dead)
    end
    round:exec()
  end)
end

function Testziqiao_robot_limited_trigger:testRaoxiSpendsOneOfTwoUsesWhenOnlyOneWindowRemains()
  raoxiWindows(0)
end

function Testziqiao_robot_limited_trigger:testRaoxiRetainsItsLastUseForAWeakEnemy()
  raoxiWindows(1)
end

function Testziqiao_robot_limited_trigger:testWeijingKeepsLastUseForDefenseDuringThisRound()
  scenario(function(room, player, enemy)
    local skill = "ziqiao__skill_weijin069_1"
    T.installBlankGenerals(room, { "wei", "shu", "wei", "wei", "wei", "wei", "wei", "wei" })
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = { strategy = 1, risk = 1 }
    room:handleAddLoseSkills(player, skill, nil, false, true)
    room:setPlayerProperty(player, "hp", 1)
    room:setPlayerProperty(enemy, "hp", 4)
    local slash = give(room, enemy, "ziqiao__slash")
    for _ = 1, 5 do give(room, enemy, "ziqiao__jink") end
    give(room, player, "ziqiao__nullification")

    local round = GameEvent.Round:create(RoundData:new { turn_table = { player, enemy } })
    function round:main()
      room:setCurrent(player)
      room:setPlayerProperty(player, "phase", Player.Play)
      local reply = Request:new(player, "PlayCard"):getResult(player)
      lu.assertTrue(type(reply) ~= "table" or type(reply.card) ~= "table" or reply.card.skill ~= skill)
      lu.assertEquals(player:getMark(skill .. "-round"), 0)
      table.remove(self.data.turn_table, 1)
      room:setCurrent(enemy)
      room:setPlayerProperty(enemy, "phase", Player.Play)
      room:useCard { from = enemy, tos = { player }, card = slash }
      lu.assertEquals(player.hp, 1)
      lu.assertEquals(player:getMark(skill .. "-round"), 1)
    end
    round:exec()
  end)
end

local function weijingDefense(name, shouldUse)
  scenario(function(room, player, enemy)
    local skill = "ziqiao__skill_weijin069_1"
    T.installBlankGenerals(room, { "wei", "shu", "wei", "wei", "wei", "wei", "wei", "wei" })
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = { strategy = 1, risk = 1, tactics = 1 }
    room:handleAddLoseSkills(player, skill, nil, false, true)
    room:setPlayerProperty(player, "hp", shouldUse and 1 or 2)
    room:setPlayerProperty(player, "shield", 0)
    room:setPlayerProperty(enemy, "hp", 1)
    room:setPlayerProperty(enemy, "shield", 0)
    give(room, player, "ziqiao__lightning")
    local attack = give(room, enemy, name)
    local round = GameEvent.Round:create(RoundData:new { turn_table = { enemy, player } })
    local spent
    function round:main()
      room:setCurrent(enemy)
      room:setPlayerProperty(enemy, "phase", Player.Play)
      room:useCard { from = enemy, tos = { player }, card = attack }
      spent = player:getMark(skill .. "-round")
    end
    round:exec()
    lu.assertEquals(player.hp, 1)
    lu.assertEquals(spent, shouldUse and 1 or 0)
  end)
end

function Testziqiao_robot_limited_trigger:testWeijingAnswersLethalSlashBeforeItsOwnTurn()
  weijingDefense("ziqiao__slash", true)
end

function Testziqiao_robot_limited_trigger:testWeijingCannotPlayJinkAgainstArcheryAttack()
  weijingDefense("ziqiao__archery_attack", false)
end

local function zhuizhuLethalDamage(toSelf)
  scenario(function(room, player, friend, enemy)
    local skill = "ziqiao__skill_jin021_2"
    local futureAlly = room.players[4]
    T.installBlankGenerals(room, { "han", "han", "wei", "han", "qun", "jin", "shu", "qun" })
    player.serverplayer:setState(fk.Player_Robot)
    player.ai.personalityAxes = toSelf and { strategy = 1, risk = 1, tactics = 1 } or nil
    room:handleAddLoseSkills(player, skill, nil, false, true)
    local victim = toSelf and player or friend
    room:setPlayerProperty(victim, "hp", 1)
    room:setPlayerProperty(victim, "shield", 0)
    room:setPlayerProperty(futureAlly, "hp", toSelf and 1 or 2)
    room:setPlayerProperty(futureAlly, "shield", 0)
    for _ = 1, 6 do give(room, enemy, "ziqiao__jink") end
    lu.assertTrue(enemy:inMyAttackRange(futureAlly))

    local source = room.players[5]
    room:setCurrent(source)
    room:setPlayerProperty(source, "phase", Player.Play)
    local round = GameEvent.Round:create(RoundData:new { turn_table = { source, enemy } })
    local spent
    function round:main()
      -- Keep the chosen order's outcome fixed while the robot answers both invocations.
      local junling = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.junling"
      local previous = junling.ask
      junling.ask = function() return true end
      local ok, err = pcall(room.damage, room, { from = source, to = victim, damage = 1 })
      junling.ask = previous
      assert(ok, err)
      spent = player:usedSkillTimes(skill, Player.HistoryRound)
    end
    round:exec()
    lu.assertEquals(victim.hp, 1)
    lu.assertEquals(spent, 1)
  end)
end

function Testziqiao_robot_limited_trigger:testZhuizhuSavesAllyBeforeALaterThreatOfOneDamage()
  zhuizhuLethalDamage(false)
end

function Testziqiao_robot_limited_trigger:testZhuizhuSavesItselfBeforeAnotherLethalWindow()
  zhuizhuLethalDamage(true)
end

function Testziqiao_robot_limited_trigger:testReservePricesOnlyTheFutureWindowDisplacedByThisUse()
  local opportunity = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_opportunity"
  local ai = {}
  local windows = { { value = 10, chance = 0.5 }, { value = 4, chance = 1 } }
  lu.assertEquals(opportunity.reserve(ai, windows, 1), 7)
  lu.assertEquals(opportunity.reserve(ai, windows, 2), 2)
  lu.assertEquals(opportunity.reserve(ai, windows, 3), 0)
  lu.assertEquals(opportunity.reserve(ai, {}, 1), 0)
end

function Testziqiao_robot_limited_trigger:testXingwuTradesHandToDamagingAllyAndDraws()
  scenario(function(room, player, friend, enemy)
    local skill = "ziqiao__skill_hanwei032_1"
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__hanwei032", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    player.serverplayer:setState(fk.Player_Robot)
    local gift = give(room, player, "ziqiao__jink")
    for _ = 1, 2 do give(room, friend, "ziqiao__slash") end
    local blade = give(room, friend, "ziqiao__qinggang_sword")
    room:moveCardTo(blade, Card.PlayerEquip, friend, fk.ReasonPut)
    room:setPlayerProperty(friend, "phase", Player.Start)

    room.logic:trigger(fk.EventPhaseStart, friend, { phase = Player.Start })

    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 1)
    lu.assertEquals(room:getCardOwner(gift.id).id, friend.id)
    lu.assertEquals(player:getHandcardNum(), 0)

    room.logic:trigger(fk.Damage, friend, { from = friend, to = enemy, damage = 1 })
    lu.assertEquals(player:getHandcardNum(), 2)
  end)
end

function Testziqiao_robot_limited_trigger:testJiguoHealsAlliesAndGivesTheCheapestCard()
  scenario(function(room, player, friend, enemy)
    local skill = "ziqiao__skill_shujin083_2"
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__shujin083", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    T.installDualGenerals(room, friend, {
      main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    player.serverplayer:setState(fk.Player_Robot)
    friend.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(player, "hp", player.maxHp - 1)
    room:setPlayerProperty(friend, "hp", friend.maxHp - 1)
    local cheap = give(room, player, "ziqiao__lightning")
    local peach = give(room, player, "ziqiao__peach")
    give(room, friend, "ziqiao__lightning")
    local killer = room.players[4]

    room:killPlayer { who = enemy, killer = killer }

    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 1)
    lu.assertEquals(player.hp, player.maxHp)
    lu.assertEquals(room:getCardOwner(cheap.id).id, killer.id)
    lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
  end)
end

function Testziqiao_robot_limited_trigger:testHuhuMovesAllCardsAndSpendsTheCheapestAsWine()
  scenario(function(room, player, _, enemy)
    local skill = "ziqiao__skill_jinqun080_2"
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__jinqun080", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    player.serverplayer:setState(fk.Player_Robot)
    local slash = give(room, player, "ziqiao__slash")
    local jink = give(room, player, "ziqiao__jink")
    room:setPlayerProperty(player, "hp", 1)

    room:damage { from = enemy, to = player, damage = 1 }

    lu.assertTrue(player:usedSkillTimes(skill, Player.HistoryGame) > 0)
    lu.assertEquals(player.hp, 1)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(jink.id), Card.Void)
  end)
end

function Testziqiao_robot_limited_trigger:testHuhuRetainsWhenOwnPeachCanAlreadyRescue()
  scenario(function(room, player, _, enemy)
    local skill = "ziqiao__skill_jinqun080_2"
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__jinqun080", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    player.serverplayer:setState(fk.Player_Robot)
    local peach = give(room, player, "ziqiao__peach")
    local jink = give(room, player, "ziqiao__jink")
    room:setPlayerProperty(player, "hp", 1)

    room:damage { from = enemy, to = player, damage = 1 }

    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 0)
    lu.assertEquals(player.hp, 1)
    lu.assertEquals(room:getCardArea(peach.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(jink.id), Card.PlayerHand)
  end)
end

local luanchang = "ziqiao__skill_em_qun006_2"

local function triggerLuanchangWithGobletIn(room, player, area)
  T.installDualGenerals(room, player, {
    main = "ziqiao_heg__em_qun006", deputy = "ziqiao_test__qun_2", kingdom = "qun",
  })
  player.serverplayer:setState(fk.Player_Robot)
  room:setPlayerProperty(player, "hp", 1)
  room:setPlayerProperty(player, "phase", Player.Start)
  lu.assertTrue(player:isKongcheng())

  -- 清空随机起手可能已经把樽送进弃牌堆，两例都显式摆放这张正式装备。
  local goblet = assert(table.find(Fk.cards, function(card) return card.name == "ziqiao__xuehai_mowangzun" end))
  room:moveCardTo(goblet.id, area, nil, fk.ReasonJustMove)
  lu.assertEquals(room:getCardArea(goblet.id), area)
  room.logic:trigger(fk.EventPhaseStart, player, { phase = Player.Start })
  return goblet.id
end

function Testziqiao_robot_limited_trigger:testLuanchangRetainsWhenGobletIsInDrawPile()
  scenario(function(room, player)
    local id = triggerLuanchangWithGobletIn(room, player, Card.DrawPile)
    lu.assertEquals(player:usedSkillTimes(luanchang, Player.HistoryGame), 0)
    lu.assertEquals(player:getMark("ziqiao_luanchang_active"), 0)
    lu.assertEquals(room:getCardArea(id), Card.DrawPile)
  end)
end

function Testziqiao_robot_limited_trigger:testLuanchangEquipsGobletFromDiscardPile()
  scenario(function(room, player)
    local id = triggerLuanchangWithGobletIn(room, player, Card.DiscardPile)
    lu.assertEquals(player:usedSkillTimes(luanchang, Player.HistoryGame), 1)
    lu.assertEquals(player:getMark("ziqiao_luanchang_active"), 1)
    lu.assertEquals(room:getCardArea(id), Card.PlayerEquip)
    lu.assertEquals(room:getCardOwner(id).id, player.id)
  end)
end

function Testziqiao_robot_limited_trigger:testZongziRetainsWhenEnemyHasNoActionableCards()
  scenario(function(room, player, _, enemy)
    local skill = "ziqiao__skill_am_weishujin028_2"
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__am_weishujin028", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(enemy, "hp", 2)
    for _ = 1, 3 do
      local card = room:printCard("ziqiao__jink", Card.Heart, 5)
      enemy:addToPile("ziqiao_quan", card.id, true, skill, player)
    end

    room.logic:trigger(fk.TurnStart, enemy, { who = enemy })

    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 0)
  end)
end

function Testziqiao_robot_limited_trigger:testZongziRetainsForAFriendlyTurn()
  scenario(function(room, player, friend, enemy)
    local skill = "ziqiao__skill_am_weishujin028_2"
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__am_weishujin028", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    T.installDualGenerals(room, friend, {
      main = "ziqiao_test__qun_1", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    player.serverplayer:setState(fk.Player_Robot)
    room:setPlayerProperty(friend, "hp", 2)
    for _ = 1, 3 do
      local card = room:printCard("ziqiao__jink", Card.Heart, 5)
      friend:addToPile("ziqiao_quan", card.id, true, skill, player)
    end
    give(room, friend, "ziqiao__slash")

    room.logic:trigger(fk.TurnStart, friend, { who = friend })

    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 0)
  end)
end

function Testziqiao_robot_limited_trigger:testZongziControlsEnemyTurnWithControllerRelations()
  scenario(function(room, player, ally, enemy)
    local skill = "ziqiao__skill_am_weishujin028_2"
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__am_weishujin028", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    -- The controlled enemy is wei; its ally (seat 2) is also wei, so the
    -- target's own AI would not attack it, while the qun controller does.
    T.installDualGenerals(room, ally, {
      main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    T.installDualGenerals(room, enemy, {
      main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    room:setPlayerProperty(ally, "hp", 2)
    room:setPlayerProperty(enemy, "hp", 2)
    player.serverplayer:setState(fk.Player_Robot)
    for _ = 1, 3 do
      local card = room:printCard("ziqiao__jink", Card.Heart, 5)
      enemy:addToPile("ziqiao_quan", card.id, true, skill, player)
    end
    local slash = give(room, enemy, "ziqiao__slash")
    room.current, enemy.phase = enemy, Player.Play

    local reply
    local turn = GameEvent.Turn:create(TurnData:new(enemy, "game_rule", { Player.Play }))
    function turn:main()
      room.logic:trigger(fk.TurnStart, enemy, TurnData:new(enemy, "game_rule", { Player.Play }))
      reply = Request:new(enemy, "PlayCard"):getResult(enemy)
      if type(reply) == "table" then room:useCard(room:handleUseCardReply(enemy, reply)) end
    end
    turn:exec()

    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 1)
    lu.assertNotNil(reply)
    lu.assertEquals(type(reply), "table")
    lu.assertEquals(reply.card, slash.id)
    lu.assertEquals(reply.targets, { ally.id })
    lu.assertEquals(ally.hp, 1)
    lu.assertIs(enemy.serverplayer, enemy._splayer)
    lu.assertNil(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.limited_trigger").controlledBy(enemy))
  end)
end

local function checkTanpi(clientIsTarget)
  scenario(function(room)
    local client = room:getPlayerById(ClientInstance.client:getSelf():getId())
    local other = table.find(room.players, function(p) return p ~= client end)
    local player = clientIsTarget and other or client
    local enemy = clientIsTarget and client or other
    local skill = "ziqiao__skill_jin039_2"
    for _, actor in ipairs(room.players) do
      if actor ~= player then
        T.installDualGenerals(room, actor, {
          main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei",
        })
      end
    end
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__jin039", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    player.serverplayer:setState(fk.Player_Robot)
    local material = give(room, enemy, "ziqiao__jink")
    room.current = enemy
    enemy.phase = Player.Play
    local hpBefore = player.hp
    local turn = GameEvent.Turn:create(TurnData:new(enemy, "game_rule", {}))
    function turn:main()
      room:damage { from = enemy, to = player, damage = 1 }
      room.logic:trigger(fk.TurnEnd, enemy, TurnData:new(enemy, "game_rule", {}))
    end
    local received = {}
    local callbacks = ClientInstance.callbacks
    local original = callbacks.AskForUseActiveSkill
    callbacks.AskForUseActiveSkill = function(self, data)
      if data[1] == "virtual_viewas" and data[4].skillName == skill then
        local id = data[4].subcards[1]
        table.insert(received, id)
        -- Report a misrouted request in the assertion below, before the native
        -- handler tries to build a virtual card with an unknown material.
        if not Fk:getCardById(id) then return end
      end
      return (original or fk.client_callback.AskForUseActiveSkill)(self, data)
    end
    local completed, err = xpcall(function() turn:exec() end, debug.traceback)
    callbacks.AskForUseActiveSkill = original
    assert(completed, err)

    lu.assertEquals(received, clientIsTarget and { material.id } or {})
    if clientIsTarget then lu.assertNotNil(ClientInstance.printed_cards[material.id]) end
    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 1)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
    lu.assertTrue(player.hp < hpBefore)
  end)
end

function Testziqiao_robot_limited_trigger:testTanpiUsesTheFixedAreaAgainstEnemiesWithNoJinks()
  checkTanpi(false)
end

function Testziqiao_robot_limited_trigger:testTanpiOnlineTargetReceivesPrintedMaterial()
  checkTanpi(true)
end

function Testziqiao_robot_limited_trigger:testTanpiRetainsWhenTheAreaWouldHurtAllies()
  scenario(function(room, player, friend, enemy)
    local skill = "ziqiao__skill_jin039_2"
    for _, actor in ipairs(room.players) do
      T.installDualGenerals(room, actor, {
        main = "ziqiao_test__jin_1", deputy = "ziqiao_test__jin_2", kingdom = "jin",
      })
    end
    T.installDualGenerals(room, player, {
      main = "ziqiao_heg__jin039", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    player.serverplayer:setState(fk.Player_Robot)
    for _ = 1, 4 do give(room, friend, "ziqiao__jink") end
    local turn = GameEvent.Turn:create(TurnData:new(friend, "game_rule", {}))
    function turn:main()
      room:damage { from = enemy, to = player, damage = 1 }
      room.logic:trigger(fk.TurnEnd, friend, TurnData:new(friend, "game_rule", {}))
    end
    turn:exec()

    lu.assertEquals(player:usedSkillTimes(skill, Player.HistoryGame), 0)
  end)
end

return { name = "ziqiao_robot_limited_trigger" }
