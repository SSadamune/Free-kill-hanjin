local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")
Testqiao_buchen_upper = { setup = support.initQiaoRoom, tearDown = support.clearRoom }

local function play(code, fn)
  local room = FkTest.room
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, { "wei", "wei", "shu", "wu", "wei", "shu", "wu", "wei" })
    local p = room.players[1]
    local name = "qiao_heg__" .. code
    T.installDualGenerals(
      room,
      p,
      { main = name, deputy = "qiao_test__wei_2", kingdom = Fk.generals[name].kingdom }
    )
    room.current, p.phase = p, Player.Play
    fn(room, p, room.players[2], room.players[3])
  end)
end

local function give(room, p, name, suit)
  local card = room:printCard("qiao__" .. name, suit or Card.Heart, 5)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

function Testqiao_buchen_upper:testXingwuChecksKingdomsOnEachDamage()
  play("hanwei032", function(room, p, other, victim)
    local name = "qiao__skill_hanwei032_1"
    p:throwAllCards("h")
    give(room, p, "jink")
    other.phase = Player.Start
    T.withSkillRequests(room, name, { askToSkillInvoke = function() return true end }, function()
      room.logic:trigger(fk.EventPhaseStart, other, { phase = Player.Start })
      lu.assertEquals(p:getHandcardNum(), 0)
      for _, expected in ipairs({ 2, 4, 4 }) do
        room.logic:trigger(fk.Damage, other, { from = other, to = victim, damage = 1 })
        lu.assertEquals(p:getHandcardNum(), expected)
      end
    end)
  end)
end

function Testqiao_buchen_upper:testJinquHandLimitAndExtraQizhiQuota()
  play("weijin053", function(room, p)
    local skill = "qiao__skill_weijin053_2"
    p:throwAllCards("h")
    p.maxHp = 4
    for i = 1, 4 do
      give(room, p, "slash")
    end
    local before = p:getMaxCards()
    p.phase = Player.Start
    T.withSkillRequests(room, skill, {
      askToSkillInvoke = function() return true end,
      askToDiscard = function(_, who, params)
        lu.assertEquals(params.min_num, 2)
        local ids = { who:getCardIds("h")[1], who:getCardIds("h")[2] }
        room:throwCard(ids, skill, who, who)
        return ids
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start }) end)
    lu.assertEquals(p:getHandcardNum(), 4)
    lu.assertEquals(p:getMaxCards(), before + 2)
    lu.assertEquals(p:getMark("qiao_jinqu-turn"), 2)
  end)
end

function Testqiao_buchen_upper:testPingjiangRequiresActualChainTransition()
  play("wujin080", function(room, p)
    local id = give(room, p, "slash").id
    local hp = p.hp
    T.withSkillRequests(room, "qiao__skill_wujin080_1", {
      askToDiscard = function() return { id } end,
    }, function()
      room:damage { to = p, damage = 1 }
      lu.assertTrue(p.chained)
      lu.assertEquals(p.hp, hp)
      room:damage { to = p, damage = 1 }
      lu.assertEquals(p.hp, hp - 1)
    end)
  end)
end

function Testqiao_buchen_upper:testMijiaoEqualHandsDoesNothing()
  play("qunwei048", function(room, p, to)
    p:throwAllCards("h")
    to:throwAllCards("h")
    local hp = to.hp
    local sk = Fk.skills["qiao__skill_qunwei048_1"]
    lu.assertTrue(sk:targetFilter(p, to, {}, {}))
    sk:onUse(room, { from = p, tos = { to }, cards = {} })
    lu.assertEquals(to.hp, hp)
    lu.assertTrue(to:isKongcheng())
  end)
end

function Testqiao_buchen_upper:testYouhuaRequiresDistinctSuitsAndHealsFully()
  play("jinqun078", function(room, p, to)
    local ids = {}
    for _, suit in ipairs({ Card.Spade, Card.Heart, Card.Club, Card.Diamond }) do
      table.insert(ids, give(room, p, "slash", suit).id)
    end
    local sk = Fk.skills["qiao__skill_jinqun078_2"]
    local duplicate = give(room, p, "jink", Card.Spade).id
    lu.assertFalse(sk:cardFilter(p, duplicate, { ids[1] }))
    lu.assertTrue(sk:cardFilter(p, ids[2], { ids[1] }))
    to.maxHp, to.hp = 5, 1
    sk:onUse(room, { from = p, tos = { to }, cards = ids })
    lu.assertEquals(to.hp, 5)
    lu.assertTrue(table.every(ids, function(id) return room:getCardArea(id) == Card.DiscardPile end))
  end)
