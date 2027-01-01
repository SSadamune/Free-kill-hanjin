local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local client = __dofile("../../../tests/support/client_room.lua")
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local W = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local Y = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_yuanshao"
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_jin040"
Testziqiao_fa_lords_wqj = { setup = rooms.initZiqiaoRoom, tearDown = rooms.clearRoom }
local T = Testziqiao_fa_lords_wqj

local function scenario(kingdom, lord, fn)
  local done = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    fixture.installBlankGenerals(room,{kingdom,kingdom,kingdom,"wei","shu"})
    local owner = room.players[1]
    fixture.installDualGenerals(room,owner,{main = lord,deputy = "ziqiao_test__" .. kingdom .. "_2"})
    room.current, owner.phase = owner, Player.Play
    fn(room,table.unpack(room.players))
    done = true
  end)
  lu.assertTrue(done)
end

local function give(room,p,name)
  local card = room:printCard(name or "ziqiao__slash",Card.Spade,7)
  room:obtainCard(p,card,false,fk.ReasonJustMove)
  return card.id
end

local function reply(name, target, cards)
  return {card={skill=name,subcards=cards or {}},targets={target.id}}
end

function T:testBoatTakesDiscardThenReplacesMountAndHitsOnlyShortestPath()
  scenario("wu","ziqiao_heg__em_wu010",function(room,lord,mid,receiver,other)
    local boat = room:printCard(W.boat,Card.Diamond,13)
    room:moveCardTo(boat,Card.DiscardPile,nil,fk.ReasonPutIntoDiscardPile)
    local horse = room:printCard("ziqiao__zixing",Card.Diamond,13)
    room:moveCardIntoEquip(receiver,horse.id,"test",true,receiver)
    local name = "ziqiao__skill_em_wu010_2"
    lu.assertTrue(Fk.skills[name]:canUse(lord))
    room:handleUseCardReply(lord,reply(name,lord))
    lu.assertIs(room:getCardOwner(boat.id),lord)
    lord:setSkillUseHistory(name,0,Player.HistoryPhase)
    local hp, midHp, otherHp = receiver.hp,mid.hp,other.hp
    fixture.withSkillRequests(room,name,{
      askToChoosePlayers=function(_,who,args)
        lu.assertIs(who,lord)
        lu.assertTrue(table.contains(args.targets,mid))
        lu.assertFalse(table.contains(args.targets,other))
        return {mid}
      end,
    },function() room:handleUseCardReply(lord,reply(name,receiver)) end)
    lu.assertEquals(room:getCardArea(horse.id),Card.DiscardPile)
    lu.assertIs(room:getCardOwner(boat.id),receiver)
    lu.assertEquals({receiver.hp,mid.hp,other.hp},{hp-1,midHp-1,otherHp})
  end)
end

function T:testWuAllyDiscardsTwoWoodAtOnceAndDrawsTwo()
  scenario("wu","ziqiao_heg__em_wu010",function(room,lord,ally)
    local wood = {give(room,lord,"ziqiao__crossbow"),give(room,lord,"ziqiao__blade")}
    lord:addToPile(W.pile,wood,true,W.source)
    local before = ally:getHandcardNum()
    fixture.withSkillRequests(room,"fa_test_discard",{
      askToChooseCards=function(_,who,args)
        lu.assertIs(who,ally)
        lu.assertTrue(table.contains(args.flag.card_data[#args.flag.card_data][2],wood[1]))
        return wood
      end
    },function()
      room:askToDiscard(ally,{min_num=2,max_num=2,include_equip=false,skill_name="fa_test_discard",cancelable=false})
    end)
    lu.assertEquals(#lord:getPile(W.pile),0)
    lu.assertEquals(room:getCardArea(wood[2]),Card.DiscardPile)
    lu.assertEquals(ally:getHandcardNum(),before+2)
  end)
end

function T:testOrdinaryDiscardUsesOnlyOneHandSlotWhileCostCanAddWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, ally)
    ally:throwAllCards("he")
    local first = give(room, lord, "ziqiao__crossbow")
    local second = give(room, lord, "ziqiao__blade")
    lord:addToPile(W.pile, {first, second}, true, W.source)
    local params = {discard_mode = "effect", min_num = 2, max_num = 2, cancelable = false,
      skill_name = "fa_test_discard"}

    lu.assertEquals(room:askToDiscard(ally, params), {})
    lu.assertEquals(lord:getPile(W.pile), {first, second})

    local hand = give(room, ally, "ziqiao__jink")
    fixture.withSkillRequests(room, params.skill_name, {
      askToChooseCards = function(_, who, args)
        lu.assertIs(who, ally)
        lu.assertEquals({args.min, args.max}, {1, 1})
        return {first}
      end,
    }, function() lu.assertEquals(room:askToDiscard(ally, params), {first}) end)
    lu.assertEquals(room:getCardArea(hand), Card.PlayerHand)
    lu.assertEquals(room:getCardArea(first), Card.DiscardPile)

    ally:throwAllCards("h")
    params.discard_mode = "cost"
    lu.assertFalse(Discard.check(ally, params).executable)
    lu.assertEquals(room:askToDiscard(ally, params), {})
    lu.assertEquals(lord:getPile(W.pile), {second})

    give(room, ally, "ziqiao__jink")
    lu.assertTrue(Discard.check(ally, params).executable)
    lu.assertEquals(#room:askToDiscard(ally, params), 2)
    lu.assertEquals(lord:getPile(W.pile), {})
  end)
end

function T:testOrdinaryDiscardCannotFillEquipmentSlotWithSecondWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, ally)
    ally:throwAllCards("he")
    local first = give(room, lord, "ziqiao__crossbow")
    local second = give(room, lord, "ziqiao__blade")
    lord:addToPile(W.pile, {first, second}, true, W.source)
    local hand = give(room, ally, "ziqiao__jink")
    local equip = room:printCard("ziqiao__zixing", Card.Diamond, 13).id
    room:moveCardIntoEquip(ally, equip, "test", true, ally)
    local params = {min_num = 2, max_num = 2, include_equip = true, cancelable = false,
      discard_mode = "effect", skill_name = "fa_test_discard"}

    fixture.withSkillRequests(room, params.skill_name, {
      askToPoxi = function(_, who, args)
        lu.assertIs(who, ally)
        local method = Fk.poxi_methods[args.poxi_type]
        lu.assertFalse(method.card_filter(second, {first}, args.data, args.extra_data))
        lu.assertFalse(method.card_filter(hand, {first}, args.data, args.extra_data))
        lu.assertTrue(method.card_filter(equip, {first}, args.data, args.extra_data))
        return {first, second}
      end,
    }, function()
      lu.assertItemsEquals(room:askToDiscard(ally, params), {first, equip})
    end)
    lu.assertEquals(lord:getPile(W.pile), {second})
    lu.assertEquals(room:getCardArea(hand), Card.PlayerHand)
  end)
end

function T:testDiscardingFromActualHandAreaDoesNotOfferWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, ally)
    ally:throwAllCards("he")
    local hand = give(room, ally, "ziqiao__jink")
    local wood = give(room, lord, "ziqiao__crossbow")
    lord:addToPile(W.pile, wood, true, W.source)
    Quan.discardOnePerArea(room, ally, "fa_test_discard")
    lu.assertEquals(lord:getPile(W.pile), {wood})
    lu.assertEquals(room:getCardArea(hand), Card.DiscardPile)
    lu.assertEquals(ally:getHandcardNum(), 0)
  end)
end

function T:testHuozhongPaysOneHandAndOneWoodDuringDamage()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, ally, victim)
    local name = "ziqiao__skill_han034_1"
    room:handleAddLoseSkills(victim, name)
    ally:throwAllCards("h")
    victim:throwAllCards("he")
    local wood = give(room, lord, "ziqiao__crossbow")
    lord:addToPile(W.pile, wood, true, W.source)
    local hand = give(room, ally, "ziqiao__jink")
    local hp = victim.hp
    local offered = false
    fixture.withSkillRequests(room, name, {
      askToChooseCards = function(_, who, params)
        lu.assertIs(who, ally)
        lu.assertEquals(params.flag.card_data, {{"$Hand", {hand}}, {W.pile, {wood}}})
        offered = true
        return {hand, wood}
      end,
    }, function() room:damage{from = ally, to = victim, damage = 1} end)
    lu.assertTrue(offered)
    lu.assertEquals(victim.hp, hp - 2)
    lu.assertEquals(room:getCardArea(hand), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(ally:getHandcardNum(), 2)
  end)
end

function T:testSameQunAllianceUsesShiziAndRestrictsOnlyTheGiver()
  scenario("qun","ziqiao_heg__em_qun004",function(room,lord,ally,third)
    local id = give(room,lord,"ziqiao__shenshou_sizhao")
    local ordinary = give(room,lord,"ziqiao__crossbow")
    room:handleAddLoseSkills(lord,"ziqiao__alliance")
    local before = lord:getHandcardNum()
    client.run(room,function(players)
      local me = players[1]
      local sk = Fk.skills["ziqiao__alliance"]
      lu.assertTrue(sk:cardFilter(me,ordinary,{}))
      lu.assertTrue(sk:targetFilter(me,players[2],{},{id}))
      lu.assertTrue(Y.eligible(players[3]))
    end)
    room:handleUseCardReply(lord,reply("ziqiao__alliance",ally,{id}))
    lu.assertIs(room:getCardOwner(id),ally)
    lu.assertEquals(lord:getHandcardNum(),before+1)
    lu.assertEquals(lord:getMark(Y.restricted),1)
    lu.assertTrue(lord:prohibitUse(Fk:cloneCard("ziqiao__fight_together")))
    lu.assertFalse(lord:prohibitUse(Fk:cloneCard("ziqiao__fire_attack")))
    lu.assertEquals(third:getMark(Y.restricted),0)
  end)
