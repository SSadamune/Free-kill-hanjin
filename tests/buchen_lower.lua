local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")
Testziqiao_buchen_lower = {setup = support.initZiqiaoRoom, tearDown = support.clearRoom}

local function play(code, fn)
  local room = FkTest.room
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, {"wei","wei","shu","wu","han","jin","qun","qun"})
    local p, name = room.players[1], "ziqiao_heg__" .. code
    T.installDualGenerals(room, p, {main = name, deputy = "ziqiao_test__wei_2", kingdom = Fk.generals[name].kingdom})
    room.current, p.phase = p, Player.Play
    fn(room, p, room.players[2], room.players[3])
  end)
end

local function give(room, p, name, suit)
  local card = room:printCard("ziqiao__" .. name, suit or Card.Heart, 5)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

function Testziqiao_buchen_lower:testBingjieExplainsEachCommandAndTurnProgress()
  play("han086", function(room, p)
    local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local function current()
      return table.find(status.forPlayer(p), function(entry) return entry.id == "ziqiao_bingjie_command" end)
    end
    for i = 1, 6 do
      local key = "command" .. i
      room:setPlayerMark(p, "ziqiao_bingjie_command", key)
      local state = current()
      lu.assertEquals(state.value, Fk:translate(key))
      lu.assertNotEquals(Fk:translate(":" .. key), ":" .. key)
      lu.assertStrContains(state.description, Fk:translate(":" .. key))
      lu.assertStrContains(state.description, "尚未触发")
    end
    room:setPlayerMark(p, "ziqiao_bingjie_checked-turn", 1)
    lu.assertStrContains(current().description, "本回合已触发")
    room:setPlayerMark(p, "ziqiao_bingjie_command", 0)
    lu.assertNil(current())
    for _, key in ipairs({"command4", "command5"}) do
      local mark = "@@" .. key .. "_effect-turn"
      room:setPlayerMark(p, mark, 1)
      local effect = table.find(status.forPlayer(p), function(entry) return entry.id == mark end)
      lu.assertStrContains(effect.description, Fk:translate(":" .. key))
    end
  end)
end

function Testziqiao_buchen_lower:testZhuanxingChecksActualSlashMaterialAndSupply()
  play("wu122", function(room, p, other)
    local name = "ziqiao__skill_wu122_1"
    local effect = table.find(Fk.skills[name]:getSkeleton().effects, function(e) return e.event == fk.EventPhaseStart end)
    T.installDualGenerals(room, other, {main = "ziqiao_test__wu_1", deputy = "ziqiao_test__wu_2", kingdom = "wu"})
    p:throwAllCards("he")
    local red = give(room, p, "jink")
    local phase = {phase = Player.Start}
    local function checkDisabled(target)
      room.current, target.phase = target, Player.Start
      local asked, before = 0, p:usedSkillTimes(name, Player.HistoryGame)
      T.withSkillRequests(room, name, {
        askToOptions = function(_, _, req)
          asked = asked + 1
          lu.assertEquals(req.options, {})
          lu.assertEquals(req.all_options, {"ziqiao_zhuanxing_slash", "ziqiao_zhuanxing_supply"})
          lu.assertTrue(req.cancelable)
          return {"ziqiao_zhuanxing_slash"}
        end,
        askToCards = function() error("不可选的专行选项不能继续索取素材") end,
      }, function() room.logic:trigger(fk.EventPhaseStart, target, phase) end)
      lu.assertEquals(asked, 1)
      lu.assertEquals(p:usedSkillTimes(name, Player.HistoryGame), before)
    end
    checkDisabled(p)
    local original = p.prohibitUse
    p.prohibitUse = function(self, card)
      return card.trueName == "slash" and table.contains(card.subcards, red.id) or original(self, card)
    end
    checkDisabled(other)
    p.prohibitUse = original
    lu.assertTrue(effect:triggerable(nil, other, p, phase))
    room.current, other.phase = other, Player.Start
    local victim, hp = room.players[3], room.players[3].hp
    T.withSkillRequests(room, name, {
      askToOptions = function(_, _, req)
        lu.assertEquals(req.options, {"ziqiao_zhuanxing_slash"})
        return req.options
      end,
      askToCards = function() return {red.id} end,
      askToChoosePlayers = function() return {victim} end,
    }, function() room.logic:trigger(fk.EventPhaseStart, other, phase) end)
    lu.assertEquals(room:getCardArea(red.id), Card.DiscardPile)
    lu.assertEquals(victim.hp, hp - 1)
    local black = give(room, p, "jink", Card.Spade)
    room.current, p.phase = p, Player.Start
    T.withSkillRequests(room, name, {
      askToOptions = function(_, _, req)
        lu.assertEquals(req.options, {"ziqiao_zhuanxing_supply"})
        return req.options
      end,
      askToCards = function() return {black.id} end,
    }, function() room.logic:trigger(fk.EventPhaseStart, p, phase) end)
    lu.assertEquals(room:getCardArea(black.id), Card.PlayerJudge)
    checkDisabled(p)
  end)
end

function Testziqiao_buchen_lower:testZhangdingNoDiscardKeepsDrawBonus()
  play("jinwei030", function(room, p)
    p:throwAllCards("he")
    p.hp, p.phase = 5, Player.Draw
    room.logic:trigger(fk.EventPhaseStart, p, {phase = Player.Draw})
    lu.assertEquals(p:usedSkillTimes("ziqiao__skill_jinwei030_1", Player.HistoryGame), 0)
    local draw = {n = 2}
    room.logic:trigger(fk.DrawNCards, p, draw)
    lu.assertEquals(draw.n, 5)
  end)
end

