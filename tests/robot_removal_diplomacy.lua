-- Keep loss and gain available separately for followups, but weight the
-- combined payoff by the target's attitude exactly once.
local support = __dofile("../../../tests/support/hegemony.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"

Testziqiao_robot_removal_diplomacy = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function scenario(fn)
  local ok, err
  FkTest.runInRoom(function()
    local room = FkTest.room
    local player, enemy, ally = table.unpack(room.players)
    for _, actor in ipairs(room.players) do actor.ai.personalityAxes = nil end
    skillTest.installBlankGenerals(room, { "wei", "shu", "wei", "wu", "wu", "qun", "han", "jin" })
    room:setPlayerProperty(player, "phase", Player.Play)
    room.current = player
    local hand = player:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", player, player) end
    ok, err = xpcall(fn, debug.traceback, room, player, enemy, ally)
  end)
  assert(ok, err or "Removal diplomacy scenario did not reach its assertions")
end

local function give(room, player, name, number, suit)
  local card = room:printCard(name, suit or Card.Heart, number or 5)
  room:obtainCard(player, card, true)
  return card
end

-- Public factions drive both enemy detection and the diplomacy snapshot. All
-- unassigned seats stay unknown so they add no group strength.
local function setKingdoms(room, player, assignments)
  for _, other in ipairs(room.players) do
    if other ~= player then room:setPlayerProperty(other, "kingdom", "unknown") end
  end
  room:setPlayerProperty(player, "kingdom", "qun")
  for other, kingdom in pairs(assignments) do room:setPlayerProperty(other, "kingdom", kingdom) end
end

local function clearCards(room)
  for _, actor in ipairs(room.players) do actor:throwAllCards("hej") end
end

local function removalCards()
  return Fk:cloneCard("ziqiao__snatch"), Fk:cloneCard("ziqiao__dismantlement")
end

function Testziqiao_robot_removal_diplomacy:testEffectScoreWeightsTheWholeEquipmentPayoffOnce()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    clearCards(room)
    local rival = room.players[3]
    setKingdoms(room, player, { [enemy] = "wei", [rival] = "shu" })
    room:setPlayerProperty(enemy, "hp", 4)
    room:setPlayerProperty(enemy, "shield", 0)
    room:setPlayerProperty(rival, "hp", 4)
    room:setPlayerProperty(rival, "shield", 0)
    local weapon = room:printCard("ziqiao__blade", Card.Spade, 5)
    room:moveCardTo(weapon, Card.PlayerEquip, enemy, fk.ReasonPut)
    local snatch, dismantle = removalCards()
    local ai = player.ai

    local loss = Removal.effectValue(ai, dismantle, enemy)
    local gain = Cost.gainValue(ai, player, Fk:getCardById(weapon.id))
    lu.assertAlmostEquals(Removal.effectValue(ai, snatch, enemy), loss + gain, 1e-6)
    lu.assertAlmostEquals(Removal.effectScore(ai, dismantle, enemy), ai:hostileScore(enemy, loss), 1e-6)
    lu.assertAlmostEquals(Removal.effectScore(ai, snatch, enemy), ai:hostileScore(enemy, loss + gain), 1e-6)
    lu.assertTrue(Removal.effectScore(ai, snatch, enemy) > Removal.effectScore(ai, dismantle, enemy))
  end)
end

function Testziqiao_robot_removal_diplomacy:testLootAndEffectScoreShareTheValuedCardChoice()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    clearCards(room)
    local rival = room.players[3]
    setKingdoms(room, player, { [enemy] = "wei", [rival] = "shu" })
    for _, actor in ipairs({ enemy, rival }) do
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
    end
    local armor = room:printCard("ziqiao__eight_diagram", Card.Club, 2)
    room:moveCardTo(armor, Card.PlayerEquip, enemy, fk.ReasonPut)
    local seal = room:printCard("ziqiao__jade_seal", Card.Heart, 2)
    room:moveCardTo(seal, Card.PlayerEquip, enemy, fk.ReasonPut)
    room:moveCardTo(room:printCard("ziqiao__eight_diagram", Card.Heart, 3), Card.PlayerEquip, player, fk.ReasonPut)
    local ai = player.ai
    local snatch = Fk:cloneCard("ziqiao__snatch")

    -- Armor: loss 7 + own gain 1 = 8. Treasure: loss 3.5 + own gain 3.5 = 7.
    -- Attitude is the same for either card on the same target.
    lu.assertAlmostEquals(Removal.effectValue(ai, snatch, enemy), 8, 1e-6)
    lu.assertEquals(Removal.loot(ai, enemy, "hej"), armor.id)
    lu.assertAlmostEquals(Removal.effectScore(ai, snatch, enemy), ai:hostileScore(enemy, 8), 1e-6)

    local pair, _, outcome = Removal.lootPair(ai, enemy, "he")
    lu.assertEquals(#pair, 2)
    lu.assertTrue(outcome.loss > 0 and outcome.gain > 0)
  end)