end

function T:testQuanyuPortraitKeepsOriginalCardCountDuringThePhase()
  scenario("jin", J.lord, function(room, lord, a, b, c)
    local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local first, second, third = give(room, a, "ziqiao__jink"), give(room, b, "ziqiao__slash"), give(room, c, "ziqiao__peach")
    local selected = { [a.id] = first, [b.id] = second, [c.id] = third }
    local mark = "ziqiao_quanyu_cost-phase"
    local function entry(player)
      return table.find(status.forPlayer(player), function(state) return state.id == mark end)
    end
    room:setTag(J.count, 2)
    fixture.withSkillRequests(room, J.flag, {
      askToChoosePlayers = function() return { a, b, c } end,
      askToChooseCard = function(_, _, params) return selected[params.target.id] end,
    }, function() room.logic:trigger(fk.EventPhaseStart, lord, { phase = Player.Play }) end)
    lu.assertItemsEquals(lord:getTableMark(J.shown), { first, second, third })
    local before = entry(lord)
    lu.assertEquals(before.displayTitle, "权欲")
    lu.assertEquals(before.value, "3")
    lu.assertStrContains(before.description, "♠7【闪】")
    room:throwCard(first, "test", lord, lord)
    lu.assertEquals(entry(lord), before)
    client.run(room, function(players)
      local target = players[lord.seat]
      lu.assertEquals(entry(target), before)
      target:setMark(J.shown, { first, second })
      lu.assertEquals(entry(target).value, "3")
      lu.assertEquals(entry(target).description, "本出牌阶段结束时，若手牌中仍有因此获得的牌，失去1点体力。")
      target:setMark(mark, 0)
      lu.assertNil(entry(target))
    end)
  end)
end

function T:testQuanyuShowsAndCountsWanweiReplacement()
  scenario("jin", J.lord, function(room, lord, a, b, target, bian)
    fixture.installDualGenerals(room, bian, { main = "ziqiao_heg__wei022", deputy = "ziqiao_test__wei_2" })
    local original = give(room, target, "ziqiao__jink")
    local replacement = give(room, bian, "ziqiao__peach")
    FkTest.setNextReplies(bian, { FkTest.ReplyChooseCards({ replacement }) })
    fixture.withSkillRequests(room, J.flag, {
      askToChoosePlayers = function() return { target } end,
      askToChooseCard = function() return original end,
    }, function() room.logic:trigger(fk.EventPhaseStart, lord, { phase = Player.Play }) end)
    lu.assertIs(room:getCardOwner(original), target)
    lu.assertIs(room:getCardOwner(replacement), lord)
    lu.assertEquals(lord:getTableMark(J.shown), { replacement })
    local hp = lord.hp
    room.logic:trigger(fk.EventPhaseEnd, lord, { phase = Player.Play })
    lu.assertEquals(lord.hp, hp - 1)
  end)
end

function T:testShiluCountsRealDiscardsAndLeavesWinnersOwnCards()
  scenario("jin",J.lord,function(room,lord,a,b,original)
    local banner = give(room,original,"ziqiao__zouyu_fan")
    local own, lower = {give(room,a),give(room,a,"ziqiao__strengthen_state")},{give(room,b)}
    local name = "ziqiao__skill_em_jin040_2"
    local offers = {}
    fixture.withSkillRequests(room,name,{
      askToDiscard=function(self,who,params)
        table.insert(offers,who.id)
        lu.assertTrue(params.skip)
        return who == a and own or who == b and lower or {}
      end
    },function() room:throwCard(banner,"test",original,original) end)
    lu.assertFalse(table.contains(offers,original.id))
    lu.assertIs(room:getCardOwner(banner),a)
    lu.assertIs(room:getCardOwner(lower[1]),a)
    lu.assertEquals(room:getCardArea(own[1]),Card.DiscardPile)
    lu.assertEquals(room:getCardArea(own[2]),Card.Void)
  end)
end

function T:testOrdinaryAllianceStillDrawsForForeignTargetAndStopsIfShownCardMoved()
  scenario("qun","ziqiao_heg__em_qun004",function(room,lord,ally,_,foreign)
    room:handleAddLoseSkills(lord,"ziqiao__alliance")
    local first = give(room,lord,"ziqiao__crossbow")
    local n=lord:getHandcardNum()
    room:handleUseCardReply(lord,reply("ziqiao__alliance",foreign,{first}))
    lu.assertIs(room:getCardOwner(first),foreign)
    lu.assertEquals(lord:getHandcardNum(),n)
    lu.assertEquals(lord:getMark(Y.restricted),0)

    lord:setSkillUseHistory("ziqiao__alliance",0,Player.HistoryPhase)
    local second=give(room,lord,"ziqiao__crossbow")
    local beforeTarget=foreign:getHandcardNum()
    n=lord:getHandcardNum()
    local show=room.showCards
    function room:showCards(ids,from,...)
      show(self,ids,from,...)
      if from==lord and table.contains(ids,second) then
        self:obtainCard(ally,second,true,fk.ReasonPrey,ally,"test")
      end
    end
    local ok,err=pcall(room.handleUseCardReply,room,lord,reply("ziqiao__alliance",foreign,{second}))
    room.showCards=show
    assert(ok,err)
    lu.assertIs(room:getCardOwner(second),ally)
    lu.assertEquals(foreign:getHandcardNum(),beforeTarget)
    lu.assertEquals(lord:getHandcardNum(),n-1)
  end)
end

function T:testFiveDrawsCanTurnThenNextFiveExchangeOnlyTheTwoMains()
  scenario("jin",J.lord,function(room,lord,actor)
    room.current,actor.phase=actor,Player.Play
    local initial = actor.general
    lu.assertFalse(Exchange.validate(room,{player=actor},{player=lord}))
    local choices = {"ziqiao_lijie_turn","ziqiao_lijie_swap"}
    fixture.withSkillRequests(room,J.lijie,{
      askToChoice=function(_,who,args)
        lu.assertIs(who,actor)
        local choice=table.remove(choices,1)
        lu.assertTrue(table.contains(args.choices,choice))
        return choice
      end
    },function()
      actor:drawCards(2,"test")
      actor:drawCards(3,"test")
      lu.assertFalse(actor.faceup)
      lu.assertEquals(actor:getMark("ziqiao_lijie_draw-turn"),2)
      actor:drawCards(3,"test")
    end)
    lu.assertEquals(choices,{})
    lu.assertEquals({actor.general,lord.general},{J.lord,initial})
    lu.assertEquals(room:getTag(J.count),1)
    lu.assertTrue(actor:hasShownSkill(J.flag))
    lu.assertFalse(lord:hasShownSkill(J.flag))
  end)
end

local function checkZhengjingMove(timeout)
  local done = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    fixture.installBlankGenerals(room, {"wu","wei","wu","qun","wei","jin","han","shu"})
    local other, winner, lord = table.unpack(room.players)
    for _, p in ipairs(room.players) do p:throwAllCards("h") end
    fixture.installDualGenerals(room, lord, { main = "ziqiao_heg__em_wu010", deputy = "ziqiao_heg__wu028", kingdom = "wu" })
    fixture.installDualGenerals(room, winner, { main = "ziqiao_heg__wu006", deputy = "ziqiao_heg__wu015b", kingdom = "wu" })
    room.current, lord.phase = lord, Player.Play
    local low = room:printCard("ziqiao__peach", Card.Heart, 7)
    room:obtainCard(lord, low, false, fk.ReasonJustMove)
    room:obtainCard(winner, room:printCard("ziqiao__peach", Card.Heart, 8), false, fk.ReasonJustMove)
    local crossbow = room:printCard("ziqiao__crossbow", Card.Spade, 2)
    local armour = room:printCard("ziqiao__eight_diagram", Card.Spade, 2)
    room:moveCardIntoEquip(lord, crossbow.id, "test", true, lord)
    room:moveCardIntoEquip(other, armour.id, "test", true, other)
    winner.serverplayer:setState(fk.Player_Robot)
    local name, asked = "ziqiao__skill_em_wu010_3", false
    fixture.withSkillRequests(room, "choose_players_to_move_card_in_board", {
      askToUseActiveSkill = function(self, who, args, original)
        asked = true
        lu.assertIs(who, winner)
        lu.assertFalse(args.cancelable)
        if timeout then return false end
        local ok, result = original(self, who, args)
        lu.assertTrue(ok)
        lu.assertIs(result.targets[1], lord)
        return ok, result
      end,
    }, function() room:handleUseCardReply(lord, reply(name, winner, {low.id})) end)
    lu.assertTrue(asked)
    lu.assertIs(room:getCardOwner(armour.id), other)
    lu.assertEquals(room:getCardArea(crossbow.id), Card.PlayerEquip)
    lu.assertFalse(room:getCardOwner(crossbow.id) == lord)
    done = true
  end)
  lu.assertTrue(done)
