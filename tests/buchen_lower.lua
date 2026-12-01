local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")
Testqiao_buchen_lower = {setup = support.initQiaoRoom, tearDown = support.clearRoom}

local function play(code, fn)
  local room = FkTest.room
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, {"wei","wei","shu","wu","han","jin","qun","qun"})
    local p, name = room.players[1], "qiao_heg__" .. code
    T.installDualGenerals(room, p, {main = name, deputy = "qiao_test__wei_2", kingdom = Fk.generals[name].kingdom})
    room.current, p.phase = p, Player.Play
    fn(room, p, room.players[2], room.players[3])
  end)
end

local function give(room, p, name, suit)
  local card = room:printCard("qiao__" .. name, suit or Card.Heart, 5)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

function Testqiao_buchen_lower:testZhangdingCountsTiedMaximaAndAddsThreeDraws()
  play("jinwei030", function(room, p, other)
    for i = 1, 3 do give(room, p, "slash") end
    T.installDualGenerals(room, room.players[4], {main = "qiao_test__wei_1", deputy = "qiao_test__wei_2", kingdom = "wei"})
    T.installDualGenerals(room, room.players[5], {main = "qiao_test__wei_1", deputy = "qiao_test__wei_2", kingdom = "wei"})
    p.hp, other.hp = 4, 4
    local before = p:getHandcardNum()
    p.phase = Player.Draw
    room.logic:trigger(fk.EventPhaseStart, p, {phase = Player.Draw})
    lu.assertEquals(p:getHandcardNum(), before - 2)
    local draw = {n = 2}
    room.logic:trigger(fk.DrawNCards, p, draw)
    lu.assertEquals(draw.n, 5)
  end)
end

function Testqiao_buchen_lower:testHefuOnlyTriggersForFirstAppliedAdaptation()
  play("hanjin058", function(room, p, other)
    local n, m = p:getHandcardNum(), other:getHandcardNum()
    for _, applied in ipairs({false, true, true}) do
      room.logic:trigger(fk.CardUseFinished, other, {
        from = other, card = Fk:cloneCard("qiao__slash"), tos = {p},
        extra_data = {qiao_adaptation_result = {triggered = applied}},
      })
    end
    lu.assertEquals(p:getHandcardNum(), n + 1)
    lu.assertEquals(other:getHandcardNum(), m + 1)
  end)
end

function Testqiao_buchen_lower:testXueluConsumesDiscardBeforeIncreasingSlashQuota()
  play("hanwei031", function(room, p)
    local s = "qiao__skill_hanwei031_1"
    local material = give(room, p, "slash")
    local previous = p:getHandcardNum()
    T.withSkillRequests(room, s, {askToDiscard = function()
      room:throwCard(material.id, s, p, p)
      return {material.id}
    end}, function()
      room.logic:trigger(fk.CardUseFinished, p, {from = p, tos = {}, card = Fk:cloneCard("qiao__duel")})
    end)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
    lu.assertEquals(p:getHandcardNum(), previous)
    lu.assertEquals(p:getMark("qiao_xuelu-turn"), 1)
    room:throwCard(p:getCardIds("he"), "test", p, p)
    room.logic:trigger(fk.CardUseFinished, p, {from = p, tos = {}, card = Fk:cloneCard("qiao__duel")})
    lu.assertEquals(p:getMark("qiao_xuelu-turn"), 1)
  end)
end

function Testqiao_buchen_lower:testZhongjuePreventsDamageAndResetsBothStates()
  play("shujin096", function(room, p, other)
    room:throwCard(p:getCardIds("he"), "test", p, p)
    local one = give(room, p, "jink")
    p:setChainState(true)
    p:turnOver()
    local hp = p.hp
    room:damage {from = other, to = p, damage = 1}
    lu.assertEquals(p.hp, hp)
    lu.assertEquals(room:getCardArea(one.id), Card.DiscardPile)
    lu.assertTrue(p.faceup)
    lu.assertFalse(p.chained)
  end)
end