end

function Testziqiao_robot_removal_diplomacy:testCardsScoreTargetUsesEffectScore()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    clearCards(room)
    local rival = room.players[3]
    setKingdoms(room, player, { [enemy] = "wei", [rival] = "shu" })
    for _, actor in ipairs({ enemy, rival }) do
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
    end
    room:moveCardTo(room:printCard("ziqiao__blade", Card.Spade, 5), Card.PlayerEquip, enemy, fk.ReasonPut)
    local snatch = Fk:cloneCard("ziqiao__snatch")
    local ai = player.ai
    lu.assertAlmostEquals(Cards.scoreTarget(ai, snatch, enemy), Removal.effectScore(ai, snatch, enemy), 1e-6)
  end)
end

function Testziqiao_robot_removal_diplomacy:testChasingNearCountsGainOnlyAtDistanceOne()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    clearCards(room)
    local far = room.players[3]
    setKingdoms(room, player, { [enemy] = "wei", [far] = "wei" })
    for _, actor in ipairs({ enemy, far }) do
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
      room:moveCardTo(room:printCard("ziqiao__blade", Card.Spade, 5), Card.PlayerEquip, actor, fk.ReasonPut)
    end
    local chasing = Fk:cloneCard("ziqiao__chasing_near")
    local _, dismantle = removalCards()
    local ai = player.ai
    lu.assertAlmostEquals(
      Removal.effectValue(ai, chasing, enemy) - Removal.effectValue(ai, dismantle, enemy),
      Cost.gainValue(ai, player, Fk:cloneCard("ziqiao__blade")), 1e-6)
    lu.assertAlmostEquals(Removal.effectValue(ai, chasing, far), Removal.effectValue(ai, dismantle, far), 1e-6)
  end)
end

function Testziqiao_robot_removal_diplomacy:testEffectScoreAndHandPressureIncludeOwnGainBeforeWeighting()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    clearCards(room)
    local rival = room.players[3]
    setKingdoms(room, player, { [enemy] = "wei", [rival] = "shu" })
    for _, actor in ipairs({ enemy, rival }) do
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
    end
    give(room, enemy, "ziqiao__jink")
    local snatch, dismantle = removalCards()
    local ai = player.ai

    local loss = Removal.effectValue(ai, dismantle, enemy)
    local gain = Income.drawValue(ai, player, 1)
    lu.assertAlmostEquals(Removal.effectValue(ai, snatch, enemy), loss + gain, 1e-6)
    lu.assertAlmostEquals(Removal.effectScore(ai, snatch, enemy), ai:hostileScore(enemy, loss + gain), 1e-6)

    local handLoss = Removal.handLoss(ai, enemy)
    local ownGain = Income.unknown(ai, player)
    lu.assertAlmostEquals(Removal.handPressure(ai, enemy), ai:hostileScore(enemy, handLoss + ownGain), 1e-6)
  end)
end

function Testziqiao_robot_removal_diplomacy:testEffectScoreKeepsFriendlyJudgeRemovalOnTheSameSide()
  scenario(function(room, player, _, ally)
    player.serverplayer:setState(fk.Player_Robot)
    clearCards(room)
    setKingdoms(room, player, { [ally] = "qun" })
    local indulgence = give(room, ally, "ziqiao__indulgence")
    room:moveCardTo(indulgence, Card.PlayerJudge, ally, fk.ReasonPut)
    local _, dismantle = removalCards()
    local ai = player.ai
    lu.assertTrue(ai:isFriend(ally))
    lu.assertAlmostEquals(Removal.effectScore(ai, dismantle, ally), Removal.effectValue(ai, dismantle, ally), 1e-6)
    lu.assertTrue(Removal.effectScore(ai, dismantle, ally) > 0)
  end)
end