end

function T:testZhengjingRobotChoosesLosingThirdSeat()
  checkZhengjingMove(false)
end

function T:testZhengjingTimeoutCannotMoveFirstSeatsArmour()
  checkZhengjingMove(true)
end

function T:testZhengjingComparesOneHandCardAgainstEachEqualHpOpponent()
  scenario("wu","ziqiao_heg__em_wu010",function(room,lord,_,_,low,tie,high)
    local name = "ziqiao__skill_em_wu010_3"
    local function fixedHand(who,n)
      who:throwAllCards("h")
      local c=room:printCard("ziqiao__slash",Card.Club,n)
      room:obtainCard(who,c,false,fk.ReasonJustMove)
      return c.id
    end
    local own = fixedHand(lord,9)
    fixedHand(low,5)
    fixedHand(tie,12)
    fixedHand(high,13)
    low.hp, tie.hp, high.hp = 3,3,3
    lord:addToPile(W.pile,give(room,lord,"ziqiao__blade"),true,W.source)
    local a = room:printCard("ziqiao__crossbow",Card.Club,1)
    local b = room:printCard("ziqiao__blade",Card.Spade,5)
    room:moveCardIntoEquip(low,a.id,"test",true,low)
    room:moveCardIntoEquip(lord,b.id,"test",true,lord)
    local movers={}
    fixture.withSkillRequests(room,name,{
      askToChooseToMoveCardInBoard=function(_,who,args)
        table.insert(movers,who.id)
        if who==lord then return {low,tie} end
        lu.assertIs(who,high)
        return {lord,low}
      end,
      askToChooseCards=function(_,who) return {who==lord and a.id or b.id} end,
    },function()
      room:handleUseCardReply(lord,{card={skill=name,subcards={own}},targets={low.id,tie.id,high.id}})
    end)
    lu.assertEquals(movers,{lord.id,high.id})
    lu.assertIs(room:getCardOwner(a.id),tie)
    lu.assertIs(room:getCardOwner(b.id),low)
  end)
end

function T:testJunshiGrantsLuanjiOnTiedFactionTotalsAndRemovesItsOwnSourceAtTurnEnd()
  scenario("qun","ziqiao_heg__em_qun004",function(room,lord,ally,_,enemy)
    for _,p in ipairs(room.players) do p:throwAllCards("h") end
    for i=1,2 do give(room,lord); give(room,ally) end
    for i=1,4 do give(room,enemy) end
    local granted="ziqiao__skill_qun004_1"
    local name="ziqiao__skill_em_qun004_3"
    local finished = false
    local turn=GameEvent.Turn:create(TurnData:new(lord,"game_rule",{}))
    function turn:main()
      lord.phase=Player.Play
      fixture.withSkillRequests(room,name,{askToSkillInvoke=function() return true end},function()
        room.logic:trigger(fk.EventPhaseStart,lord,PhaseData:new{who=lord,phase=Player.Play,reason="game_rule"})
      end)
      lu.assertTrue(lord:hasSkill(granted))
      give(room,enemy)
      lu.assertTrue(lord:hasSkill(granted))
      finished = true
    end
    turn:exec()
    lu.assertTrue(finished)
    lu.assertFalse(lord:hasSkill(granted))
  end)
end

function T:testJinBannerReplacesTheRealKillPunishment()
  scenario("jin",J.lord,function(room,lord,killer,victim)
    local held=give(room,killer)
    local before=killer:getHandcardNum()
    room:killPlayer{who=victim,killer=killer}
    lu.assertTrue(victim.dead)
    lu.assertIs(room:getCardOwner(held),killer)
    lu.assertEquals(killer:getHandcardNum(),before+3)
    lu.assertTrue(J.reward(room,victim,killer))
    lu.assertFalse(J.reward(room,lord,killer))
  end)
end

function T:testBafangClientSelectsOneEquipForFireAttackAndOtherTiersStayAvailable()
  scenario("qun","ziqiao_heg__em_qun004",function(room,lord,enemy)
    local ids = {}
    for i=1,4 do table.insert(ids,give(room,lord,"ziqiao__crossbow")) end
    lu.assertTrue(lord:hasSkill(Y.entry))
    local chosen
    client.run(room,function(players)
      local me = players[1]
      local ui = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
      local h = ui.request_handlers.PlayCard:new(me)
      h:setup()
      lu.assertTrue(h:skillButtonValidity(Y.entry))
      h:selectSkill(Y.entry,{selected=true})
      local options=h.scene:getAllItems("Interaction")["1"].spec.choices
      for _,name in ipairs(Y.results) do
        lu.assertEquals(table.contains(options,name),me:canUse(Fk:cloneCard(name)))
      end
      lu.assertTrue(h:cardValidity(ids[1]))
      h:update("CardItem",ids[1],"click",{selected=true})
      lu.assertTrue(h:targetValidity(enemy.id))
      h:update("Photo",enemy.id,"click",{selected=true})
      lu.assertTrue(h:feasible())
      local notify = ClientInstance.notifyUI
      ClientInstance.notifyUI = function(_,command,data) if command=="ReplyToServer" then chosen=data end end
      h:doOKButton()
      ClientInstance.notifyUI=notify
      h:_finish()
    end)
    local before=room.logic.current_event_id
    room:handleUseCardReply(lord,chosen)
    local uses=room.logic:getEventsByRule(GameEvent.UseCard,2,function(e)
      return e.data.from==lord and e.data.card.name==Y.results[1]
        and table.contains(e.data.card.skillNames,Y.entry)
    end,before)
    lu.assertEquals(#uses,1)
    lu.assertEquals(room:getCardArea(ids[1]),Card.DiscardPile)
    lu.assertEquals(lord:getMark("ziqiao_bafang_1-turn"),1)
    lu.assertEquals(lord:getMark("ziqiao_bafang_2-turn"),0)
    lu.assertEquals(lord:getMark("ziqiao_bafang_3-turn"),0)
  end)
end

function T:testNestedUseOrderAndConsecutiveMarksStartFreshInTheNextTurn()
  scenario("jin",J.lord,function(room,lord,actor,other)
    local function slash(to)
      local card=Fk:cloneCard("ziqiao__slash")
      room:useCard{from=actor,tos={to},card=card,extraUse=true,nullifiedTargets={to}}
    end
    local function runTurn(body)
      room.current=actor
      local completed=false
      local turn=GameEvent.Turn:create(TurnData:new(actor,"game_rule",{}))
      function turn:main()
        actor.phase=Player.Play
        body()
        completed=true
      end
      turn:exec()
      lu.assertTrue(completed)
    end
    local offers=0
    fixture.withSkillRequests(room,J.lijie,{askToChoice=function()
      offers=offers+1
      return "ziqiao_lijie_turn"
    end},function()
      runTurn(function()
        actor:drawCards(1,"test")
        slash(lord)
        -- 先对君用牌，随后对别人用牌并在其结算中再对君用。此时只有一张连续记录。
        local trigger=room.logic.trigger
        local inserted=false
        function room.logic:trigger(event,target,data,...)
          local ret=trigger(self,event,target,data,...)
          if event==fk.CardUsing and target==actor and data:hasTarget(other) and not inserted then
            inserted=true
            slash(lord)
          end
          return ret
        end
        local ok,err=pcall(slash,other)
        room.logic.trigger=trigger
        assert(ok,err)
        lu.assertTrue(inserted)
        lu.assertEquals(offers,0)
        lu.assertEquals(actor:getMark("ziqiao_lijie_uses-turn"),1)
        actor:drawCards(3,"test")
      end)
      runTurn(function()
        actor:drawCards(1,"test")
        slash(lord)
        lu.assertEquals(offers,0)
        slash(lord)
        lu.assertEquals(offers,1)
      end)
    end)
  end)
end

function T:testDiscardedWoodSkipsKongyinAndStillDrawsIfMovedAfterDiscard()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, collector)
    -- 1. 大旗上的“薪”属于私人牌堆而非角色手牌/装备区，向秀〖空吟〗不得触发
    local wood = give(room, lord, "ziqiao__crossbow")
    lord:addToPile(W.pile, wood, true, W.source)
    room:handleAddLoseSkills(collector, "ziqiao__skill_jinqun078_1")
    local before = payer:getHandcardNum()
    room:throwCard(wood, "test_wood_payment", payer, payer)
    lu.assertEquals(collector:getEquipments(Card.SubtypeWeapon), {})
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(payer:getHandcardNum(), before + 2)

    -- 2. “薪”弃入弃牌堆后若随即被其他效果移离弃牌堆，支付者仍按实际弃置摸两张
    local wood2 = give(room, lord, "ziqiao__blade")
    lord:addToPile(W.pile, wood2, true, W.source)
    local snatched = false
    local trigger = room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      local ret = trigger(self, timing, target, data, ...)
      if timing == fk.AfterCardsMove and not snatched and room:getCardArea(wood2) == Card.DiscardPile then
        snatched = true
        room:obtainCard(collector, wood2, true, fk.ReasonPrey, collector, "test_snatch_wood")
      end
      return ret
    end
    local before2 = payer:getHandcardNum()
    local ok, err = pcall(room.throwCard, room, wood2, "test_wood_payment2", payer, payer)
    room.logic.trigger = trigger
    assert(ok, err)
    lu.assertTrue(snatched)
    lu.assertIs(room:getCardOwner(wood2), collector)
    lu.assertEquals(payer:getHandcardNum(), before2 + 2)
  end)