function Testqiao_buchen_lower:testGongqingIgnoresZhongjueButPaysDiscard()
  play("wushu050", function(room, p, other)
    T.installDualGenerals(room, other, {main = "qiao_heg__shujin096", deputy = "qiao_test__wei_2", kingdom = "shu"})
    room:throwCard(other:getCardIds("he"), "test", other, other)
    local one = give(room, other, "slash")
    local hp = other.hp
    other:setChainState(true)
    room:damage {from = p, to = other, damage = 1}
    lu.assertEquals(other.hp, hp - 1)
    lu.assertEquals(room:getCardArea(one.id), Card.DiscardPile)
  end)
end

function Testqiao_buchen_lower:testLiuzhuanCanCollectOnlyTheDiscardedDiamond()
  play("shu086", function(room, p, other)
    local diamond = give(room, other, "slash", Card.Diamond)
    local heart = give(room, other, "jink")
    T.withSkillRequests(room, "qiao__skill_shu086_1", {askToCards = function(_, who, req)
      lu.assertIs(who, p)
      lu.assertEquals(req.expand_pile, {diamond.id})
      return {diamond.id}
    end}, function() room:throwCard({diamond.id, heart.id}, "test", other, other) end)
    lu.assertEquals(p:getPile("qiao_liuba_bi"), {diamond.id})
    lu.assertEquals(room:getCardArea(heart.id), Card.DiscardPile)
  end)
end

function Testqiao_buchen_lower:testPiananRespectsColorlessOriginalAndBansBothPlayers()
  play("qunhan030", function(room, p, other)
    local material = give(room, p, "slash")
    local attack = Fk:cloneCard("qiao__archery_attack")
    local original = CardEffectData:new {from = other, card = attack, tos = {p}, to = p}
    T.withSkillRequests(room, "qiao__skill_qunhan030_2", {askToCards = function() return {material.id} end}, function()
      local use = room:askToUseCard(p, {pattern = "jink", skill_name = "test", event_data = original, cancelable = true})
      lu.assertNotNil(use)
      lu.assertEquals(use.card.color, Card.Red)
      room:useCard(use)
    end)
    local red = give(room, other, "slash")
    lu.assertTrue(other:prohibitUse(red))
    lu.assertTrue(p:prohibitResponse(red))
  end)
end

function Testqiao_buchen_lower:testGuangaoSkipsUnmodifiedSlashAndOffersAllFinalTargets()
  play("weiwu080", function(room, p, other, third)
    local s = "qiao__skill_weiwu080_1"
    if p:getHandcardNum() % 2 ~= 0 then give(room, p, "slash") end
    local c = Fk:cloneCard("qiao__slash")
    local n = p:getHandcardNum()
    local single = UseCardData:new {from = p, tos = {other}, card = c}
    room.logic:trigger(fk.TargetSpecified, p, AimData:new {from = p, to = other, card = c, use = single, firstTarget = true})
    lu.assertEquals(p:getHandcardNum(), n)
    local use = UseCardData:new {from = p, tos = {other}, card = c}
    local extra
    T.withSkillRequests(room, s, {askToChoosePlayers = function(_, who, req)
      if req.max_num == 1 then extra = req.targets[1] return {extra} end
      return {other, extra}
    end}, function()
      room.logic:trigger(fk.AfterCardTargetDeclared, p, use)
      lu.assertNotNil(extra)
      room.logic:trigger(fk.TargetSpecified, p, AimData:new {from = p, to = other, card = c, use = use, firstTarget = true})
    end)
    lu.assertEquals(p:getHandcardNum(), n + 1)
    lu.assertTrue(table.contains(use.nullifiedTargets, other))
    lu.assertTrue(table.contains(use.nullifiedTargets, extra))
  end)
end