function Testziqiao_robot_removal_diplomacy:testPlayCardSnatchAndDismantlementFavorTheMoreHostileTarget()
  scenario(function(room, player, enemy)
    player.serverplayer:setState(fk.Player_Robot)
    clearCards(room)
    local ally = room.players[3]
    local shuTarget = room.players[8]
    setKingdoms(room, player, {
      [enemy] = "wei", [ally] = "qun", [shuTarget] = "shu",
    })
    for _, actor in ipairs({ player, enemy, ally, shuTarget }) do
      room:setPlayerProperty(actor, "hp", 4)
      room:setPlayerProperty(actor, "shield", 0)
    end
    -- Wei has slightly more public strength. Its armor costs it more to lose,
    -- while Shu's weapon fills the actor's empty slot.
    room:setPlayerProperty(enemy, "shield", 1)
    room:moveCardTo(room:printCard("ziqiao__eight_diagram", Card.Club, 2), Card.PlayerEquip, enemy, fk.ReasonPut)
    room:moveCardTo(room:printCard("ziqiao__blade", Card.Spade, 5), Card.PlayerEquip, shuTarget, fk.ReasonPut)
    -- Fill the robot's armor slot but leave its weapon slot free.
    room:moveCardTo(room:printCard("ziqiao__eight_diagram", Card.Heart, 2), Card.PlayerEquip, player, fk.ReasonPut)

    local ai = player.ai
    local snatch, dismantle = removalCards()
    lu.assertTrue(ai:attitude(enemy) < ai:attitude(shuTarget))
    lu.assertTrue(Removal.effectScore(ai, snatch, shuTarget) < Removal.effectScore(ai, snatch, enemy),
      string.format("snatch shu=%.2f wei=%.2f", Removal.effectScore(ai, snatch, shuTarget), Removal.effectScore(ai, snatch, enemy)))
    lu.assertTrue(Removal.effectScore(ai, dismantle, enemy) > Removal.effectScore(ai, dismantle, shuTarget))

    local physical = give(room, player, "ziqiao__snatch")
    local action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, physical.id)
    lu.assertEquals(action.targets, { enemy.id })
    room:throwCard(physical, "test", player, player)

    local removal = give(room, player, "ziqiao__dismantlement")
    action = Request:new(player, "PlayCard"):getResult(player)
    lu.assertEquals(action.card, removal.id)
    lu.assertEquals(action.targets, { enemy.id })
  end)
end

function Testziqiao_robot_removal_diplomacy:testQiaobianSelectsVisibleHandCard()
  scenario(function(room, player, enemy)
    clearCards(room)
    local second = room.players[4]
    setKingdoms(room, player, { [enemy] = "shu", [second] = "shu" })
    player.serverplayer:setState(fk.Player_Robot)
    room:handleAddLoseSkills(player, "ziqiao__skill_wei009_1", nil, false, true)
    give(room, player, "ziqiao__jink")
    local peach = give(room, enemy, "ziqiao__peach")
    local slash = give(room, enemy, "ziqiao__slash")
    give(room, second, "ziqiao__jink")
    give(room, second, "ziqiao__slash")
    -- 第一名角色的手牌可见，第二名角色的手牌均不可见。
    local visibility = room.status_skills[VisibilitySkill] or {}
    room.status_skills[VisibilitySkill] = visibility
    table.insert(visibility, {
      moveVisible = function() end,
      cardVisible = function(_, viewer, card)
        if viewer == player and (card.id == peach.id or card.id == slash.id) then return true end
      end,
    })
    local replies = {}
    local choose = player.ai.handleAskForCardChosen
    function player.ai:handleAskForCardChosen(data)
      local reply = choose(self, data)
      if data[2] == "h" then replies[data[1].id] = reply end
      return reply
    end
    local phase = PhaseData:new { who = player, phase = Player.Draw, reason = "game_rule" }
    room.logic:trigger(fk.EventPhaseChanging, player, phase)
    player.ai.handleAskForCardChosen = choose
    table.remove(visibility)
    lu.assertTrue(phase.skipped)
    lu.assertEquals(replies[enemy.id], peach.id)
    lu.assertEquals(replies[second.id], -1)
    lu.assertEquals(room:getCardOwner(peach.id).id, player.id)
    lu.assertEquals(room:getCardOwner(slash.id).id, enemy.id)
    lu.assertEquals(second:getHandcardNum(), 1)
  end)
end

return { name = "ziqiao_robot_removal_diplomacy" }