end

function T:testCancelledWoodDoesNotRewardMixedPayment()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer)
    local hand, wood = give(room, payer), give(room, lord, "ziqiao__blade")
    lord:addToPile(W.pile, wood, true, W.source)
    local cancelled = false
    local trigger = room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      if timing == fk.BeforeCardsMove and table.find(data, function(move)
        return move.skillName == "test_cancelled_wood"
      end) then
        room:cancelMove(data, {wood})
        cancelled = true
      end
      return trigger(self, timing, target, data, ...)
    end
    local before = payer:getHandcardNum()
    local ok, err = pcall(room.throwCard, room, {hand, wood}, "test_cancelled_wood", payer, payer)
    room.logic.trigger = trigger
    assert(ok, err)
    lu.assertTrue(cancelled)
    lu.assertEquals(lord:getPile(W.pile), {wood})
    lu.assertEquals(room:getCardArea(hand), Card.DiscardPile)
    lu.assertEquals(payer:getHandcardNum(), before - 1)
  end)
end

function T:testFangzhuOffersFourCardsWithThreeOwnAndOneWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, caopi)
    local name = "ziqiao__skill_wei014_2"
    room:handleAddLoseSkills(caopi, name)
    payer:throwAllCards("he")
    give(room, payer)
    local wood = give(room, lord, "ziqiao__crossbow")
    lord:addToPile(W.pile, wood, true, W.source)
    local offered = false
    fixture.withSkillRequests(room, name, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return {payer} end,
      askToChooseCards = function(_, who, params)
        lu.assertIs(who, payer)
        lu.assertEquals(params.flag.card_data[2], {W.pile, {wood}})
        offered = true
        return table.connect(payer:getCardIds("h"), {wood})
      end,
    }, function() room:damage{from = payer, to = caopi, damage = 1} end)
    lu.assertTrue(offered)
    lu.assertTrue(payer.faceup)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
  end)
end

function T:testDimengSelectsAndPaysMixedWoodCost()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, lusu, first, second)
    local name = "ziqiao__skill_wu014_2"
    room:handleAddLoseSkills(lusu, name)
    room.current, lusu.phase = lusu, Player.Play
    for _, p in ipairs({lusu, first, second}) do p:throwAllCards("he") end
    local hand, wood = give(room, lusu), give(room, lord, "ziqiao__crossbow")
    lord:addToPile(W.pile, wood, true, W.source)
    give(room, first)
    give(room, first)
    client.run(room, function(players)
      local me, sk = players[lusu.seat], Fk.skills[name]
      lu.assertTrue(sk:cardFilter(me, hand, {}, {}))
      lu.assertTrue(sk:cardFilter(me, wood, {hand}, {}))
      lu.assertTrue(table.contains(sk:getPile(me), wood))
      lu.assertTrue(sk:targetFilter(me, players[second.seat], {players[first.seat]}, {hand, wood}))
    end)
    room:handleUseCardReply(lusu, {card = {skill = name, subcards = {hand, wood}}, targets = {first.id, second.id}})
    lu.assertEquals({first:getHandcardNum(), second:getHandcardNum()}, {0, 2})
    lu.assertEquals({room:getCardArea(hand), room:getCardArea(wood)}, {Card.DiscardPile, Card.DiscardPile})
    lu.assertEquals(lusu:getHandcardNum(), 2)
  end)
end

function T:testLuanchangCannotReplaceWithProtectedTreasure()
  scenario("qun", "ziqiao_heg__em_qun006", function(room, lord, sunquan)
    fixture.installDualGenerals(room, sunquan, {main = "ziqiao_heg__em_wu001", deputy = "ziqiao_test__wu_2"})
    local treasure = room:printCard("ziqiao__xuehai_mowangzun", Card.Heart, 2).id
    local old = room:printCard("ziqiao__bronze_sparrow", Card.Heart, 2).id
    room:moveCardTo(old, Card.PlayerEquip, lord, fk.ReasonJustMove)
    room:moveCardTo(treasure, Card.PlayerEquip, sunquan, fk.ReasonJustMove)
    lord.phase = Player.Start
    fixture.withSkillRequests(room, "ziqiao__skill_em_qun006_2", {askToSkillInvoke = function() return true end},
      function() room.logic:trigger(fk.EventPhaseStart, lord, {phase = Player.Start}) end)
    lu.assertEquals(lord:getMark("ziqiao_luanchang_active"), 1)
    lu.assertEquals(lord:getEquipments(Card.SubtypeTreasure), {old})
    lu.assertEquals(sunquan:getEquipments(Card.SubtypeTreasure), {treasure})
  end)
end

local function addWood(room, lord, name)
  local id = give(room, lord, name or "ziqiao__crossbow")
  lord:addToPile(W.pile, id, true, W.source)
  return id
end

function T:testThreatenEmperorPaysWithWoodAtTurnEnd()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer)
    payer:throwAllCards("he")
    give(room, payer)
    local wood = addWood(room, lord)
    room.current = payer
    room:setPlayerMark(payer, "ziqiao__threaten_emperor-turn", 1)
    fixture.withSkillRequests(room, "ziqiao__threaten_emperor_skill", {
      askToChooseCards = function() return {wood} end,
    }, function() room.logic:trigger(fk.TurnEnd, payer, {}) end)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(payer:getHandcardNum(), 3)
    lu.assertEquals(#room.extra_turn_list, 1)
    lu.assertIs(room.extra_turn_list[1].who, payer)
  end)
end

function T:testPingjiangCanPreventDamageWithOnlyWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, wuyan, ally, enemy)
    local name = "ziqiao__skill_wujin080_1"
    room:handleAddLoseSkills(wuyan, name)
    wuyan:throwAllCards("he")
    local wood, hp = addWood(room, lord), ally.hp
    fixture.withSkillRequests(room, name, {askToChooseCards = function() return {wood} end},
      function() room:damage{from = enemy, to = ally, damage = 1} end)
    lu.assertEquals(ally.hp, hp)
    lu.assertTrue(ally.chained)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(wuyan:getHandcardNum(), 2)
  end)
end

function T:testAxePaysOneHandAndOneWoodAfterJink()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, user, victim)
    user:throwAllCards("he")
    victim:throwAllCards("he")
    local axe = give(room, user, "ziqiao__axe")
    room:moveCardIntoEquip(user, axe, "test", true, user)
    local slash, hand = give(room, user), give(room, user, "ziqiao__peach")
    local wood, jink = addWood(room, lord), give(room, victim, "ziqiao__jink")
    local hp = victim.hp
    FkTest.setNextReplies(victim, {{card = jink}})
    fixture.withSkillRequests(room, "ziqiao__axe_skill", {askToChooseCards = function(_, _, params)
      local groups = params.flag.card_data
      lu.assertEquals(groups[1][2], {hand})
      lu.assertEquals(groups[2][2], {wood})
      return {hand, wood}
    end}, function() room:useCard{from = user, tos = {victim}, card = Fk:getCardById(slash)} end)
    lu.assertEquals(room:getCardArea(jink), Card.DiscardPile)
    lu.assertEquals(victim.hp, hp - 1)
    lu.assertEquals({room:getCardArea(hand), room:getCardArea(wood)}, {Card.DiscardPile, Card.DiscardPile})
    lu.assertEquals(room:getCardArea(axe), Card.PlayerEquip)
  end)
end

function T:testTribladeCanSelectWoodAfterLastHandSlash()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, user, victim, extra)
    user:throwAllCards("he")
    victim:throwAllCards("he")
    local weapon = give(room, user, "ziqiao__triblade")
    room:moveCardIntoEquip(user, weapon, "test", true, user)
    local slash, wood = give(room, user), addWood(room, lord)
    local hp = extra.hp
    fixture.withSkillRequests(room, "ziqiao__triblade_skill", {askToChooseCardsAndPlayers = function(_, who, params)
      lu.assertEquals(who:getHandcardNum(), 0)
      lu.assertTrue(table.contains(params.expand_pile or {}, wood))
      lu.assertTrue(table.contains(params.targets, extra))
      return {extra}, {wood}, true
    end}, function() room:useCard{from = user, tos = {victim}, card = Fk:getCardById(slash)} end)
    lu.assertEquals(extra.hp, hp - 1)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
  end)
end

function T:testYongliangImperialOrderOffersEquipmentWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, target, _, luzhi)
    target:throwAllCards("he")
    local wood = addWood(room, lord)
    local name = "ziqiao__skill_han015_1"
    room:handleAddLoseSkills(luzhi, name)
    room.current, luzhi.phase = luzhi, Player.Play
    local hp, cost = target.hp, give(room, luzhi)
    fixture.withSkillRequests(room, "ziqiao__imperial_order_skill", {
      askToChoice = function(_, _, params)
        lu.assertTrue(table.contains(params.choices, "imperial_order_discard"))
        return "imperial_order_discard"
      end,
      askToChooseCards = function() return {wood} end,
    }, function() room:handleUseCardReply(luzhi, reply(name, target, {cost})) end)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(target.hp, hp)
  end)
end