function Testziqiao_buchen_lower:testZhangdingCountsTiedMaximaAndAddsThreeDraws()
  play("jinwei030", function(room, p, other)
    for i = 1, 3 do give(room, p, "slash") end
    T.installDualGenerals(room, room.players[4], {main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei"})
    T.installDualGenerals(room, room.players[5], {main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei"})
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

function Testziqiao_buchen_lower:testHefuOnlyTriggersForFirstAppliedAdaptation()
  play("hanjin058", function(room, p, other)
    local n, m = p:getHandcardNum(), other:getHandcardNum()
    for _, applied in ipairs({false, true, true}) do
      room.logic:trigger(fk.CardUseFinished, other, {
        from = other, card = Fk:cloneCard("ziqiao__slash"), tos = {p},
        extra_data = {ziqiao_adaptation_result = {triggered = applied}},
      })
    end
    lu.assertEquals(p:getHandcardNum(), n + 1)
    lu.assertEquals(other:getHandcardNum(), m + 1)
  end)
end

function Testziqiao_buchen_lower:testYongyiSkipsSoldierAndHidesRemainingGeneral()
  play("hanjin058", function(room, p, other)
    other.general = "blank_shibing"
    room:setPlayerMark(other, "__heg_general", "blank_shibing")
    local deputy = other.deputyGeneral
    T.withSkillRequests(room, "ziqiao__skill_hanjin058_2", {
      askToChoosePlayers = function(_, who, params)
        lu.assertTrue(table.contains(params.targets, other))
        return { other }
      end,
    }, function()
      room:damage { from = other, to = p, damage = 1 }
    end)
    lu.assertEquals(other.general, "blank_shibing", "士兵牌不能被暗置")
    lu.assertEquals(other.deputyGeneral, "anjiang", "应改选可暗置的副将")
    lu.assertNotEquals(deputy, "anjiang")
  end)
end

function Testziqiao_buchen_lower:testYongyiOnlyUnhideableGeneralsForceLoseHp()
  play("hanjin058", function(room, p, other)
    other.general = "ziqiao_heg__em_shu001"
    other.deputyGeneral = "anjiang"
    room:setPlayerMark(other, "__heg_general", "ziqiao_heg__em_shu001")
    room:setPlayerMark(other, "__heg_deputy", "")
    local hp = other.hp
    T.withSkillRequests(room, "ziqiao__skill_hanjin058_2", {
      askToChoosePlayers = function(_, who, params)
        lu.assertTrue(table.contains(params.targets, other))
        return { other }
      end,
      askToChoice = function()
        error("没有可暗置的武将牌时不应询问暗置")
      end,
    }, function()
      room:damage { from = other, to = p, damage = 1 }
    end)
    lu.assertEquals(other.hp, hp - 1, "单亮君主只能失去1点体力")
  end)
end

function Testziqiao_buchen_lower:testXueluConsumesDiscardBeforeIncreasingSlashQuota()
  play("hanwei031", function(room, p)
    local s = "ziqiao__skill_hanwei031_1"
    local material = give(room, p, "slash")
    local previous = p:getHandcardNum()
    T.withSkillRequests(room, s, {askToDiscard = function()
      room:throwCard(material.id, s, p, p)
      return {material.id}
    end}, function()
      room.logic:trigger(fk.CardUseFinished, p, {from = p, tos = {}, card = Fk:cloneCard("ziqiao__duel")})
    end)
    lu.assertEquals(room:getCardArea(material.id), Card.DiscardPile)
    lu.assertEquals(p:getHandcardNum(), previous)
    lu.assertEquals(p:getMark("ziqiao_xuelu-turn"), 1)
    room:throwCard(p:getCardIds("he"), "test", p, p)
    room.logic:trigger(fk.CardUseFinished, p, {from = p, tos = {}, card = Fk:cloneCard("ziqiao__duel")})
    lu.assertEquals(p:getMark("ziqiao_xuelu-turn"), 1)
  end)
end

function Testziqiao_buchen_lower:testZhongjueWithoutDiscardCannotReset()
  play("shujin096", function(room, p, other)
    if not p:isNude() then room:throwCard(p:getCardIds("he"), "test", p, p) end
    p:setChainState(true)
    p:turnOver()
    local hp = p.hp
    room:damage {from = other, to = p, damage = 1}
    lu.assertEquals(p.hp, hp - 1)
    lu.assertFalse(p.faceup)
    lu.assertTrue(p.chained)
    lu.assertEquals(p:usedSkillTimes("ziqiao__skill_shujin096_1", Player.HistoryGame), 0)
  end)
end

function Testziqiao_buchen_lower:testZhongjuePreventsDamageAndResetsBothStates()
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

function Testziqiao_buchen_lower:testGongqingIgnoresZhongjueButPaysDiscard()
  play("wushu050", function(room, p, other)
    T.installDualGenerals(room, other, {main = "ziqiao_heg__shujin096", deputy = "ziqiao_test__wei_2", kingdom = "shu"})
    room:throwCard(other:getCardIds("he"), "test", other, other)
    local one = give(room, other, "slash")
    local hp = other.hp
    other:setChainState(true)
    room:damage {from = p, to = other, damage = 1}
    lu.assertEquals(other.hp, hp - 1)
    lu.assertEquals(room:getCardArea(one.id), Card.DiscardPile)
  end)
end

function Testziqiao_buchen_lower:testLiuzhuanCanCollectOnlyTheDiscardedDiamond()
  play("shu086", function(room, p, other)
    local diamond = give(room, other, "slash", Card.Diamond)
    local heart = give(room, other, "jink")
    T.withSkillRequests(room, "ziqiao__skill_shu086_1", {askToCards = function(_, who, req)
      lu.assertIs(who, p)
      lu.assertEquals(req.expand_pile, {diamond.id})
      return {diamond.id}
    end}, function() room:throwCard({diamond.id, heart.id}, "test", other, other) end)
    lu.assertEquals(p:getPile("ziqiao_liuba_bi"), {diamond.id})
    lu.assertEquals(p:getMark("@ziqiao_liuzhuan"), 0, "“币”已单独显示，不再重复显示流转计数")
    lu.assertEquals(room:getCardArea(heart.id), Card.DiscardPile)
  end)
end

function Testziqiao_buchen_lower:testLangjiDisplaysBothDistanceCorrectionsUntilTargeted()
  play("shu086", function(room, p, other)
    local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local function check(active)
      local states = status.forPlayer(p)
      for _, id in ipairs({ "attack_distance", "defense_distance" }) do
        local entry = table.find(states, function(item) return item.id == id end)
        if active then
          lu.assertEquals(entry.value, "+1")
          lu.assertStrContains(entry.description, "浪迹 +1")
          lu.assertEquals(entry.tooltipLines[1].tone, id == "attack_distance" and "loss" or "gain")
        else
          lu.assertNil(entry)
        end
      end
      lu.assertEquals(p:getMark("@ziqiao_langji-turn"), 0)
    end
    check(true)
    local use = UseCardData:new { from = other, tos = { p }, card = Fk:cloneCard("ziqiao__slash") }
    room.logic:trigger(fk.TargetConfirming, p, use)
    check(false)
    room:setPlayerMark(p, "ziqiao_liuba_targeted-turn", 0)
    check(true)
    room:handleAddLoseSkills(p, "ziqiao__skill_shu006_1")
    local attack = table.find(status.forPlayer(p), function(item) return item.id == "attack_distance" end)
    lu.assertEquals(attack.value, "0")
    lu.assertEquals(#attack.tooltipLines, 2)
  end)
end

function Testziqiao_buchen_lower:testIndependentLangjiSourcesApplyToBothEndpoints()
  play("shu086", function(room, p)
    -- 二号位复用了一号位的测试副将，改取副将不同的另一名相邻角色。
    local other = room.players[8]
    local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
    local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local name = "ziqiao__skill_shu086_2"
    cards.grant(room, p.deputyGeneral, name)
    lu.assertFalse(other:hasShownSkill(name))
    for _, id in ipairs({"attack_distance", "defense_distance"}) do
      local label = table.find(status.forPlayer(p), function(s) return s.id == id end)
      lu.assertEquals(label.value, "+2")
    end
    lu.assertEquals(other:distanceTo(p), 3)
    lu.assertEquals(p:distanceTo(other), 3)
    room:handleAddLoseSkills(other, name)
    lu.assertEquals(other:distanceTo(p), 4)
    lu.assertEquals(p:distanceTo(other), 4)
  end)
end

function Testziqiao_buchen_lower:testPiananRespectsColorlessOriginalAndBansBothPlayers()
  play("qunhan030", function(room, p, other)
    local material = give(room, p, "slash")
    local attack = Fk:cloneCard("ziqiao__archery_attack")
    local original = CardEffectData:new {from = other, card = attack, tos = {p}, to = p}
    T.withSkillRequests(room, "ziqiao__skill_qunhan030_2", {askToCards = function() return {material.id} end}, function()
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

function Testziqiao_buchen_lower:testGuangaoSkipsUnmodifiedSlashAndOffersAllFinalTargets()
  play("weiwu080", function(room, p, other, third)
    local s = "ziqiao__skill_weiwu080_1"
    if p:getHandcardNum() % 2 ~= 0 then give(room, p, "slash") end
    local c = Fk:cloneCard("ziqiao__slash")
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

function Testziqiao_buchen_lower:testGuangaoRequiresShownSkillWhenAnotherPlayerUsesSlash()
  play("weiwu080", function(room, p, other, third)
    local s = "ziqiao__skill_weiwu080_1"
    p:hideGeneral(false)
    local asked = 0
    local hiddenUse = UseCardData:new {from = other, tos = {third}, card = Fk:cloneCard("ziqiao__slash")}
    T.withSkillRequests(room, s, {
      askToChoosePlayers = function() asked = asked + 1 return {} end,
    }, function()
      room.logic:trigger(fk.AfterCardTargetDeclared, p, hiddenUse)
    end)
    lu.assertEquals(asked, 0, "文钦未明置时不应向用牌者询问追加目标")
    lu.assertFalse(table.contains(hiddenUse.tos, p))

    p:revealGeneral(false)
    local chosen
    local shownUse = UseCardData:new {from = other, tos = {third}, card = Fk:cloneCard("ziqiao__slash")}
    T.withSkillRequests(room, s, {
      askToChoosePlayers = function(_, who, req)
        lu.assertIs(who, other, "追加目标的选择权属于使用【杀】的其他角色")
        chosen = req.targets[1]
        return { chosen }
      end,
    }, function()
      room.logic:trigger(fk.AfterCardTargetDeclared, p, shownUse)
    end)
    lu.assertIs(chosen, p, "文钦明置后应作为可追加目标提供")
    lu.assertTrue(table.contains(shownUse.tos, p))
  end)
end

function Testziqiao_buchen_lower:testHuhuReturnsUnspentCardsToHand()
  play("jinqun080", function(room, p)
    local s = "ziqiao__skill_jinqun080_2"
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

function Testziqiao_buchen_lower:testXisheSkipsProhibitedEquipment()
  play("qun086", function(room, p, other)
    local armor = give(room, p, "eight_diagram")
    room:moveCardTo(armor.id, Card.PlayerEquip, p, fk.ReasonPut, "test")
    room.current, other.phase = other, Player.Start
    local previous, asked = p.prohibitDiscard, false
    p.prohibitDiscard = function() return true end
    T.withSkillRequests(room, "ziqiao__skill_qun086_1", {
      askToDiscard = function() asked = true return {} end,
    }, function() room.logic:trigger(fk.EventPhaseStart, other, {phase = Player.Start}) end)
    p.prohibitDiscard = previous
    lu.assertFalse(asked)
    lu.assertEquals(room:getCardArea(armor.id), Card.PlayerEquip)
  end)
end

local function checkXisheDoubleKill(acceptFirst)
  play("qun086", function(room, p, other, third)
    T.installDualGenerals(room, p, {main = "ziqiao_test__qun_1", deputy = "ziqiao_heg__qun086", kingdom = "qun"})
    local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
    room:setBanner("all_kingdoms", {"wei", "shu", "wu", "qun", "han", "jin"})
    room:setTag(Guest.key, nil)
    local name, sk = "ziqiao_heg__qun007", "ziqiao__skill_qun086_1"
    room.general_pile = {}
    local halberd, armor = give(room, p, "halberd"), give(room, p, "eight_diagram")
    room:moveCardTo({halberd.id, armor.id}, Card.PlayerEquip, p, fk.ReasonPut, "test")
    other.hp, third.hp = 1, 1
    room.current, other.phase = other, Player.Start
    local prompts, deaths = 0, 0
    T.observeDeathed(room, function(dead)
      if dead ~= other and dead ~= third then return end
      deaths = deaths + 1
      -- 第六步才有候选，提前判断候选会漏掉第一次询问。
      if deaths == 1 then room.general_pile = {name, "ziqiao_heg__qun012"} end
    end)
    T.withSkillRequests(room, sk, {
      askToDiscard = function() return {armor.id} end,
      askToSkillInvoke = function()
        prompts = prompts + 1
        lu.assertEquals(deaths, prompts, "每名死者进入死亡后时机，才可询问〖袭射〗变更副将")
        return acceptFirst or prompts == 2
      end,
      askToCustomDialog = function(_, who, req)
        lu.assertIs(who, p)
        lu.assertTrue(table.contains(req.component.prop.candidates, name))
        return {general = name}
      end,
    }, function()
      FkTest.setNextReplies(p, {FkTest.ReplyUseSkill("#ziqiao__halberd_active", {third})})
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

function Testziqiao_buchen_lower:testXisheDoubleKillChangesDeputyPrivatelyOnlyOnce()
  checkXisheDoubleKill(true)
end

function Testziqiao_buchen_lower:testXisheMayChangeOnSecondDeathAfterDecliningFirst()
  checkXisheDoubleKill(false)
end

function Testziqiao_buchen_lower:testDuwuOrdersUnknownInRangeOnly()
  play("wu042", function(room, p, other, far)
    for _, to in ipairs(room:getOtherPlayers(p)) do room:setPlayerProperty(to, "kingdom", "wu") end
    local skill = Fk.skills["ziqiao__skill_wu042_2"]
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

function Testziqiao_buchen_lower:testZhongyiOffersSavageAssaultAfterSlashResponse()
  play("wuhan062", function(room, p, current)
    local assault, slash = give(room, current, "savage_assault"), give(room, p, "slash")
    local offers = {}
    T.withSkillRequests(room, "ziqiao__skill_wuhan062_1", {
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
    lu.assertEquals(offers, {{"ziqiao__savage_assault"}})
  end)
end

function Testziqiao_buchen_lower:testZhongyiRecoversOnlyOncePerConvertedDamagingUse()
  play("wuhan062", function(room, p, a, b)
    p.hp = 1
    local card = Fk:cloneCard("ziqiao__archery_attack")
    card.skillName = "ziqiao__skill_wuhan062_1"
    local use = {from = p, tos = {a,b}, card = card}
    room.logic:trigger(fk.CardUseFinished, p, use)
    lu.assertEquals(p.hp, 1)
    use.damageDealt = {[a] = 2, [b] = 1}
    room.logic:trigger(fk.CardUseFinished, p, use)
    lu.assertEquals(p.hp, 2)
  end)
end

function Testziqiao_buchen_lower:testYingshouPublicPortraitFollowsFormationAndHiding()
  local clientRoom = __dofile("../../../tests/support/client_room.lua")
  local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
  local done = false
  play("shuhan077", function(room, p, ally, third)
    room:setPlayerProperty(third, "kingdom", "wu")
    room:setPlayerProperty(ally, "kingdom", p.kingdom)
    local function check(ownerValue, allyValue)
      clientRoom.run(room, function(players)
        for i = 1, 3 do
          local entry = table.find(status.forPlayer(players[i]), function(s) return s.id == "ziqiao_yingshou_" .. p.id end)
          lu.assertEquals(entry and entry.value, ({ ownerValue, allyValue })[i], "seat " .. i)
        end
      end)
    end
    check("摸1", "摸1")
    room:setPlayerProperty(ally, "kingdom", "wei")
    check("♥锦囊当杀", nil)
    p:hideGeneral(false)
    check(nil, nil)
    done = true
  end)
  lu.assertTrue(done)
end

function Testziqiao_buchen_lower:testJuyiCancelsOnlyTheOneHpTarget()
  play("shuhan077", function(room, p, a, b)
    local s = "ziqiao__skill_shuhan077_1"
    a.hp, b.hp = 1, 3
    local card = Fk:cloneCard("ziqiao__savage_assault")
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

function Testziqiao_buchen_lower:testFenaoLimitsOnlyTheRevealedBatchUntilOwnersTurnEnds()
  play("shuqun072", function(room, p, other)
    local CardMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.card_marks"
    room:throwCard(p:getCardIds("h"), "test", p, p)
    local old = give(room, p, "slash")
    local s = "ziqiao__skill_shuqun072_1"
    T.withSkillRequests(room, s, {askToSkillInvoke = function() return true end}, function()
      room:damage {from = other, to = p, damage = 1}
    end)
    local fresh = give(room, p, "slash")
    lu.assertTrue(p:prohibitUse(old))
    lu.assertFalse(p:prohibitUse(fresh))
    lu.assertEquals(Fk:translate(CardMarks.FENAO_DISPLAY), "忿傲")
    lu.assertEquals(old:getMark(CardMarks.FENAO_DISPLAY), 1)
    lu.assertEquals(fresh:getMark(CardMarks.FENAO_DISPLAY), 0)
    room.logic:trigger(fk.TurnEnd, other, {})
    lu.assertTrue(p:prohibitUse(old))
    lu.assertEquals(old:getMark(CardMarks.FENAO_DISPLAY), 1)
    room.logic:trigger(fk.TurnEnd, p, {})
    lu.assertFalse(p:prohibitUse(old))
    lu.assertEquals(old:getMark(CardMarks.FENAO_DISPLAY), 0)
  end)
end

function Testziqiao_buchen_lower:testHuomaiCancelsSlashAndRemovesOneDisasterPerRecovery()
  local prompts = {}
  play("jin027", function(room, p, a)
    local card = give(room, p, "jink")
    give(room, p, "slash")
    local old = give(room, p, "jink")
    p:addToPile("ziqiao_yang_huo", { old.id }, true)
    local hp = p.hp
    FkTest.setRoomBreakpoint(p, "AskForUseActiveSkill", function(request)
      if request[4] and request[4].skillName == "ziqiao__skill_jin027_2" then
        table.insert(prompts, Fk:translate(request[2]))
      end
      return false
    end)
    FkTest.setNextReplies(p, { FkTest.ReplyChooseCards({ card.id }) })
    room:useCard {from = a, tos = {p}, card = Fk:cloneCard("ziqiao__slash"), extraUse = true}
    lu.assertEquals(p.hp, hp)
    lu.assertEquals(p:getPile("ziqiao_yang_huo"), {old.id, card.id})
    room:loseHp(p, 1, "test")
    FkTest.setNextReplies(p, { FkTest.ReplyChooseCards({ card.id }) })
    room:recover {who = p, num = 1, recoverBy = a, skillName = "test"}
    lu.assertEquals(p:getPile("ziqiao_yang_huo"), {old.id})
    lu.assertEquals(room:getCardArea(card.id), Card.DiscardPile)
  end)
  lu.assertEquals(#prompts, 2)
  lu.assertStrContains(prompts[1], "祸埋")
  lu.assertStrContains(prompts[1], "不再是此【杀】的目标")
  lu.assertStrContains(prompts[2], "移入弃牌堆")
end

function Testziqiao_buchen_lower:testZhusaiPolicyMarkKeepsXueluStatusAndOrdinarySlashCounts()
  local clientRoom = __dofile("../../../tests/support/client_room.lua")
  local policy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
  local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
  local zhusai, xuelu, mark = "ziqiao__skill_qunhan026_1", "ziqiao__skill_hanwei031_1", "ziqiao_xuelu-turn"
  local completed = false
  play("hanwei031", function(room, actor, damaged, defender)
    T.installDualGenerals(room, actor, {
      main = "ziqiao_heg__qunhan026", deputy = "ziqiao_heg__hanwei031", kingdom = "han",
    })
    local payment = give(room, actor, "jink")
    local slash = give(room, actor, "thunder__slash", Card.Spade)
    local defense = give(room, defender, "jink")
    T.withSkillRequests(room, xuelu, {
      askToDiscard = function()
        room:throwCard(payment.id, xuelu, actor, actor)
        return { payment.id }
      end,
    }, function()
      room.logic:trigger(fk.CardUseFinished, actor, { from = actor, tos = {}, card = Fk:cloneCard("ziqiao__duel") })
    end)
    lu.assertEquals(actor:getMark(mark), 1)

    local added, cleared = false, false
    local broadcast = room.doBroadcastNotify
    function room:doBroadcastNotify(command, data, ...)
      if command == "SetPlayerMark" and data[1] == actor.id and data[2] == policy.POLICY_MARK then
        clientRoom.run(self, function(players)
          local source = players[actor.seat]
          local board = ZiqiaoClient:new(ClientInstance.client)
          board.players = players
          local previous = ClientInstance.current_request_handler
          ClientInstance.current_request_handler = nil
          local ok, err = pcall(function()
            board.client = { notifyUI = function(_, notification)
              if notification ~= "ZiqiaoSkillStatusChanged" then return end
              local virtual = Fk:cloneCard("ziqiao__slash")
              local temporary = policy.activePolicy(Fk:currentRoom(), source, virtual)
              local state = table.find(board:skillStates(source.id), function(entry) return entry.id == "slash_count" end)
              lu.assertEquals(state.value, "1/2")
              lu.assertEquals(state.description, "用杀次数 1\n血路 上限+1")
              if type(data[3]) == "table" then
                lu.assertEquals(temporary.kind, policy.KIND_EXPLICIT)
                local proxy = virtual:getSkill(source)
                lu.assertNotIs(proxy, virtual.skill)
                lu.assertEquals(proxy:getMaxUseTime(source, Player.HistoryPhase, virtual), 2)
                added = true
              else
                lu.assertNil(temporary)
                cleared = true
              end
            end }
            -- 确保代理来自这次客户端通知，而非复制出的服务端标记。
            source:setMark(policy.POLICY_MARK, 0)
            board:handleSetPlayerMark(table.simpleClone(data))
          end)
          ClientInstance.current_request_handler = previous
          assert(ok, err)
        end)
      end
      return broadcast(self, command, data, ...)
    end

    local hp = damaged.hp
    T.withSkillRequests(room, zhusai, {
      askToSkillInvoke = function() return true end,
      askToChoice = function(_, player)
        lu.assertIs(player, damaged)
        return "ziqiao_zhusai_attack"
      end,
      askToChoosePlayers = function(_, player, params)
        lu.assertIs(player, actor)
        lu.assertTrue(table.contains(params.targets, defender))
        return { defender }
      end,
    }, function()
      FkTest.setNextReplies(damaged, { "__cancel" })
      FkTest.setNextReplies(defender, { FkTest.ReplyCard(defense, {}) })
      room:useCard(room:handleUseCardReply(actor, { card = slash.id, targets = { damaged.id } }))
    end)
    room.doBroadcastNotify = broadcast
    lu.assertTrue(added and cleared)
    lu.assertEquals(damaged.hp, hp - 1)
    lu.assertEquals(room:getCardArea(defense.id), Card.DiscardPile)
    lu.assertEquals(actor:usedCardTimes("slash", Player.HistoryPhase), 1)
    lu.assertEquals(actor:usedCardTimes("slash", Player.HistoryTurn), 1)
    completed = true
  end)
  lu.assertTrue(completed, "逐塞的标记刷新和用牌结算应运行到最后一个断言")
end

function Testziqiao_buchen_lower:testXueluAndZhaxiangShowSlashStatusAcrossUsesAndTurnEnd()
  play("hanwei031", function(room, p, target)
    local client_room = __dofile("../../../tests/support/client_room.lua")
    local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
    local s = "ziqiao__skill_hanwei031_1"
    room:throwCard(p:getCardIds("he"), "test", p, p)
    local d1, d2 = give(room, p, "jink", Card.Club), give(room, p, "jink", Card.Spade)
    local slashCard = give(room, p, "slash", Card.Spade)

    local function stateOf(who, id)
      local found
      client_room.run(room, function(clients, clientRoom)
        clientRoom.current = clients[room.current.seat]
        local client = ZiqiaoClient:new(ClientInstance.client)
        client.players = clients
        local savedSelf = Self
        Self = clients[1]
        found = table.find(client:skillStates(who.id), function(entry) return entry.id == id end)
        Self = savedSelf
      end)
      return found
    end

    -- 无修正时，效果结算中无次数限制的【杀】也不会创建出杀标签。
    local other = room.players[4]
    lu.assertNil(stateOf(p, "slash_count"))
    local otherHp = other.hp
    FkTest.setNextReplies(other, { "__cancel" })
    room:useCard { from = p, tos = { other }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(other.hp, otherHp - 1)
    lu.assertEquals(p:usedCardTimes("slash", Player.HistoryPhase), 0)
    lu.assertNil(stateOf(p, "slash_count"))

    -- 连续两次使用锦囊并弃牌，出杀上限依次变为 2、3。
    for idx, mat in ipairs({ d1, d2 }) do
      T.withSkillRequests(room, s, { askToDiscard = function()
        room:throwCard(mat.id, s, p, p)
        return { mat.id }
      end }, function()
        room.logic:trigger(fk.CardUseFinished, p, { from = p, tos = {}, card = Fk:cloneCard("ziqiao__duel") })
      end)
      local st = stateOf(p, "ziqiao_xuelu-turn")
      lu.assertNotNil(st)
      lu.assertEquals(st.title, "血路")
      lu.assertEquals(st.value, "")
      lu.assertEquals(stateOf(p, "slash_count").value, ("0/%d"):format(idx + 1))
    end

    -- 已有标签时，无次数限制的效果用【杀】保持原有标签与来源，通常用【杀】使计数增加。
    local before = stateOf(p, "slash_count")
    lu.assertEquals(before.value, "0/3")
    lu.assertEquals(before.valueParts[3].tone, "gain")
    FkTest.setNextReplies(target, { "__cancel" })
    room:useCard { from = p, tos = { target }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(p:usedCardTimes("slash", Player.HistoryTurn), 0)
    lu.assertEquals(stateOf(p, "slash_count"), before)

    FkTest.setNextReplies(target, { "__cancel" })
    local idleSlash = room:handleUseCardReply(p, { card = slashCard.id, targets = { target.id } })
    room:useCard(idleSlash)
    lu.assertEquals(p:usedCardTimes("slash", Player.HistoryTurn), 1)
    local afterSlash = stateOf(p, "slash_count")
    lu.assertEquals(afterSlash.value, "1/3")
    lu.assertEquals(afterSlash.description, "用杀次数 1\n血路 上限+2")

    room:clearHistory(Player.HistoryPhase)
    lu.assertEquals(p:usedCardTimes("slash", Player.HistoryPhase), 0)
    lu.assertEquals(p:usedCardTimes("slash", Player.HistoryTurn), 1)
    lu.assertEquals(stateOf(p, "slash_count").value, "0/3")
    p.phase = Player.Finish
    lu.assertEquals(stateOf(p, "ziqiao_xuelu-turn").value, "弃2")
    local discard = give(room, target, "jink")
    give(room, target, "jink")
    local maximum
    T.withSkillRequests(room, s, {
      askToChoosePlayers = function() return {target} end,
      askToChooseCards = function(_, _, params)
        maximum = params.max
        return {discard.id}
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, p, {phase = Player.Finish}) end)
    lu.assertEquals(maximum, 2)
    lu.assertEquals(room:getCardArea(discard.id), Card.DiscardPile)

    -- 回合结束清空历史：状态清零消失。
    room:clearHistory(Player.HistoryTurn)
    lu.assertNil(stateOf(p, "ziqiao_xuelu-turn"))
    lu.assertNil(stateOf(p, "slash_count"))

    -- 〖诈降〗的出杀数汇总到公共标签，独立标签只保留距离效果。
    T.installDualGenerals(room, target, { main = "ziqiao_heg__wu004", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    room:loseHp(target, 1, "test")
    local zhaxiang = stateOf(target, "ziqiao_wu004_zhaxiang_times-turn")
    lu.assertEquals(zhaxiang.value, "")
    lu.assertEquals(zhaxiang.description, "使用红色【杀】无距离限制。")
    lu.assertEquals(stateOf(target, "slash_count").value, "0/2")
    room.current, target.phase = target, Player.Play
    local hgSlash = give(room, target, "slash", Card.Spade)
    FkTest.setNextReplies(p, { "__cancel" })
    local hgIdle = room:handleUseCardReply(target, { card = hgSlash.id, targets = { p.id } })
    room:useCard(hgIdle)
    lu.assertEquals(stateOf(target, "slash_count").value, "1/2")
    room:clearHistory(Player.HistoryPhase)
    lu.assertEquals(target:usedCardTimes("slash", Player.HistoryTurn), 1)
    lu.assertEquals(stateOf(target, "slash_count").value, "0/2")
    target.phase = Player.Finish
    lu.assertEquals(stateOf(target, "slash_count").value, "1/2")
    room:clearHistory(Player.HistoryTurn)
    lu.assertNil(stateOf(target, "ziqiao_wu004_zhaxiang_times-turn"))
    lu.assertNil(stateOf(target, "slash_count"))
  end)
end

function Testziqiao_buchen_lower:testTusheTracksPlayPhaseOrdinalAndDrawsOnceForMatchingTargetCount()
  play("am_qunhan068", function(room, p, a, b)
    local client_room = __dofile("../../../tests/support/client_room.lua")
    local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
    local c = room.players[4]
    for _, who in ipairs({ a, b, c }) do who:throwAllCards("he") end
    p:throwAllCards("he")

    local function phaseCountState()
      local found
      client_room.run(room, function(clients)
        local client = ZiqiaoClient:new(ClientInstance.client)
        client.players = clients
        local savedSelf = Self
        Self = clients[1]
        found = table.find(client:skillStates(p.id), function(entry) return entry.id == "card_count" end)
        Self = savedSelf
      end)
      return found
    end

    -- 准备阶段用牌不计入出牌阶段序号，且出牌阶段外不显示阶段计数。
    local startPhase = GameEvent.Phase:create(PhaseData:new { who = p, reason = "game_rule", phase = Player.Start })
    function startPhase:main()
      p.phase = Player.Start
      room:broadcastProperty(p, "phase")
      p.hp = math.max(1, p.maxHp - 1)
      room:useCard { from = p, tos = { p }, card = give(room, p, "peach") }
      lu.assertEquals(p:getMark("ziqiao_card_use_count-phase"), 0)
      lu.assertNil(phaseCountState())
    end
    startPhase:exec()

    -- 进入真实出牌阶段后从第一张牌开始显示，依次计第 1、2、3 张牌。
    local playPhase = GameEvent.Phase:create(PhaseData:new { who = p, reason = "game_rule", phase = Player.Play })
    function playPhase:main()
      p.phase = Player.Play
      room:broadcastProperty(p, "phase")
      lu.assertNil(phaseCountState())

      -- 第 1 张牌指定 2 名目标（序号 1 ~= 目标数 2）：不触发图射。
      local c1 = give(room, p, "amazing_grace")
      T.withSkillRequests(room, "ziqiao__skill_am_qunhan068_2", {
        askToSkillInvoke = function() error("第1张牌指定多名目标不应触发图射") end,
      }, function()
        FkTest.setNextReplies(p, { "__cancel" })
        room:useCard { from = p, tos = { a, b }, card = c1 }
      end)
      lu.assertEquals(phaseCountState().value, "1")

      -- 第 2 张牌指定 1 名目标（序号 2 ~= 目标数 1）：不触发图射。
      local c2 = give(room, p, "slash")
      T.withSkillRequests(room, "ziqiao__skill_am_qunhan068_2", {
        askToSkillInvoke = function() error("第2张牌指定1名目标不应触发图射") end,
      }, function()
        FkTest.setNextReplies(a, { "__cancel" })
        room:useCard { from = p, tos = { a }, card = c2 }
      end)
      lu.assertEquals(phaseCountState().value, "2")

      -- 第 3 张牌指定 3 名目标（序号 3 == 目标数 3）：仅在首次指定目标后询问 1 次并摸 3 张牌。
      local c3 = give(room, p, "archery_attack")
      local invokes = 0
      local beforeHand = p:getHandcardNum()
      T.withSkillRequests(room, "ziqiao__skill_am_qunhan068_2", {
        askToSkillInvoke = function()
          invokes = invokes + 1
          return true
        end,
      }, function()
        for _, target in ipairs({ a, b, c }) do FkTest.setNextReplies(target, { "__cancel" }) end
        room:useCard { from = p, tos = { a, b, c }, card = c3 }
      end)
      lu.assertEquals(invokes, 1, "多目标牌指定目标后只触发一次图射")
      lu.assertEquals(p:getHandcardNum(), beforeHand - 1 + 3)
      lu.assertEquals(phaseCountState().value, "3")
    end
    playPhase:exec()

    -- 出牌阶段结束自动清零，再次进入出牌阶段从 0 重新计数。
    lu.assertEquals(p:getMark("ziqiao_card_use_count-phase"), 0)
    lu.assertNil(phaseCountState())
    local secondPlay = GameEvent.Phase:create(PhaseData:new { who = p, reason = "game_rule", phase = Player.Play })
    function secondPlay:main()
      p.phase = Player.Play
      room:broadcastProperty(p, "phase")
      lu.assertNil(phaseCountState())
    end
    secondPlay:exec()
  end)
end

function Testziqiao_buchen_lower:testBaolieDoesNotBypassSlashWhileHidden()
  local room = FkTest.room
  local p, target = room.players[1], room.players[2]
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, {"wei", "wei", "shu", "wu", "han", "jin", "qun", "qun"})
    T.installDualGenerals(room, p, {
      main = "ziqiao_heg__shuwei041", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    p:hideGeneral(false)
    p:hideGeneral(true)
    room:setPlayerProperty(p, "kingdom", "unknown")
    room:setPlayerMark(p, "__heg_kingdom", "wei")
    room:setPlayerMark(p, "hasShownMainGeneral", 0)
    p.phase, room.current = Player.Play, p
    p.hp, target.hp = 4, 4
    p.cardUsedHistory["slash"] = { 1, 1, 1, 1 }
    local slash = room:printCard("ziqiao__slash", Card.Spade, 9)
    room:obtainCard(p, slash, false, fk.ReasonJustMove)
    p:prelightSkill("ziqiao__skill_shuwei041_1", true)
    lu.assertTrue(p:hasSkill("ziqiao__skill_shuwei041_1"))
    lu.assertFalse(p:hasShownSkill("ziqiao__skill_shuwei041_1"))
    lu.assertFalse(p:canUse(slash), "暗置且仅预亮的豹烈不能绕过出杀次数")
    lu.assertFalse(p:canUseTo(slash, target), "暗置且仅预亮的豹烈不能绕过距离")
    local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.slash_status"
    lu.assertNil(status.forPlayer(p))
    p:revealGeneral(false)
    lu.assertTrue(p:hasShownSkill("ziqiao__skill_shuwei041_1"))
    lu.assertTrue(p:canUse(slash), "明置豹烈应允许对体力不小于自己的目标出杀")
    lu.assertStrContains(status.forPlayer(p).description, "豹烈 对")
    lu.assertStrContains(status.forPlayer(p).description, Fk:translate("seat#" .. target.seat))
    for _, other in ipairs(room:getOtherPlayers(p)) do room:setPlayerProperty(other, "hp", 3) end
    lu.assertNil(status.forPlayer(p))
  end)
end

local function checkYongyiPosition(guanxingDeputy)
  local finished = false
  play("hanjin058", function(room, huyan, target)
    local name, root = "ziqiao__skill_hanjin058_2", Fk.skills["ziqiao__skill_shu004_1"]
    T.installDualGenerals(room, target, {
      main = guanxingDeputy and "ziqiao_test__shu_1" or "ziqiao_heg__shu004",
      deputy = guanxingDeputy and "ziqiao_heg__shu004" or "ziqiao_test__shu_2",
    })
    target:hideGeneral(guanxingDeputy)
    T.withSkillRequests(room, name, {
      askToChoosePlayers = function() return {target} end,
      askToChoice = function() return "ziqiao_yongyi_hide" end,
    }, function() room:damage{from = target, to = huyan, damage = 1} end)
    local forbidden = guanxingDeputy and "m" or "d"
    lu.assertEquals(target:getTableMark("RevealProhibited-turn"), {forbidden})
    local ai = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.reactive_reveal"
    local effect = table.find(root:getSkeleton().effects, function(e) return e.event == fk.EventPhaseStart end)
    target:prelightSkill(root, true)
    target.phase = Player.Start
    lu.assertTrue(target:prohibitReveal(not guanxingDeputy))
    lu.assertFalse(target:prohibitReveal(guanxingDeputy))
    local client = __dofile("../../../tests/support/client_room.lua")
    client.run(room, function(players)
      lu.assertFalse(players[target.seat]:prohibitReveal(guanxingDeputy))
      lu.assertTrue(players[target.seat]:prohibitReveal(not guanxingDeputy))
    end)
    lu.assertTrue(ai.canReveal(target, root))
    lu.assertTrue(effect:triggerable(nil, target, target, {}))
    room:setPlayerMark(target, MarkEnum.RevealProhibited, {guanxingDeputy and "d" or "m"})
    lu.assertFalse(ai.canReveal(target, root))
    lu.assertFalse(effect:triggerable(nil, target, target, {}))
    finished = true
  end)
  lu.assertTrue(finished)
end

function Testziqiao_buchen_lower:testYongyiBansOnlyDeputyAndAllowsMainGuanxing()
  checkYongyiPosition(false)
end

function Testziqiao_buchen_lower:testYongyiBansOnlyMainAndAllowsDeputyGuanxing()
  checkYongyiPosition(true)
end

local function checkKanzhen(reply, expected)
  local arranged, feast = 0, 0
  play("qunhan030", function(room, p, other)
    local name = "ziqiao__skill_qunhan030_1"
    p:throwAllCards("he")
    other:throwAllCards("he")
    p.hp = p.maxHp
    lu.assertFalse(Fk.skills[name]:canUse(p))
    for _, card in ipairs({"slash", "jink", "peach"}) do give(room, p, card) end
    local hand = p:getCardIds("h")
    local order = expected and expected(hand) or hand
    lu.assertTrue(Fk.skills[name]:canUse(p))
    FkTest.setRoomBreakpoint(p, "AskForArrangeCards", function(data)
      arranged = arranged + 1
      lu.assertEquals(data.cards, {hand})
      lu.assertEquals(data.names, {"Top"})
      lu.assertEquals(data.limits, {3})
      lu.assertEquals(data.capacities, {3})
      lu.assertTrue(data.is_free)
      lu.assertStrContains(Fk:translate(data.prompt), "最左")
      FkTest.setNextReplies(p, {reply(hand)})
      return false
    end)
    T.withSkillRequests(room, name, {
      askToUseVirtualCard = function(self, who, params, original)
        lu.assertIs(who, p)
        lu.assertEquals(params.name, "ziqiao__alliance_feast")
        lu.assertTrue(p:isKongcheng())
        lu.assertEquals(room:getNCards(3), order)
        FkTest.setNextReplies(p, {FkTest.ReplyUseSkill("virtual_viewas", {other}, {})})
        return original(self, who, params)
      end,
    }, function()
      room:handleUseCardReply(p, FkTest.ReplyUseSkill(name, {}, {}))
    end)
    lu.assertEquals(p:getCardIds("h"), {order[1]})
    lu.assertEquals(other:getCardIds("h"), {order[2]})
    lu.assertEquals(room.draw_pile[1], order[3])
    lu.assertFalse(Fk.skills[name]:canUse(p))
    feast = feast + 1
  end)
  lu.assertEquals({arranged, feast}, {1, 1})
end

function Testziqiao_buchen_lower:testKanzhenAllHandLeftmostFirst()
  local function order(h) return {h[3], h[1], h[2]} end
  checkKanzhen(function(h) return {order(h)} end, order)
end

function Testziqiao_buchen_lower:testKanzhenCannotLeaveOneCardInSecondRow()
  checkKanzhen(function(h) return {{h[3], h[1]}, {h[2]}} end)
end

function Testziqiao_buchen_lower:testKanzhenCannotRepeatOneCardAndOmitAnother()
  checkKanzhen(function(h) return {{h[1], h[1], h[2]}} end)
end

return {name = "ziqiao_buchen_lower"}