function Testqiao_buchen_lower:testHuhuReturnsUnspentCardsToHand()
  play("jinqun080", function(room, p)
    local s = "qiao__skill_jinqun080_2"
    local cards = p:getCardIds("he")
    lu.assertTrue(#cards > 0)
    T.withSkillRequests(room, s, {askToSkillInvoke = function() return true end}, function()
      room.logic:trigger(fk.EnterDying, p, {who = p})
    end)
    for _, id in ipairs(cards) do lu.assertEquals(room:getCardArea(id), Card.Void) end
    local spent = cards[1]
    room:moveCardTo(spent, Card.DiscardPile, nil, fk.ReasonUse, "test")
    room.logic:trigger(fk.TurnEnd, p, {})
    for i = 2, #cards do lu.assertTrue(table.contains(p:getCardIds("h"), cards[i])) end
    lu.assertEquals(room:getCardArea(spent), Card.DiscardPile)
  end)
end

local function checkXisheDoubleKill(acceptFirst)
  play("qun086", function(room, p, other, third)
    T.installDualGenerals(room, p, {main = "qiao_test__qun_1", deputy = "qiao_heg__qun086", kingdom = "qun"})
    local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
    room:setBanner("all_kingdoms", {"wei", "shu", "wu", "qun", "han", "jin"})
    room:setTag(Guest.key, nil)
    local name, sk = "qiao_heg__qun007", "qiao__skill_qun086_1"
    room.general_pile = {name, "qiao_heg__qun012"}
    local halberd, armor = give(room, p, "halberd"), give(room, p, "eight_diagram")
    room:moveCardTo({halberd.id, armor.id}, Card.PlayerEquip, p, fk.ReasonPut, "test")
    other.hp, third.hp = 1, 1
    room.current, other.phase = other, Player.Start
    local prompts = 0
    T.withSkillRequests(room, sk, {
      askToDiscard = function() return {armor.id} end,
      askToSkillInvoke = function()
        prompts = prompts + 1
        return acceptFirst or prompts == 2
      end,
      askToCustomDialog = function(_, who, req)
        lu.assertIs(who, p)
        lu.assertTrue(table.contains(req.component.prop.candidates, name))
        return {general = name}
      end,
    }, function()
      FkTest.setNextReplies(p, {FkTest.ReplyUseSkill("#qiao__halberd_active", {third})})
      room.logic:trigger(fk.EventPhaseStart, other, {phase = Player.Start})
    end)
    lu.assertTrue(other.dead and third.dead)
    lu.assertEquals(prompts, acceptFirst and 1 or 2)
    lu.assertEquals(p.deputyGeneral, "anjiang")
    lu.assertEquals(p:getMark("__heg_deputy"), name)
    lu.assertNil(cbor.decode(room:serialize(other).players[p.id].mark).__heg_deputy)
    lu.assertEquals(cbor.decode(room:serialize(p).players[p.id].mark).__heg_deputy, name)
    local printed = Fk.generals[name]:getSkillNameList()[1]
    lu.assertTrue(p:isFakeSkill(printed))
    p:revealGeneral(true)
    lu.assertEquals(p.deputyGeneral, name)
    lu.assertTrue(p:hasSkill(printed))
  end)
end

function Testqiao_buchen_lower:testXisheDoubleKillChangesDeputyPrivatelyOnlyOnce()
  checkXisheDoubleKill(true)
end

function Testqiao_buchen_lower:testXisheMayChangeOnSecondDeathAfterDecliningFirst()
  checkXisheDoubleKill(false)
end

function Testqiao_buchen_lower:testDuwuOrdersUnknownInRangeOnly()
  play("wu042", function(room, p, other, far)
    for _, to in ipairs(room:getOtherPlayers(p)) do room:setPlayerProperty(to, "kingdom", "wu") end
    local skill = Fk.skills["qiao__skill_wu042_2"]
    lu.assertFalse(skill:canUse(p))
    room:setPlayerProperty(far, "kingdom", "wei")
    lu.assertFalse(p:inMyAttackRange(far))
    room:setPlayerProperty(other, "kingdom", "unknown")
    lu.assertTrue(skill:canUse(p))
    local hp, asked = other.hp, {}
    T.withSkillRequests(room, "do_command", {askToChoice = function(_, who)
      table.insert(asked, who.id)
      return "Cancel"
    end}, function()
      local use = {from = p, tos = {}, cards = {}}
      room:useSkill(p, skill, function() skill:onUse(room, use) end, use)
    end)
    lu.assertEquals(asked, {other.id})
    lu.assertEquals(other.hp, hp - 1)
  end)
end

function Testqiao_buchen_lower:testZhongyiOffersSavageAssaultAfterSlashResponse()
  play("wuhan062", function(room, p, current)
    local assault, slash = give(room, current, "savage_assault"), give(room, p, "slash")
    local offers = {}
    T.withSkillRequests(room, "qiao__skill_wuhan062_1", {
      askToSkillInvoke = function() return true end,
      askToUseVirtualCard = function(_, who, params)
        lu.assertIs(who, p)
        table.insert(offers, params.name)
      end,
    }, function()
      T.withSkillRequests(room, "slash", {askToResponse = function(r, who, params, original)
        if who == p then FkTest.setNextReplies(p, {{card = slash.id}}) end
        return original(r, who, params)
      end}, function()
        FkTest.setNextReplies(current, {{card = assault.id, targets = {}}, ""})
        GameEvent.Turn:create(TurnData:new(current, "game_rule", {Player.Play, Player.Finish})):exec()
      end)
      GameEvent.Turn:create(TurnData:new(current, "game_rule", {Player.Finish})):exec()
    end)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
    lu.assertEquals(offers, {{"qiao__savage_assault"}})
  end)
end

function Testqiao_buchen_lower:testZhongyiRecoversOnlyOncePerConvertedDamagingUse()
  play("wuhan062", function(room, p, a, b)
    p.hp = 1
    local card = Fk:cloneCard("qiao__archery_attack")
    card.skillName = "qiao__skill_wuhan062_1"
    local use = {from = p, tos = {a,b}, card = card}
    room.logic:trigger(fk.CardUseFinished, p, use)
    lu.assertEquals(p.hp, 1)
    use.damageDealt = {[a] = 2, [b] = 1}
    room.logic:trigger(fk.CardUseFinished, p, use)
    lu.assertEquals(p.hp, 2)
  end)
end

function Testqiao_buchen_lower:testJuyiCancelsOnlyTheOneHpTarget()
  play("shuhan077", function(room, p, a, b)
    local s = "qiao__skill_shuhan077_1"
    a.hp, b.hp = 1, 3
    local card = Fk:cloneCard("qiao__savage_assault")
    local hp = p.hp
    local use = UseCardData:new {from = b, tos = {a, p}, subTos = {{}, {}}, card = card}
    local data = AimData:new {from = b, to = a, use = use, card = card, tos = AimData:initAimGroup(use.tos)}
    T.withSkillRequests(room, s, {askToSkillInvoke = function() return true end, askToUseCard = function() return nil end}, function()
      room.logic:trigger(fk.TargetConfirming, a, data)
    end)
    lu.assertEquals(#use.tos, 1)
    lu.assertIs(use.tos[1], p)
    lu.assertEquals(p.hp, hp - 1)
  end)
end

function Testqiao_buchen_lower:testFenaoLimitsOnlyTheRevealedBatchUntilOwnersTurnEnds()
  play("shuqun072", function(room, p, other)
    room:throwCard(p:getCardIds("h"), "test", p, p)
    local old = give(room, p, "slash")
    local s = "qiao__skill_shuqun072_1"
    T.withSkillRequests(room, s, {askToSkillInvoke = function() return true end}, function()
      room:damage {from = other, to = p, damage = 1}
    end)
    local fresh = give(room, p, "slash")
    lu.assertTrue(p:prohibitUse(old))
    lu.assertFalse(p:prohibitUse(fresh))
    room.logic:trigger(fk.TurnEnd, other, {})
    lu.assertTrue(p:prohibitUse(old))
    room.logic:trigger(fk.TurnEnd, p, {})
    lu.assertFalse(p:prohibitUse(old))
  end)
end

function Testqiao_buchen_lower:testHuomaiCancelsSlashAndRemovesOneDisasterPerRecovery()
  play("jin027", function(room, p, a)
    local card = give(room, p, "jink")
    local hp = p.hp
    local s = "qiao__skill_jin027_2"
    T.withSkillRequests(room, s, {askToCards = function() return {card.id} end}, function()
      room:useCard {from = a, tos = {p}, card = Fk:cloneCard("qiao__slash"), extraUse = true}
      lu.assertEquals(p.hp, hp)
      lu.assertEquals(p:getPile("qiao_yang_huo"), {card.id})
      room:loseHp(p, 1, "test")
      room:recover {who = p, num = 1, recoverBy = a, skillName = "test"}
      lu.assertEquals(p:getPile("qiao_yang_huo"), {})
      lu.assertEquals(room:getCardArea(card.id), Card.DiscardPile)
    end)
  end)
end

return {name = "qiao_buchen_lower"}