function T:testZhihengUsesWoodAndCountsOnlyRealHandForBonus()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, sunquan)
    local name = "ziqiao__skill_wu001_1"
    room:handleAddLoseSkills(sunquan, name)
    room.current, sunquan.phase = sunquan, Player.Play
    sunquan:throwAllCards("he")
    local hand, wood = give(room, sunquan), addWood(room, lord)
    client.run(room, function(players)
      local me, sk = players[sunquan.seat], Fk.skills[name]
      lu.assertTrue(table.contains(sk:getPile(me), wood))
      lu.assertTrue(sk:cardFilter(me, wood, {}, {}))
    end)
    room:handleUseCardReply(sunquan, FkTest.ReplyUseSkill(name, {}, {wood}))
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertTrue(table.contains(sunquan:getCardIds("h"), hand))
    lu.assertEquals(sunquan:getHandcardNum(), 4)
  end)
end

Testziqiao_fa_lords_wqj_metadata = {}

function Testziqiao_fa_lords_wqj_metadata:testAllPrintedLordSkillsCarryCompulsoryTag()
  local names = {}
  for id in pairs(Fk.skills) do
    if id:startsWith("ziqiao__skill_em_") and Fk:translate(":" .. id, "zh_CN"):startsWith("君主技") then
      table.insert(names, id)
    end
  end
  local originals = table.filter(names, function(id) return not id:find("_second_source", 1, true) end)
  lu.assertTrue(#originals >= 14)
  table.sort(names)
  local missing = table.filter(names, function(id) return not Fk.skills[id]:hasTag(Skill.Compulsory) end)
  lu.assertEquals(missing, {})
end

function T:testSharedPaymentIgnoresPriorDiscardAndCountsOnlyUncancelledCards()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, other)
    local discards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
    local opts = {include_equip = true, skill_name = "test_shared_partial"}
    local hand, wood = give(room, payer), addWood(room, lord)
    for _, pattern in ipairs({".|.|.|equip", ".|.|.|^hand"}) do
      lu.assertFalse(table.contains(discards.discardableCards(payer, {include_equip = true,
        pattern = pattern, skill_name = opts.skill_name}), wood))
    end
    lu.assertTrue(table.contains(discards.discardableCards(payer, {pattern = ".|.|.|^equip",
      skill_name = opts.skill_name}), wood))
    lu.assertEquals(discards.discardForCost(payer, {wood}, opts), 1)
    lord:addToPile(W.pile, wood, true, W.source)
    local before = payer:getHandcardNum()
    local trigger = room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      if timing == fk.BeforeCardsMove and table.find(data, function(move) return move.skillName == opts.skill_name end) then
        room:cancelMove(data, {wood})
      end
      return trigger(self, timing, target, data, ...)
    end
    local ok, paid = pcall(discards.discardForCost, payer, {hand, wood}, opts)
    room.logic.trigger = trigger
    assert(ok, paid)
    lu.assertEquals(paid, 1)
    lu.assertEquals(payer:getHandcardNum(), before - 1)
    lu.assertEquals(lord:getPile(W.pile), {wood})
    lu.assertEquals(discards.discardForCost(payer, {wood, wood}, opts), 0)
    lu.assertEquals(discards.discardForCost(payer, {give(room, other)}, opts), 0)
  end)
end

function T:testTieqiSparesSaotuoAndLeavesItsOptionalCaptureDeclinable()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, ally, _, victim)
    local tieqi = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.tieqi"
    tieqi.mark(room, lord, false)
    lu.assertTrue(lord:hasSkill(W.source))
    lu.assertFalse(lord:hasSkill("ziqiao__skill_em_wu010_2"))
    local equip = give(room, victim, "ziqiao__blade")
    room:moveCardIntoEquip(victim, equip, "test", true, victim)
    local offered = false
    fixture.withSkillRequests(room, W.source, {askToSkillInvoke = function(_, who)
      lu.assertIs(who, ally)
      offered = true
      return false
    end}, function() room:damage{from = ally, to = victim, damage = 1} end)
    lu.assertTrue(offered)
    lu.assertEquals(lord:getPile(W.pile), {})
    lu.assertEquals(room:getCardArea(equip), Card.PlayerEquip)
  end)
end

local function playWithWood(room, actor, name, cards, targets, wood)
  room.current, actor.phase = actor, Player.Play
  local chosen = client.confirmSelection(room, actor, {skill_name = name, extra_data = {}}, cards, targets,
    function(handler)
      lu.assertTrue(table.contains(Fk.skills[name]:getPile(handler.player), wood))
    end)
  room:handleUseCardReply(actor, chosen)
end

local function grantRetinue(actor, code)
  local instances = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
  instances.grant(actor, {general = "ziqiao_heg__retinue_" .. code, skill = "ziqiao__retinue_skill_" .. code, position = "main"})
end

function T:testFenxunPaysWithOnlyWoodThroughTheClient()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, actor, _, target)
    local name = "ziqiao__skill_wu016_2"
    room:handleAddLoseSkills(actor, name)
    actor:throwAllCards("he")
    local wood = addWood(room, lord)
    lu.assertEquals(actor:distanceTo(target), 2)
    playWithWood(room, actor, name, {wood}, {target}, wood)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(actor:getHandcardNum(), 2)
    lu.assertEquals(actor:distanceTo(target), 1)
  end)
end

function T:testFengmingSkipsTheEmptyActivatorAndDiscardsFromTheOtherTarget()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, actor, target)
    local name = "ziqiao__skill_wu023_1"
    room:handleAddLoseSkills(actor, name)
    room.current, actor.phase = actor, Player.Play
    actor:throwAllCards("he")
    target:throwAllCards("he")
    actor:setChainState(true)
    target:setChainState(true)
    local wood, hand = addWood(room, lord), give(room, target, "ziqiao__jink")
    local action = FkTest.ReplyUseSkill(name, {}, {})
    action.interaction_data = "ziqiao__skill_wu023_1-discard-all"
    fixture.withSkillRequests(room, name, {
      askToChooseCards = function() error("无自有牌的横置角色应跳过自弃") end,
      askToChooseCard = function(_, who, args)
        lu.assertIs(who, actor)
        lu.assertIs(args.target, target)
        return hand
      end,
    }, function() room:handleUseCardReply(actor, action) end)
    lu.assertEquals(room:getCardArea(hand), Card.DiscardPile)
    lu.assertEquals(lord:getPile(W.pile), {wood})
    lu.assertEquals(actor:getHandcardNum(), 0)
  end)
end

function T:testDaoyunSelectsWoodAndDistantEnemyTogether()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, actor, _, enemy)
    local name = "ziqiao__skill_wei086_2"
    room:handleAddLoseSkills(actor, name)
    actor:throwAllCards("he")
    local wood = addWood(room, lord)
    local hp = enemy.hp
    lu.assertEquals(actor:distanceTo(enemy), 2)
    playWithWood(room, actor, name, {wood}, {enemy}, wood)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(lord:getPile(W.pile), {})
    lu.assertEquals(actor:getHandcardNum(), 2)
    lu.assertEquals(enemy.hp, hp - 1)
    lu.assertEquals(actor:distanceTo(enemy), 1)
    lu.assertEquals(enemy:distanceTo(actor), 2)
  end)
end

function T:testPingjiangPaysEvenWhenFactionTrickMovesToVoid()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, _, wuyan, ally, enemy)
    local name = "ziqiao__skill_wujin080_1"
    room:handleAddLoseSkills(wuyan, name)
    wuyan:throwAllCards("he")
    local id = assert(table.find(room.void, function(i) return Fk:getCardById(i, true).name == "ziqiao__strengthen_state" end))
    room:obtainCard(wuyan, id, true, fk.ReasonJustMove)
    local hp = ally.hp
    FkTest.setNextReplies(wuyan, {FkTest.ReplyDiscard({id})})
    room:damage{from = enemy, to = ally, damage = 1}
    lu.assertEquals(room:getCardArea(id), Card.Void)
    lu.assertTrue(ally.chained)
    lu.assertEquals(ally.hp, hp)
  end)
end

function T:testGongqiPaysEquipmentWoodToExtendRangeAndDiscard()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, actor, victim)
    local name = "ziqiao__skill_wu028_1"
    room:handleAddLoseSkills(actor, name)
    actor:throwAllCards("he")
    local range, wood, removed = actor:getAttackRange(), addWood(room, lord), give(room, victim)
    fixture.withSkillRequests(room, name, {
      askToChoosePlayers = function() return {victim} end,
      askToChooseCard = function() return removed end,
    }, function() playWithWood(room, actor, name, {wood}, {}, wood) end)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(lord:getPile(W.pile), {})
    lu.assertEquals(room:getCardArea(removed), Card.DiscardPile)
    lu.assertEquals(actor:getHandcardNum(), 2)
    lu.assertEquals(actor:getAttackRange(), range + 4)
  end)
end