end

function Testqiao_buchen_upper:testHuimingOnlyOffersDamageWhenBottomContainsDamageCards()
  play("shujin083", function(room, p, to)
    to.phase = Player.Start
    local calls = 0
    T.withSkillRequests(room, "qiao__skill_shujin083_1", {
      askToSkillInvoke = function(_, who)
        calls = calls + 1
        lu.assertIs(who, p)
        return true
      end,
      askToGuanxing = function(_, who, params)
        lu.assertEquals(#params.cards, 4)
        return { top = params.cards, bottom = {} }
      end,
    }, function()
      room.logic:trigger(fk.EventPhaseStart, to, { phase = Player.Start })
      room.logic:trigger(fk.EventPhaseStart, to, { phase = Player.Start })
    end)
    lu.assertEquals(calls, 1)
  end)
end

function Testqiao_buchen_upper:testLidongOnlyBeforeFirstPlayPhaseGain()
  play("hanqun041", function(room, p)
    local Only = require "packages.qiao.pkg.qiao_mode.rules.only_as"
    room:setPlayerMark(p, "qiao_lidong_gained-phase", 0)
    room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Play })
    lu.assertNotNil(Only.getSource(room, "qiao_lidong:" .. p.id))
    give(room, p, "jink")
    lu.assertNil(Only.getSource(room, "qiao_lidong:" .. p.id))
  end)
end

function Testqiao_buchen_upper:testFuguFirstTrickBenefitsWidenOnlyHisKingdom()
  play("jin086", function(room, p, other)
    local F = require "packages.qiao.pkg.qiao_mode.rules.faction_tricks"
    local card = Fk:cloneCard("qiao__luanwu_chaos")
    local function confirm()
      local use = UseCardData:new { from = other, tos = { p }, card = card, extra_data = {} }
      F.recordUse(use)
      local aim = AimData:new { from = other, to = p, card = card, use = use, extra_data = use.extra_data }
      room.logic:trigger(fk.TargetConfirmed, p, aim)
      return use
    end
    local before = p:getHandcardNum()
    local first = confirm()
    lu.assertEquals(p:getHandcardNum(), before + 1)
    lu.assertTrue(F.benefits(first.extra_data, p, "qun"))
    lu.assertFalse(F.benefits(first.extra_data, other, "qun"))
    local second = confirm()
    lu.assertFalse(F.benefits(second.extra_data, p, "qun"))
    lu.assertEquals(p:getHandcardNum(), before + 1)
  end)
end

function Testqiao_buchen_upper:testZileiThreeTypesGrantAndWithdrawRealFeiying()
  play("shuhan058", function(room, p, to)
    room:setPlayerProperty(to, "kingdom", p.kingdom)
    local ids = {}
    for _, name in ipairs({ "slash", "duel", "crossbow" }) do
      table.insert(ids, give(room, p, name).id)
    end
    p:addToPile("qiao_zilei_assets", ids, true, "test")
    lu.assertTrue(p:hasSkill("qiao__feiying"))
    lu.assertTrue(to:hasSkill("qiao__feiying"))
    Fk.skills["qiao__skill_shuhan058_2"]:onUse(room, { from = p, tos = { to }, cards = { ids[3] } })
    lu.assertFalse(p:hasSkill("qiao__feiying"))
    lu.assertFalse(to:hasSkill("qiao__feiying"))
  end)
end

