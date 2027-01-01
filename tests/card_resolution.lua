local support = __dofile("../../../tests/support/hegemony.lua")
Testziqiao_card_resolution = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

-- Observe the real use pipeline; grant repetition at CardUsing, as a skill would.
local function probe(room, name, cardName, repeats)
  local counts, effects, uses = {}, {}, {}
  local skel = fk.CreateSkill { name = "#ziqiao_resolution_probe_" .. name }
  for _, event in ipairs({ fk.AfterCardUseDeclared, fk.CardUsing,
    fk.TargetSpecifying, fk.TargetConfirming, fk.TargetSpecified, fk.TargetConfirmed,
    fk.PreCardEffect, fk.CardEffecting, fk.CardUseFinished }) do
    skel:addEffect(event, {
      global = true,
      can_refresh = function(self, ev, target, player, data)
        return target == player and data.card and data.card.name == cardName
      end,
      on_refresh = function(self, ev, target, player, data)
        counts[event] = (counts[event] or 0) + 1
        if event == fk.CardUsing then
          data.additionalEffect = (data.additionalEffect or 0) + repeats
          table.insert(uses, data)
        elseif event == fk.PreCardEffect then
          table.insert(effects, { to = data.to, hp = data.to and data.to.hp,
            recover = (data.extra_data or {}).analepticRecover, use = data.use })
        end
      end,
    })
  end
  FkTest.runInRoom(function() room:addSkill(skel:createSkill()) end)
  return counts, effects, uses
end

local function assertSingleUse(counts, targets, effects)
  lu.assertEquals(counts[fk.AfterCardUseDeclared], 1)
  lu.assertEquals(counts[fk.CardUsing], 1)
  lu.assertEquals(counts[fk.CardUseFinished], 1)
  for _, event in ipairs({ fk.TargetSpecifying, fk.TargetConfirming,
    fk.TargetSpecified, fk.TargetConfirmed }) do
    lu.assertEquals(counts[event], targets)
  end
  lu.assertEquals(counts[fk.PreCardEffect], effects)
  lu.assertEquals(counts[fk.CardEffecting], effects)
end

function Testziqiao_card_resolution:testDyingAnalepticKeepsRecoveryAfterLeavingDying()
  local room, p = FkTest.room, FkTest.room.players[1]
  local c = Fk:cloneCard("ziqiao__analeptic")
  local counts, effects, uses = probe(room, "dying", c.name, 1)
  FkTest.runInRoom(function()
    local physical = room:printCard(c.name)
    room:obtainCard(p, physical)
    p.hp = 1
    FkTest.setNextReplies(p, { { card = physical.id } })
    room:loseHp(p, 1)
  end)
  lu.assertFalse(p.dead)
  lu.assertEquals(p.hp, 2)
  lu.assertEquals(p.drank, 0)
  lu.assertEquals(p:usedCardTimes("analeptic", Player.HistoryTurn), 0)
  assertSingleUse(counts, 1, 2)
  lu.assertEquals(effects[1].hp, 0)
  lu.assertEquals(effects[2].hp, 1)
  for _, effect in ipairs(effects) do
    lu.assertTrue(effect.recover)
    lu.assertIs(effect.use, uses[1])
  end
end

function Testziqiao_card_resolution:testNormalAnalepticRepeatsSameUse()
  local room, p = FkTest.room, FkTest.room.players[1]
  local c = Fk:cloneCard("ziqiao__analeptic")
  local counts = probe(room, "drank", c.name, 2)
  FkTest.runInRoom(function()
    p.hp = p.maxHp - 1
    room:useCard { from = p, card = c }
  end)
  lu.assertEquals(p.hp, p.maxHp - 1)
  lu.assertEquals(p.drank, 3)
  lu.assertEquals(p:usedCardTimes("analeptic", Player.HistoryTurn), 1)
  assertSingleUse(counts, 1, 3)
end

function Testziqiao_card_resolution:testRepeatVisitsAllTargetsWithoutRepeatingAimEvents()
  local room = FkTest.room
  local p, a, b = room.players[1], room.players[2], room.players[3]
  local counts, effects, uses = probe(room, "targets", "ziqiao__slash", 1)
  local ahp, bhp = a.hp, b.hp
  FkTest.runInRoom(function()
    FkTest.setNextReplies(a, { "", "" })
    FkTest.setNextReplies(b, { "", "" })
    local card = room:printCard("ziqiao__slash")
    room:obtainCard(p, card)
    support.playCard(room, p, card, { a, b })
  end)
  assertSingleUse(counts, 2, 4)
  lu.assertEquals(a.hp, ahp - 2)
  lu.assertEquals(b.hp, bhp - 2)
  lu.assertEquals(p:usedCardTimes("slash", Player.HistoryTurn), 1)
  lu.assertEquals({ effects[1].to.id, effects[2].to.id, effects[3].to.id, effects[4].to.id },
    { a.id, b.id, a.id, b.id })
  for _, effect in ipairs(effects) do lu.assertIs(effect.use, uses[1]) end
end