local function shanjiWithWood(discardWeapon)
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, actor, near, far)
    local victim = discardWeapon and far or near
    local name = "ziqiao__skill_wu048_1"
    room:handleAddLoseSkills(actor, name)
    actor:throwAllCards("he")
    local wood = addWood(room, lord)
    local card = give(room, victim, discardWeapon and "ziqiao__spear" or "ziqiao__jink")
    if discardWeapon then room:moveCardIntoEquip(victim, card, "test", true, victim) end
    local checked = false
    local turn = GameEvent.Turn:create(TurnData:new(actor, "game_rule", {}))
    function turn:main()
      if discardWeapon then lu.assertTrue(victim:inMyAttackRange(actor)) end
      fixture.withSkillRequests(room, name, {
        askToChooseCard = function(_, _, params)
          if params.target == victim then return card end
          lu.assertTrue(table.contains(params.flag.card_data[1][2], card))
          return card
        end,
      }, function() playWithWood(room, actor, name, {wood}, {victim}, wood) end)
      local batches = room.logic:getEventsOfScope(GameEvent.MoveCards, 1, function(e)
        local got = {}
        for _, move in ipairs(e.data) do
          if move.skillName == name and move.proposer == actor and move.toArea == Card.DiscardPile then
            for _, info in ipairs(move.moveInfo) do
              got[info.cardId] = move.from
              if info.cardId == wood then lu.assertEquals(info.fromSpecialName, W.pile) end
            end
          end
        end
        return got[wood] == lord and got[card] == victim
      end, Player.HistoryTurn)
      lu.assertEquals(#batches, 1)
      if discardWeapon then lu.assertFalse(victim:inMyAttackRange(actor)) end
      lu.assertIs(room:getCardOwner(card), actor)
      lu.assertEquals(actor:getHandcardNum(), 3)
      lu.assertEquals(lord:getPile(W.pile), {})
      checked = true
    end
    turn:exec()
    lu.assertTrue(checked)
  end)
end

function T:testShanjiDiscardsWoodAndOtherJinkTogetherThenObtains()
  shanjiWithWood(false)
end

function T:testShanjiObtainsDiscardedWeaponWhenTargetLosesRange()
  shanjiWithWood(true)
end

function T:testJiefanweiPaysHandAndWoodToHealAndRestorePhaseSkill()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, actor)
    local name, gongqi = "ziqiao__retinue_skill_jiefanwei", "ziqiao__skill_wu028_1"
    grantRetinue(actor, "jiefanwei")
    room:handleAddLoseSkills(actor, gongqi)
    actor:setSkillUseHistory(gongqi, 1, Player.HistoryPhase)
    actor.hp = actor.maxHp - 1
    actor:throwAllCards("he")
    local hand, wood = give(room, actor), addWood(room, lord)
    fixture.withSkillRequests(room, name, {askToChoice = function(_, _, args)
      lu.assertTrue(table.contains(args.choices, gongqi))
      return gongqi
    end}, function() playWithWood(room, actor, name, {hand, wood}, {actor}, wood) end)
    lu.assertEquals({room:getCardArea(hand), room:getCardArea(wood)}, {Card.DiscardPile, Card.DiscardPile})
    lu.assertEquals(actor:getHandcardNum(), 2)
    lu.assertEquals(actor.hp, actor.maxHp)
    lu.assertEquals(actor:usedSkillTimes(gongqi, Player.HistoryPhase), 0)
    lu.assertFalse(Fk.skills[name]:canUse(actor))
  end)
end

function T:testJiefanweiPaysMixedCostToRestoreAlliedLimitedSkill()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, actor, ally)
    local name, limited = "ziqiao__retinue_skill_jiefanwei", "ziqiao__skill_wu028_2"
    grantRetinue(actor, "jiefanwei")
    room:handleAddLoseSkills(ally, limited)
    ally:setSkillUseHistory(limited, 1, Player.HistoryGame)
    ally.hp = ally.maxHp - 1
    actor:throwAllCards("he")
    local hand, wood = give(room, actor), addWood(room, lord)
    fixture.withSkillRequests(room, name, {askToChoice = function(_, who, args)
      lu.assertIs(who, actor)
      lu.assertTrue(table.contains(args.choices, limited))
      return limited
    end}, function() playWithWood(room, actor, name, {hand, wood}, {ally}, wood) end)
    lu.assertEquals(ally.hp, ally.maxHp)
    lu.assertEquals(ally:usedSkillTimes(limited, Player.HistoryGame), 0)
    lu.assertEquals(actor:getHandcardNum(), 2)
    lu.assertEquals({room:getCardArea(hand), room:getCardArea(wood)}, {Card.DiscardPile, Card.DiscardPile})
  end)
end

function T:testXianzhenyingPaysWoodAfterUsingLastSlash()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, actor, victim)
    grantRetinue(actor, "xianzhenying")
    local name = "ziqiao__retinue_skill_xianzhenying"
    actor:throwAllCards("he")
    victim:throwAllCards("he")
    local slash, wood, hp = give(room, actor), addWood(room, lord), victim.hp
    local asked = false
    FkTest.setRoomBreakpoint(actor, "AskForPoxi", function(request)
      if request.extra_data.skillName == name then
        lu.assertEquals(actor:getHandcardNum(), 0)
        lu.assertEquals(request.data, {{W.pile, {wood}}})
        local selector = Fk.poxi_methods[request.type]
        lu.assertTrue(selector.card_filter(wood, {}, request.data, request.extra_data))
        lu.assertTrue(selector.feasible({wood}, request.data, request.extra_data))
        asked = true
      end
      return false
    end)
    FkTest.setNextReplies(actor, {{wood}})
    room:useCard{from = actor, tos = {victim}, card = Fk:getCardById(slash)}
    lu.assertTrue(asked)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(actor:getHandcardNum(), 2)
    lu.assertEquals(victim.hp, hp - 2)
  end)
end

function T:testLuminousPearlPaysWoodAndDrawsThree()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, actor)
    actor:throwAllCards("he")
    local pearl = give(room, actor, "ziqiao__luminous_pearl")
    room:moveCardIntoEquip(actor, pearl, "test", true, actor)
    local wood = addWood(room, lord)
    local name = "ziqiao__luminous_pearl_skill"
    client.run(room, function(players)
      lu.assertFalse(Fk.skills[name]:cardFilter(players[actor.seat], pearl, {}, {}))
    end)
    Fk.skills[name]:onUse(room, {from = actor, cards = {pearl, wood}})
    Fk.skills[name]:onUse(room, {from = actor, cards = {wood, wood}})
    lu.assertEquals(actor:getHandcardNum(), 0)
    lu.assertEquals(lord:getPile(W.pile), {wood})
    playWithWood(room, actor, name, {wood}, {}, wood)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(pearl), Card.PlayerEquip)
    lu.assertEquals(actor:getHandcardNum(), 3)
  end)
end

function T:testPindiOffersDiscardWhenTargetHasOnlyWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, target, _, chen)
    local name = "ziqiao__skill_wei035_1"
    room:handleAddLoseSkills(chen, name)
    room.current, chen.phase = chen, Player.Play
    target:throwAllCards("he")
    local wood, cost = addWood(room, lord), give(room, chen)
    fixture.withSkillRequests(room, name, {
      askToChoice = function(_, who, args)
        lu.assertIs(who, chen)
        lu.assertItemsEquals(args.choices, {"ziqiao_pindi_draw:::1", "ziqiao_pindi_discard:::1"})
        return "ziqiao_pindi_discard:::1"
      end,
      askToChooseCards = function(_, who) lu.assertIs(who, target) return {wood} end,
    }, function() room:handleUseCardReply(chen, reply(name, target, {cost})) end)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(target:getHandcardNum(), 2)
  end)
end

function T:testLuanwuSelfDiscardIncludesWoodButShownListOnlyContainsHand()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, target, _, user)
    local name = "ziqiao__luanwu_chaos_skill"
    for _, p in ipairs(room.players) do p:throwAllCards("he") end
    local wood, hand = addWood(room, lord), give(room, target, "ziqiao__jink")
    local card = Fk:cloneCard("ziqiao__luanwu_chaos")
    local selected = false
    fixture.withSkillRequests(room, name, {askToChoice = function(_, _, args)
      lu.assertItemsEquals(args.choices, {"luanwu_target_discard", "luanwu_user_discard"})
      return "luanwu_target_discard"
    end}, function()
      fixture.withSkillRequests(room, "#ziqiao__luanwu_discard_pair", {askToUseActiveSkill = function(r, who, params, original)
        local chosen = client.confirmSelection(r, who, params, {wood, hand}, {})
        FkTest.setNextReplies(who, {chosen})
        selected = true
        return original(r, who, params)
      end}, function() room:useCard{card = card, from = user, tos = {target}} end)
    end)
    lu.assertTrue(selected)
    lu.assertEquals({room:getCardArea(hand), room:getCardArea(wood)}, {Card.DiscardPile, Card.DiscardPile})
    lu.assertEquals(target:getHandcardNum(), 2)
    local nextWood = addWood(room, lord)
    local shown = target:getCardIds("h")
    fixture.withSkillRequests(room, name, {
      askToChoice = function() return "luanwu_user_discard" end,
      askToChooseCard = function(_, _, params)
        lu.assertItemsEquals(params.flag.card_data[1][2], shown)
        return nextWood
      end,
    }, function() room:useCard{card = Fk:cloneCard("ziqiao__luanwu_chaos"), from = user, tos = {target}} end)
    lu.assertEquals(lord:getPile(W.pile), {nextWood})
    lu.assertItemsEquals(target:getCardIds("h"), shown)
  end)
end