function Testqiao_buchen_upper:testFuhaiMovesEquipmentOnlyToVacantAdjacentSeat()
  play("weiwu072", function(room, p, left, owner)
    local right = owner:getNextAlive()
    local weapon = give(room, owner, "crossbow")
    room:moveCardIntoEquip(owner, weapon.id, "test", true, owner)
    room:moveCardIntoEquip(left, give(room, left, "crossbow").id, "test", true, left)
    T.withSkillRequests(room, "qiao__skill_weiwu072_1", {
      askToChooseCards = function() return { weapon.id } end,
      askToChoosePlayers = function(_, who, params)
        lu.assertEquals(table.map(params.targets, function(to) return to.id end), {right.id})
        return { right }
      end,
    }, function() room:damage { to = p, damage = 1 } end)
    lu.assertEquals(room:getCardOwner(weapon.id).id, right.id)
    lu.assertEquals(room:getCardArea(weapon.id), Card.PlayerEquip)
  end)
end

function Testqiao_buchen_upper:testMojunAlliesShareAssetsOutsideTurnIncludingMixedDiscard()
  play("em_qun006", function(room, p, ally, other)
    local M = require "packages.qiao.pkg.qiao_buchen.upper.dongzhuo"
    room:setPlayerProperty(ally, "kingdom", "qun")
    room:setPlayerProperty(other, "kingdom", "wei")
    M.sync(room)
    local loot = give(room, other, "jink").id
    p:addToPile(M.pile, loot, true, M.source)
    lu.assertTrue(table.contains(ally:getHandlyIds(), loot), ("lord=%s,shown=%s,source=%s,ally=%s,entry=%s,pile=%d,assets=%d,handly=%d"):format(
      p.general,tostring(p:hasShownSkill(M.source)),tostring(p:hasSkill(M.source)),ally.kingdom,tostring(ally:hasSkill(M.entry)),#p:getPile(M.pile),#M.assets(ally),#ally:getHandlyIds()))
    lu.assertFalse(table.contains(other:getHandlyIds(), loot))
    lu.assertFalse(table.contains(p:getHandlyIds(), loot))
    ally:throwAllCards("h")
    local hand = give(room, ally, "slash").id
    local discarded = room:askToDiscard(
      ally,
      { min_num = 2, max_num = 2, cancelable = false, skill_name = "test", pattern = ".|.|.|hand" }
    )
    lu.assertEquals(#discarded, 2)
    lu.assertEquals(room:getCardArea(loot), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(hand), Card.DiscardPile)
    lu.assertEquals(#p:getPile(M.pile), 0)
  end)
end

function Testqiao_buchen_upper:testLuanchangPeachAndWineShareQuotaAcrossPlayers()
  play("em_qun006", function(room, p, ally)
    p.phase = Player.Start
    T.withSkillRequests(
      room,
      "qiao__skill_em_qun006_2",
      { askToSkillInvoke = function() return true end },
      function() room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start }) end
    )
    local peach, wine = Fk:cloneCard("qiao__peach"), Fk:cloneCard("qiao__analeptic")
    lu.assertEquals(p:getMark("qiao_luanchang_active"), 1)
    for i, card in ipairs({ peach, wine, wine }) do
      local actor = i == 2 and ally or p
      lu.assertFalse(p:prohibitUse(card))
      room.logic:trigger(fk.CardUsing, actor, { from = actor, tos = {}, card = card })
    end
    lu.assertTrue(ally:prohibitUse(peach))
    lu.assertTrue(p:prohibitUse(wine))
    room.logic:trigger(fk.TurnStart, p, {})
    lu.assertFalse(ally:prohibitUse(peach))
  end)
end

function Testqiao_buchen_upper:testQitianTiesGrantRangeButDoNotBlockResponse()
  play("em_qun006", function(room, p)
    local a, b = room.players[4], room.players[5]
    a.hp, b.hp = 9, 9
    lu.assertTrue(p:inMyAttackRange(a))
    lu.assertTrue(p:inMyAttackRange(b))
    local function use()
      local data = UseCardData:new { from = p, tos = { room.players[2] }, card = Fk:cloneCard("qiao__slash") }
      room.logic:trigger(fk.CardUsing, p, data)
      return data.disresponsiveList or {}
    end
    lu.assertEquals(use(), {})
    a.hp = 10
    lu.assertEquals(table.map(use(), function(to) return to.id end), { a.id })
  end)
end

function Testqiao_buchen_upper:testJiliSecondDamageIncludingBeforeGeneralChange()
  play("han042", function(room, p, attacker)
    local turn = GameEvent.Turn:create(TurnData:new(attacker, "game_rule", {}))
    function turn:main()
      room:damage { from = attacker, to = p, damage = 1 }
      T.installDualGenerals(room, p, { main = "qiao_heg__qun050", deputy = "qiao_test__wei_2", kingdom = "qun" })
      local hp = p.hp
      room:damage { from = attacker, to = p, damage = 1 }
      lu.assertEquals(p.hp, hp)
      lu.assertNotEquals(p.general, "qiao_heg__qun050")
    end
    turn:exec()
  end)
end

function Testqiao_buchen_upper:testHuilanEscalatesOnlyAfterEachRealHit()
  play("wujin080", function(room, p, ally, victim)
    room:setPlayerProperty(ally, "kingdom", "wu")
    local third = room.players[4]
    room:setPlayerProperty(third, "kingdom", "wu")
    for _, who in ipairs({ p, ally, third }) do
      who:setChainState(true)
    end
    victim:throwAllCards("he")
    victim.hp, victim.maxHp = 12, 12
    local damage = {}
    local nextAlly = { ally, third }
    local name = "qiao__skill_wujin080_2"
    T.withSkillRequests(room, name, {
      askToChoosePlayers = function() return { table.remove(nextAlly, 1) } end,
      askToUseVirtualCard = function(_, actor, params)
        local target = actor == p and room.players[8] or victim
        if actor == p then target:throwAllCards("he") end
        local card = Fk:cloneCard("qiao__slash")
        card.skillName = name
        table.insert(damage, target.hp)
        return { from = actor, tos = { target }, card = card }
      end,
    }, function() Fk.skills[name]:onUse(room, { from = p, tos = { p }, cards = {} }) end)
    lu.assertEquals(#damage, 3)
    lu.assertEquals(damage[2] - damage[3], 2)
    lu.assertEquals(victim.hp, 7)
    lu.assertFalse(third.chained)
  end)
end

function Testqiao_buchen_upper:testMojunUseAndResponseKeepOriginalCardIdentity()
  play("em_qun006", function(room, p, ally, foe)
    local M = require "packages.qiao.pkg.qiao_buchen.upper.dongzhuo"
    room:setPlayerProperty(ally, "kingdom", "qun")
    M.sync(room)
    foe:throwAllCards("he")
    local slash, jink = give(room, p, "slash"), give(room, p, "jink")
    p:addToPile(M.pile, { slash.id, jink.id }, true, M.source)
    lu.assertTrue(table.contains(ally:getHandlyIds(), slash.id))
    room:responseCard { from = ally, card = jink }
    lu.assertEquals(room:getCardArea(jink.id), Card.DiscardPile)
    local hp = foe.hp
    room:useCard { from = ally, card = slash, tos = { foe }, extraUse = true }
    lu.assertEquals(foe.hp, hp - 1)
    lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
  end)
end

function Testqiao_buchen_upper:testDaoyunRequiresPositiveCostAndFixesOneDirection()
  play("wei086", function(room, p, adjacent, far)
    room:setPlayerProperty(adjacent, "kingdom", "shu")
    room:setPlayerProperty(far, "kingdom", "shu")
    local id = give(room, p, "jink").id
    local sk = Fk.skills["qiao__skill_wei086_2"]
    lu.assertFalse(sk:targetFilter(p, adjacent, {}, {}))
    lu.assertTrue(sk:targetFilter(p, far, {}, {}))
    T.withSkillRequests(room, sk.name, {
      askToDiscard = function(_, who, args)
        lu.assertEquals(args.min_num, 1)
        room:throwCard(id, sk.name, who, who)
        return { id }
      end,
    }, function() sk:onUse(room, { from = p, tos = { far }, cards = {} }) end)
    lu.assertEquals(p:distanceTo(far), 1)
    lu.assertEquals(far:distanceTo(p), 2)
  end)
end

function Testqiao_buchen_upper:testYichiTiedPointsOfDifferentColorsStillDraw()
  play("han042", function(room, p, to)
    p:throwAllCards("h")
    to:throwAllCards("h")
    give(room,p,"slash",Card.Heart)
    give(room,to,"jink",Card.Spade)
    p.hp,to.hp=2,3
    Fk.skills["qiao__skill_han042_2"]:onUse(room,{from=p,tos={to},cards={}})
    lu.assertEquals(p:getHandcardNum(),1)
    lu.assertTrue(to:isKongcheng())
  end)
end

function Testqiao_buchen_upper:testXibieRequiresLethalDamageToAnotherAlly()
  play("shu017", function(room,p,to)
    T.installDualGenerals(room,p,{main="qiao_test__shu_1",deputy="qiao_heg__shu017",kingdom="shu"})
    room:setPlayerProperty(to,"kingdom","shu")
    local calls=0
    to.hp=3
    T.withSkillRequests(room,"qiao__skill_shu017_2",{
      askToSkillInvoke=function() calls=calls+1 return true end,
    },function()
      room:damage{to=to,damage=1}
      lu.assertEquals(calls,0)
      room:damage{to=to,damage=2}
      lu.assertEquals(to.hp,2)
      lu.assertEquals(calls,1)
    end)
  end)
end

function Testqiao_buchen_upper:testHejiAcceptsPhysicalRedSlashAndRejectsConvertedOrSelf()
  play("wu086",function(room,p,to,from)
    local calls=0
    local sk="qiao__skill_wu086_1"
    local red=give(room,from,"slash")
    local converted=Fk:cloneCard("qiao__slash")
    converted:addSubcard(red)
    T.withSkillRequests(room,sk,{askToUseCard=function(_,who,params)
      lu.assertIs(who,p)
      lu.assertEquals(params.extra_data.exclusive_targets,{to.id})
      calls=calls+1
    end},function()
      for _,row in ipairs({{converted,to},{red,p},{red,to}}) do
        room.logic:trigger(fk.CardUseFinished,from,UseCardData:new{from=from,card=row[1],tos={row[2]}})
      end
    end)
    lu.assertEquals(calls,1)
  end)
end

function Testqiao_buchen_upper:testYueyuanNoTargetsAndTwoTargets()
  play("hanjin057",function(room,p,first,second)
    local sk="qiao__skill_hanjin057_1"
    local count=0
    T.withSkillRequests(room,sk,{
      askToChoosePlayers=function(_,who,args)
        count=count+1
        lu.assertEquals(args.min_num,2)
        return {first,second}
      end,
    },function()
      for _,tos in ipairs({{}, {first,second}}) do
        room.logic:trigger(fk.CardUseFinished,p,UseCardData:new{
          from=p,card=Fk:cloneCard("qiao__slash"),tos=tos,extra_data={qiao_yueyuan=p.id},
        })
      end
    end)
    lu.assertEquals(count,1)
    lu.assertTrue(first:isRemoved())
    lu.assertTrue(second:isRemoved())
  end)
end

function Testqiao_buchen_upper:testMojunOptionsAreConsumedAcrossDifferentAllies()
  play("em_qun006",function(room,p,a,b)
    local M=require "packages.qiao.pkg.qiao_buchen.upper.dongzhuo"
    for _,to in ipairs({a,b}) do room:setPlayerProperty(to,"kingdom","qun") end
    M.sync(room)
    for _,to in ipairs(room.players) do to.hp,to.maxHp=9,9 end
    local sk=Fk.skills[M.entry]
    local function activate(actor,choice)
      room.current,actor.phase=actor,Player.Play
      T.withSkillRequests(room,sk.name,{askToChoice=function(_,_,args)
        lu.assertTrue(table.contains(args.choices,choice))
        return choice
      end},function()
        T.withSkillRequests(room,choice,{
          askToDiscard=function() return {} end,
          askToUseCard=function() return nil end,
        },function() sk:onUse(room,{from=actor,tos={},cards={}}) end)
      end)
    end
    activate(a,"qiao__mojun_fencheng")
    lu.assertEquals(M.options(p),{"qiao__mojun_luanwu"})
    lu.assertFalse(M.canSacrifice(a))
    local hp=p.hp
    activate(b,"qiao__mojun_luanwu")
    lu.assertEquals(p.hp,hp-1)
    lu.assertFalse(M.canSacrifice(b))
    lu.assertEquals(M.options(p),{})
  end)
end

function Testqiao_buchen_upper:testHuanchaoCannotTakeExistingTrickUntilItReturnsOutsideGame()
  play("jin086",function(room,p,other,victim)
    room:setBanner("all_kingdoms",{"wu","wei","shu","qun","jin","han"})
    room:setPlayerProperty(victim,"kingdom","qun")
    local id=assert(table.find(room.void,function(i) return Fk:getCardById(i,true).name=="qiao__luanwu_chaos" end))
    room:obtainCard(other,id,true,fk.ReasonJustMove)
    local invokes=0
    T.withSkillRequests(room,"qiao__skill_jin086_1",{
      askToSkillInvoke=function() invokes=invokes+1 return true end,
    },function()
      room.logic:trigger(fk.Deathed,victim,{})
      lu.assertEquals(invokes,0)
      lu.assertEquals(room:getCardOwner(id).id,other.id)
      room:throwCard(id,"test",other,other)
      lu.assertEquals(room:getCardArea(id),Card.Void)
      room.logic:trigger(fk.Deathed,victim,{})
      lu.assertEquals(invokes,1)
      lu.assertEquals(room:getCardOwner(id).id,p.id)
      room:throwCard(id,"test",p,p)
      room.logic:trigger(fk.Deathed,victim,{})
      lu.assertEquals(invokes,1)
    end)
  end)
end

function Testqiao_buchen_upper:testFengyangPreventsOnlyFirstEquipmentLossForEachEnemy()
  play("wu086",function(room,p,ally,enemy)
    room:setPlayerProperty(ally,"kingdom","wu")
    room:setPlayerProperty(enemy,"kingdom","shu")
    local other=room.players[5]
    room:setPlayerProperty(other,"kingdom","wei")
    local id=give(room,ally,"crossbow").id
    room:moveCardIntoEquip(ally,id,"test",true,ally)
    room:throwCard(id,"test",ally,enemy)
    lu.assertEquals(room:getCardArea(id),Card.PlayerEquip)
    room:throwCard(id,"test",ally,other)
    lu.assertEquals(room:getCardArea(id),Card.PlayerEquip)
    room:throwCard(id,"test",ally,enemy)
    lu.assertEquals(room:getCardArea(id),Card.DiscardPile)
  end)
end

function Testqiao_buchen_upper:testKongyinRequiresEquipmentToEnterDiscardFromAnOwner()
  play("jinqun078",function(room,p,other)
    local id=give(room,other,"crossbow").id
    room:moveCardTo(id,Card.Processing,nil,fk.ReasonUse,"test")
    room:moveCardTo(id,Card.DiscardPile,nil,fk.ReasonUse,"test")
    lu.assertEquals(room:getCardArea(id),Card.DiscardPile)
    local nextId=give(room,other,"crossbow").id
    room:throwCard(nextId,"test",other,other)
    lu.assertEquals(room:getCardArea(nextId),Card.PlayerEquip)
    lu.assertEquals(room:getCardOwner(nextId).id,p.id)
  end)
end

function Testqiao_buchen_upper:testZhuhaiRequiresDiscardBeforeTargetCanPlayJink()
  play("shu017",function(room,p,to)
    local name="qiao__skill_shu017_1"
    local slash=Fk:cloneCard("qiao__slash")
    local function effect()
      return CardEffectData:new{card=slash,from=p,to=to,tos={to},extra_data={qiao_zhuhai=to.id}}
    end
    local prompts=0
    T.withSkillRequests(room,name,{askToDiscard=function()
      prompts=prompts+1
      if prompts==1 then return {} end
      local id=give(room,to,"jink").id
      room:throwCard(id,name,to,to)
      return {id}
    end},function()
      local first=effect()
      room.logic:trigger(fk.PreCardEffect,to,first)
      lu.assertTrue(first:isDisresponsive(to))
      local nextEffect=effect()
      room.logic:trigger(fk.PreCardEffect,to,nextEffect)
      lu.assertFalse(not not nextEffect:isDisresponsive(to))
      lu.assertEquals(prompts,2)
    end)
  end)
end

return { name = "qiao_buchen_upper" }