local function assertBurningCampsContinuesAfterUserDies(prepareDeath)
  local room = FkTest.room
  local from, first, second = table.unpack(room.players, 1, 3)
  local fixture = __dofile("../../../tests/support/skill_test.lua")
  local counts, effects = probe(room, "burning_camps", "ziqiao__burning_camps", 0)
  local secondDamage
  FkTest.runInRoom(function()
    fixture.installBlankGenerals(room, { "wu", "wei", "wei", "shu", "wu", "qun", "qun", "wei" })
    for _, player in ipairs(room.players) do
      room:throwCard(player:getCardIds("h"), "test", player, player)
    end
    from.hp, first.hp, second.hp = 1, 3, 3
    prepareDeath(room, from, first)
    local card = room:printCard("ziqiao__burning_camps")
    room:obtainCard(from, card)
    room:setCurrent(from)
    FkTest.setNextReplies(from, { FkTest.ReplyCard(card, {}) })
    GameEvent.Turn:create(TurnData:new(from, "game_rule", { Player.Play })):exec()
    local damage = room.logic:getActualDamageEvents(1, function(event)
      return event.data.to == second and event.data.card == card
    end, Player.HistoryGame)
    secondDamage = damage[1] and damage[1].data
  end)
  lu.assertTrue(from.dead)
  lu.assertEquals(first.hp, 2)
  lu.assertEquals(second.hp, 2)
  assertSingleUse(counts, 2, 2)
  lu.assertIs(effects[1].to, first)
  lu.assertIs(effects[2].to, second)
  lu.assertNotNil(secondDamage)
  lu.assertNil(secondDamage.from)
  lu.assertEquals(secondDamage.damageType, fk.FireDamage)
end

function Testziqiao_card_resolution:testBurningCampsContinuesAfterChainKillsUser()
  assertBurningCampsContinuesAfterUserDies(function(room, from, first)
    from:setChainState(true)
    first:setChainState(true)
  end)
end

function Testziqiao_card_resolution:testBurningCampsContinuesAfterGanglieKillsUser()
  assertBurningCampsContinuesAfterUserDies(function(room, from, first)
    room:handleAddLoseSkills(first, "ziqiao__skill_wei003_1", nil, false, true)
    local judgement = room:printCard("ziqiao__slash", Card.Heart, 2)
    room:moveCardTo(judgement, Card.DrawPile, nil, fk.ReasonJustMove)
    FkTest.setNextReplies(first, { "1" })
  end)
end

-- Repeating a cancellation cannot cancel the same responding card any further.
function Testziqiao_card_resolution:testToCardCancellationRemainsSingleEffect()
  local room, p = FkTest.room, FkTest.room.players[1]
  local c = Fk:cloneCard("ziqiao__jink")
  local counts, effects, uses = probe(room, "tocard", c.name, 1)
  FkTest.runInRoom(function()
    room:useCard { from = p, card = c, toCard = Fk:cloneCard("ziqiao__slash") }
  end)
  lu.assertEquals(counts[fk.CardUsing], 1)
  lu.assertEquals(counts[fk.CardUseFinished], 1)
  lu.assertEquals(#effects, 1)
  lu.assertEquals(uses[1].additionalEffect, 1)
end

function Testziqiao_card_resolution:testFireAttackShowsOnlyHandCardAndKeepsDiscardOptional()
  local room = FkTest.room
  local from, to = room.players[1], room.players[2]
  local showRequests, discardRequests, shown = 0, 0
  local client_room = __dofile("../../../tests/support/client_room.lua")
  FkTest.runInRoom(function()
    for _, who in ipairs({ from, to }) do room:throwCard(who:getCardIds("h"), "test", who, who) end
    local only = room:printCard("ziqiao__jink", Card.Heart, 2)
    room:obtainCard(to, only)
    local matching = room:printCard("ziqiao__jink", Card.Heart, 3)
    room:obtainCard(from, matching)
    local ask, show = room.askToUseActiveSkill, room.showCards
    function room:askToUseActiveSkill(player, params)
      if params.skill_name == "choose_cards_skill" and params.extra_data.skillName == "fire_attack_skill" then
        showRequests = showRequests + 1
      elseif params.skill_name == "discard_skill" and params.extra_data.skillName == "fire_attack_skill" then
        discardRequests = discardRequests + 1
        lu.assertTrue(params.cancelable)
        client_room.confirmSelection(room, player, params, { matching.id }, {}, function(handler)
          lu.assertEquals(handler.pendings, { matching.id })
          lu.assertTrue(handler.scene:getAllItems("Button").OK.enabled)
        end)
        FkTest.setNextReplies(player, { "__cancel" })
      end
      return ask(self, player, params)
    end
    function room:showCards(ids, player, ...)
      if player == to then shown = Card:getIdList(ids)[1] end
      return show(self, ids, player, ...)
    end
    local hp = to.hp
    room:useCard { from = from, tos = { to }, card = Fk:cloneCard("ziqiao__fire_attack") }
    lu.assertEquals(shown, only.id)
    lu.assertEquals(to.hp, hp)
    lu.assertEquals(showRequests, 0)
    lu.assertEquals(discardRequests, 1)
  end)
end

return { name = "ziqiao_card_resolution" }