function T:testLuanwuRejectsTwoBasicCardsAndPaysCurrentDistinctPair()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, target, _, user)
    for _, p in ipairs(room.players) do p:throwAllCards("he") end
    local first, second = give(room, target), give(room, target, "ziqiao__jink")
    local wood = addWood(room, lord)
    local name, selector = "ziqiao__luanwu_chaos_skill", "#ziqiao__luanwu_discard_pair"
    fixture.withSkillRequests(room, name, {askToChoice = function() return "luanwu_target_discard" end}, function()
      fixture.withSkillRequests(room, selector, {askToUseActiveSkill = function(r)
        client.run(r, function(players)
          local me, sk = players[target.seat], Fk.skills[selector]
          lu.assertFalse(sk:cardFilter(me, second, {first}, {}))
          lu.assertTrue(sk:cardFilter(me, wood, {first}, {}))
        end)
        return true, {cards = {first, second}, targets = {}}
      end}, function() room:useCard{card = Fk:cloneCard("ziqiao__luanwu_chaos"), from = user, tos = {target}} end)
    end)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    local discarded = table.filter({first, second}, function(id) return room:getCardArea(id) == Card.DiscardPile end)
    lu.assertEquals(#discarded, 1)
    lu.assertEquals(target:getHandcardNum(), 3)
  end)
end

local function suitedWood(room, lord, suit)
  local card = room:printCard("ziqiao__jink", suit, 7)
  lord:addToPile(W.pile, card.id, true, W.source)
  return card.id
end

-- 只代答已经发出的选牌请求，由真实弃牌流程校验、移牌和结算大旗摸牌。
local function woodReply(payer, wood, decline)
  return function(_, who, params)
    if who ~= payer then return {} end
    lu.assertTrue(table.find(params.flag.card_data, function(group)
      return group[1] == W.pile and table.contains(group[2], wood)
    end) ~= nil)
    return decline and {} or {wood}
  end
end

local function doubleSwordsWithWood(decline)
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, _, user)
    user.gender, payer.gender = General.Male, General.Female
    local sword = give(room, user, "ziqiao__double_swords")
    room:moveCardIntoEquip(user, sword, "test", true, user)
    local name = Fk:getCardById(sword).equip_skill.name
    local wood = addWood(room, lord)
    payer:throwAllCards("he")
    local hand = user:getHandcardNum()
    local asked = false
    fixture.withSkillRequests(room, name, {
      askToSkillInvoke = Util.TrueFunc,
      askToChooseCards = function(...)
        asked = true
        return woodReply(payer, wood, decline)(...)
      end,
    }, function()
      room:useCard{from = user, tos = {payer}, card = Fk:cloneCard("ziqiao__slash"), disresponsiveList = {payer}}
    end)
    lu.assertTrue(asked)
    lu.assertEquals(user:getHandcardNum(), hand + (decline and 1 or 0))
    lu.assertEquals(payer:getHandcardNum(), decline and 0 or 2)
    lu.assertEquals(lord:getPile(W.pile), decline and {wood} or {})
  end)
end

function T:testDoubleSwordsOffersWoodToEmptyTarget() doubleSwordsWithWood(false) end
function T:testDoubleSwordsTargetMayDeclineWood() doubleSwordsWithWood(true) end

local function lieshiWithWood(variant)
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, target, user)
    local name = "ziqiao__skill_han027_1" .. (variant and "_zongheng" or "")
    room:handleAddLoseSkills(user, name)
    room.current, user.phase = user, Player.Play
    payer:throwAllCards("he")
    target:throwAllCards("he")
    local black, wood = addWood(room, lord), suitedWood(room, lord, Card.Heart)
    local diamond = suitedWood(room, lord, Card.Diamond)
    local hp = target.hp
    fixture.withSkillRequests(room, name, {
      askToChooseCards = function(r, who, params)
        if who == payer then
          local group = table.find(params.flag.card_data, function(g) return g[1] == W.pile end)
          lu.assertItemsEquals(group[2], variant and {wood} or {wood, diamond})
        end
        return woodReply(payer, wood)(r, who, params)
      end,
      askToChoosePlayers = function() return {} end,
    }, function() room:handleUseCardReply(user, reply(name, target, {})) end)
    lu.assertEquals(target.hp, hp - 1)
    lu.assertEquals(lord:getPile(W.pile), {black, diamond})
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(payer:getHandcardNum(), 2)
  end)
end

function T:testLieshiUsesOnlyRedWood() lieshiWithWood(false) end
function T:testZonghengLieshiUsesOnlyHeartWood() lieshiWithWood(true) end

function T:testZhiyuDoesNotDiscardWoodFromAnEmptySource()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, target)
    local name = "ziqiao__skill_wei020_2"
    room:handleAddLoseSkills(target, name)
    payer:throwAllCards("he")
    target:throwAllCards("he")
    local wood = addWood(room, lord)
    fixture.withSkillRequests(room, name, {
      askToSkillInvoke = Util.TrueFunc,
      askToChooseCards = function() error("空手来源不能为普通弃置选择旗牌") end,
    }, function() room:damage{from = payer, to = target, damage = 1} end)
    lu.assertEquals(target:getHandcardNum(), 1)
    lu.assertEquals(lord:getPile(W.pile), {wood})
    lu.assertEquals(payer:getHandcardNum(), 0)
  end)
end

function T:testTianxiangCanPayHeartWoodWhileEmpty()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, recipient, attacker)
    local name = "ziqiao__skill_wu011_1"
    room:handleAddLoseSkills(payer, name)
    payer:throwAllCards("he")
    local wood = room:printCard("ziqiao__blade", Card.Heart, 5).id
    lord:addToPile(W.pile, wood, true, W.source)
    local hp = payer.hp
    fixture.withSkillRequests(room, name, {
      askToCards = function(_, who, args)
        lu.assertIs(who, payer)
        lu.assertEquals(args.expand_pile, {wood})
        return {wood}
      end,
      askToChoosePlayers = function() return {recipient} end,
      askToChoice = function() return "#ziqiao__skill_wu011_1-damage" end,
    }, function() room:damage{from = attacker, to = payer, damage = 1} end)
    lu.assertEquals(payer.hp, hp)
    lu.assertEquals(payer:getHandcardNum(), 2)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
  end)
end

function T:testWeiguUsesWoodSuitAfterLastHandSlash()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, target)
    local name = "ziqiao__skill_shuwu081_1"
    room:handleAddLoseSkills(payer, name)
    payer:throwAllCards("he")
    local slash, wood = give(room, payer), suitedWood(room, lord, Card.Heart)
    fixture.withSkillRequests(room, name, {
      askToChoice = function() return "discard1" end, askToChooseCards = woodReply(payer, wood),
    }, function()
      room:useCard{from = payer, tos = {target}, card = Fk:getCardById(slash), disresponsiveList = {target}}
    end)
    lu.assertEquals(lord:getPile(W.pile), {})
    lu.assertEquals(payer:getHandcardNum(), 2)
    for _, who in ipairs({payer, target}) do lu.assertTrue(who:prohibitUse(Fk:getCardById(wood))) end
  end)
end

local function bingzhengWithWood(empty)
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, _, dong)
    local name = "ziqiao__skill_shu048_1"
    room:handleAddLoseSkills(dong, name)
    payer:throwAllCards("he")
    local wood = addWood(room, lord)
    local hand = not empty and give(room, payer)
    local previous = payer.prohibitDiscard
    payer.prohibitDiscard = function(p, card)
      return (hand and (card == hand or card == Fk:getCardById(hand))) or previous(p, card)
    end
    local asked = false
    fixture.withSkillRequests(room, name, {
      askToChoosePlayers = function() return {payer} end,
      askToChoice = function() asked = true return "discard1" end,
      askToChooseCards = woodReply(payer, wood),
    }, function() room.logic:trigger(fk.TurnEnd, dong, {who = dong}) end)
    payer.prohibitDiscard = previous
    lu.assertEquals(asked, not empty)
    lu.assertEquals(lord:getPile(W.pile), empty and {wood} or {})
    if hand then lu.assertTrue(table.contains(payer:getCardIds("h"), hand)) end
    lu.assertEquals(payer:getHandcardNum(), empty and 1 or 3)
  end)
end

function T:testBingzhengOffersDiscardForProtectedHandAndWood() bingzhengWithWood(false) end
function T:testBingzhengDrawsForZeroHandEvenWithWood() bingzhengWithWood(true) end

function T:testWunanMixedPaymentPreventsResponseAndUsesOneInstance()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, victim)
    grantRetinue(payer, "wunan_jun")
    payer:throwAllCards("he")
    local name = "ziqiao__retinue_skill_wunan_jun"
    local own, wood = give(room, payer), addWood(room, lord)
    local jink = give(room, victim, "ziqiao__jink")
    local use = {from = payer, card = Fk:cloneCard("ziqiao__slash"), tos = {victim}}
    fixture.withSkillRequests(room, name, {askToChooseCards = function(_, who, params)
      lu.assertIs(who, payer)
      lu.assertEquals({params.min, params.max}, {2, 2})
      return {own, wood}
    end}, function() room:useCard(use) end)
    lu.assertTrue(table.contains(use.disresponsiveList or {}, victim))
    lu.assertTrue(table.contains(victim:getCardIds("h"), jink))
    lu.assertEquals({room:getCardArea(own), room:getCardArea(wood)}, {Card.DiscardPile, Card.DiscardPile})
    lu.assertEquals(payer:getHandcardNum(), 2)
    lu.assertEquals(#payer:getTableMark("ziqiao_wunan_instances-turn"), 1)
  end)
end

function T:testXiangleLetsSlashUserPayWithBasicWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, target)
    local name = "ziqiao__skill_shu013_1"
    room:handleAddLoseSkills(target, name)
    payer:throwAllCards("he")
    local wood, equip = suitedWood(room, lord, Card.Heart), addWood(room, lord)
    local hp = target.hp
    fixture.withSkillRequests(room, name, {
      askToChoice = function(_, who, params)
        lu.assertIs(who, payer)
        lu.assertTrue(table.contains(params.choices, "#ziqiao__skill_shu013_1-discard"))
        return "#ziqiao__skill_shu013_1-discard"
      end,
      askToChooseCards = function(_, who, params)
        lu.assertIs(who, payer)
        lu.assertEquals(params.flag.card_data, {{W.pile, {wood}}})
        return {wood}
      end,
    }, function()
      room:useCard{from = payer, tos = {target}, card = Fk:cloneCard("ziqiao__slash"), disresponsiveList = {target}}
    end)
    lu.assertEquals(target.hp, hp - 1)
    lu.assertEquals(lord:getPile(W.pile), {equip})
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(payer:getHandcardNum(), 2)
  end)
end

function T:testGuoseDiscardsDiamondWoodAndJudgmentOnSelf()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer)
    local name = "ziqiao__skill_wu006_1"
    room:handleAddLoseSkills(payer, name)
    payer:throwAllCards("he")
    local wood = suitedWood(room, lord, Card.Diamond)
    local trick = room:printCard("ziqiao__indulgence", Card.Spade, 7)
    room:moveCardTo(trick, Card.PlayerJudge, payer, fk.ReasonJustMove)
    playWithWood(room, payer, name, {wood}, {payer}, wood)
    lu.assertEquals({room:getCardArea(wood), room:getCardArea(trick.id)}, {Card.DiscardPile, Card.DiscardPile})
    lu.assertEquals(payer:getHandcardNum(), 3)
    lu.assertEquals(payer:getMark("ziqiao__skill_wu006_1_discard-phase"), 1)
  end)
end

function T:testJinquCanChooseMoreThanOwnHandWithWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer)
    local name = "ziqiao__skill_weijin053_2"
    room:handleAddLoseSkills(payer, name)
    payer:throwAllCards("he")
    local wood = addWood(room, lord)
    payer.phase = Player.Start
    fixture.withSkillRequests(room, name, {
      askToSkillInvoke = Util.TrueFunc,
      askToChooseCards = function(_, who, params)
        lu.assertIs(who, payer)
        lu.assertEquals({params.min, params.max, params.cancelable}, {1, 3, true})
        return table.connect(who:getCardIds("h"), {wood})
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, payer, {phase = Player.Start}) end)
    lu.assertEquals(payer:getMark("ziqiao_jinqu-turn"), 3)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(payer:getHandcardNum(), 2)
  end)
end

function T:testJinquRequiredDiscardCapsWoodAtTheRealHandCount()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer)
    local name = "ziqiao__skill_weijin053_2"
    room:handleAddLoseSkills(payer, name)
    payer:throwAllCards("he")
    room:setPlayerProperty(payer, "maxHp", 1)
    local wood = addWood(room, lord)
    payer.phase = Player.Start
    local unpaid
    fixture.withSkillRequests(room, name, {
      askToSkillInvoke = Util.TrueFunc,
      askToChooseCards = function(_, who, params)
        lu.assertIs(who, payer)
        lu.assertEquals({params.min, params.max, params.cancelable}, {1, 2, false})
        local selected
        selected, unpaid = table.unpack(who:getCardIds("h"))
        return {selected, wood}
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, payer, {phase = Player.Start}) end)
    lu.assertEquals(payer:getMark("ziqiao_jinqu-turn"), 2)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(unpaid), Card.PlayerHand)
  end)
end

function T:testQianxiUsesTheColorOfDiscardedWood()
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, target)
    local name = "ziqiao__skill_shu019_2"
    room:handleAddLoseSkills(payer, name)
    room.current, payer.phase = payer, Player.Start
    payer:throwAllCards("he")
    local wood = suitedWood(room, lord, Card.Heart)
    local red = room:printCard("ziqiao__jink", Card.Diamond, 7).id
    room:obtainCard(target, red, false, fk.ReasonJustMove)
    fixture.withSkillRequests(room, name, {
      askToSkillInvoke = Util.TrueFunc,
      askToChooseCards = woodReply(payer, wood),
      askToChoosePlayers = function(_, _, params)
        lu.assertTrue(table.contains(params.targets, target))
        return {target}
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, payer, {phase = Player.Start}) end)
    lu.assertEquals(room:getCardArea(wood), Card.DiscardPile)
    lu.assertEquals(payer:getHandcardNum(), 3)
    lu.assertTrue(target:prohibitUse(Fk:getCardById(red)))
    lu.assertTrue(target:prohibitResponse(Fk:getCardById(red)))
  end)
end

local function tianmingWithWood(empty, protected)
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, payer, _, attacker)
    local name = "ziqiao__skill_han001_1"
    room:handleAddLoseSkills(payer, name)
    payer:throwAllCards("he")
    local wood = addWood(room, lord)
    local hand = not empty and give(room, payer)
    local prohibit = payer.prohibitDiscard
    if protected then
      payer.prohibitDiscard = function(p, card)
        return card == hand or card == Fk:getCardById(hand) or prohibit(p, card)
      end
    end
    local asked = false
    fixture.withSkillRequests(room, name, {
      askToSkillInvoke = Util.TrueFunc,
      askToChooseCards = function(r, who, params)
        asked = true
        lu.assertEquals({params.min, params.max}, {1, 1})
        return woodReply(payer, wood)(r, who, params)
      end,
    }, function()
      room:useCard{from = attacker, tos = {payer}, card = Fk:cloneCard("ziqiao__slash"), disresponsiveList = {payer}}
    end)
    payer.prohibitDiscard = prohibit
    lu.assertEquals(asked, not empty)
    lu.assertEquals(lord:getPile(W.pile), empty and {wood} or {})
    lu.assertEquals(payer:getHandcardNum(), empty and 2 or 5)
    if hand then lu.assertTrue(table.contains(payer:getCardIds("h"), hand)) end
  end)
end

function T:testTianmingSubstitutesWoodForOneActualHand() tianmingWithWood(false) end
function T:testTianmingSubstitutesWoodForOneProtectedHand() tianmingWithWood(false, true) end
function T:testTianmingWithNoHandStillDrawsWithoutPaying() tianmingWithWood(true) end

local function zhengjingTwoCardReply(blockWeapon)
  scenario("wu", "ziqiao_heg__em_wu010", function(room, lord, winner, other)
    local name = "ziqiao__skill_em_wu010_3"
    lord:throwAllCards("h")
    winner:throwAllCards("h")
    local low = room:printCard("ziqiao__peach", Card.Heart, 2)
    room:obtainCard(lord, low, false, fk.ReasonJustMove)
    room:obtainCard(winner, room:printCard("ziqiao__peach", Card.Heart, 13), false, fk.ReasonJustMove)
    local function equip(p, key)
      local id = room:printCard(key, Card.Spade, 2).id
      room:moveCardIntoEquip(p, id, "test", true, p)
      return id
    end
    local weapon = equip(lord, "ziqiao__crossbow")
    local treasure = equip(lord, "ziqiao__bronze_sparrow")
    local outside = equip(other, "ziqiao__eight_diagram")
    local asks = 0
    fixture.withSkillRequests(room, name, {
      askToChooseToMoveCardInBoard = function(_, who, params)
        lu.assertIs(who, winner)
        lu.assertFalse(params.cancelable)
        return { lord, winner }
      end,
      askToChooseCard = function(_, who, params)
        asks = asks + 1
        lu.assertIs(who, winner)
        lu.assertFalse(params.cancelable)
        local groups = params.flag.card_data
        lu.assertEquals(#groups, 1)
        lu.assertItemsEquals(groups[1][2], { weapon, treasure })
        if blockWeapon then
          equip(winner, "ziqiao__blade")
          return weapon
        end
        return outside
      end,
    }, function() room:handleUseCardReply(lord, reply(name, winner, {low.id})) end)
    lu.assertEquals(asks, 1)
    lu.assertIs(room:getCardOwner(outside), other)
    local moved = 0
    for _, id in ipairs({weapon, treasure}) do
      lu.assertEquals(room:getCardArea(id), Card.PlayerEquip)
      if room:getCardOwner(id) == winner then moved = moved + 1
      else lu.assertIs(room:getCardOwner(id), lord) end
    end
    lu.assertEquals(moved, 1)
    if blockWeapon then lu.assertIs(room:getCardOwner(treasure), winner) end
  end)
end

function T:testZhengjingInvalidCardReplyStillMovesOneLoserCard()
  zhengjingTwoCardReply(false)
end

function T:testZhengjingRechecksDestinationAfterCardReply()
  zhengjingTwoCardReply(true)
end

return { name = "ziqiao_fa_lords_wqj" }, { name = "ziqiao_fa_lords_wqj_metadata" }
