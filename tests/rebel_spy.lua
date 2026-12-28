local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local I = require "packages.qiao.pkg.qiao_mode.rules.special_identity"
local Deferred = require "packages.qiao.pkg.qiao_mode.rules.deferred_kingdom"
local H = require "packages.hegemony.util"
local S = require "packages.qiao.pkg.qiao_mode.rules.selection"
local OnlyAs = require "packages.qiao.pkg.qiao_mode.rules.only_as"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local ordinary, diaochan = "qiao_heg__qun003", "qiao_heg__spy_diaochan"
local wei, zhang, spy = "qiao_heg__reb_wei211", "qiao_heg__reb_qun001", "qiao_heg__weixu_songxian"

Testqiao_rebel_spy = {tearDown = rooms.clearRoom}
local suite = Testqiao_rebel_spy
local function scene(fn)
  local room = rooms.createRoom {mode="qiao_free_mode", realSelection=true,
    blankKingdoms={"wei","qun","wu","shu","jin","han","han","han"},
    settings={qiao_faction_ban_enabled=false,qiao_kingdom_limit=6}}
  local ok, err
  FkTest.runInRoom(function() ok, err = xpcall(fn, debug.traceback, room, table.unpack(room.players)) end)
  assert(ok, err or "房间未完成结算")
end
local function install(room, p, id, kingdom)
  fixture.installDualGenerals(room, p, {main = id, deputy = "qiao_test__" .. kingdom .. "_2", kingdom = kingdom})
end
local function clear(room, p)
  local ids = p:getCardIds("he")
  if #ids > 0 then room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test") end
end
local function give(room, p, name)
  local card = room:printCard(name or "qiao__peach", Card.Heart, 5)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card.id
end
local function hide(room, p)
  p:hideGeneral(false)
  p:hideGeneral(true)
  room:setPlayerProperty(p, "kingdom", "unknown")
end

local function trackIdentityAnimations(room)
  local events, animate = {}, room.doAnimate
  function room:doAnimate(kind, data, ...)
    if kind == "InvokeUltSkill" and (data.name == I.invitation or data.name == "qiao_spy_revealed") then
      table.insert(events, {data.name, data.player, self:getPlayerById(data.player).general, data.deputy})
    end
    return animate(self, kind, data, ...)
  end
  return events
end

function suite:testPrintedPairSelectsCoverOnlyWithSpyMain()
  scene(function(room, a)
    lu.assertTrue(S.canPair(room, spy, "qiao_test__qun_2"))
    lu.assertFalse(S.canPair(room, "qiao_test__qun_2", spy))
    lu.assertTrue(S.canPair(room, "qiao_test__wei_2", spy))
    install(room, a, spy, "wei")
    lu.assertNil(I.spyCover(a))
    lu.assertTrue(a:hasSkill("qiao__tuidao"))
    lu.assertEquals(Fk:translate("#" .. spy), "虓虎食报")
    lu.assertEquals(Fk:translate("qiao__tuidao"), "颓盗")
    lu.assertEquals({Fk:translate(I.invitation), Fk:translate("qiao_spy_revealed")}, {"拉拢人心", "叛谍现身"})
    install(room,a,wei,"wei")
    install(room,a,"qiao_test__wei_1","wei")
    lu.assertFalse(I.isRebel(a))
    lu.assertFalse(a:hasSkill("qiao__qingdu"))
  end)
end

function suite:testSpyDeputyPreviewThenForeignRemovalRevealsMain()
  scene(function(room, p, ally)
    install(room, p, spy, "qun")
    hide(room, p)
    local animations = trackIdentityAnimations(room)
    p:revealGeneral(true)
    lu.assertEquals(animations, {})
    lu.assertEquals({p.general, p.kingdom}, {"anjiang", "qun"})
    lu.assertTrue(H.compareKingdomWith(p, ally))
    H.removeGeneral(p, false)
    lu.assertEquals({p.general, p.kingdom}, {spy, "wei"})
    lu.assertFalse(H.compareKingdomWith(p, ally))
    lu.assertTrue(Exchange.isRemovalProtected(p, false))
    p:revealGeneral(false)
    lu.assertEquals(animations, {{"qiao_spy_revealed", p.id, spy, false}})
  end)
end

local function summonSpy(kingdom, general, deputy, pending)
  scene(function(room, owner, target)
    local array = require "packages.qiao.pkg.qiao_mode.rules.array_summon"
    install(room, owner, general, kingdom)
    install(room, target, spy, "qun")
    hide(room, target)
    -- Opening selection keeps the real kingdom in this mark even for a covered spy.
    room:setPlayerMark(target, "__heg_kingdom", "wei")
    if pending then Deferred.store(room, target, {"qun"}) end
    owner:hideGeneral(false)
    owner:revealGeneral(false)
    room:setCurrent(owner)
    owner.phase = Player.Play
    local offered
    local choice = deputy and "revealDeputy:::qiao_test__qun_2" or "revealMain:::" .. spy
    fixture.withSkillRequests(room, array.skill, {
      askToChoice = function(_, who, params)
        if who ~= target then return "Cancel" end
        offered = table.simpleClone(params.choices)
        return table.contains(offered, choice) and choice or "Cancel"
      end,
    }, function()
      local reply = FkTest.ReplyUseSkill(array.skill, {}, {})
      reply.interaction_data = array.labels.formation
      room:handleUseCardReply(owner, reply)
    end)
    lu.assertEquals(offered, {choice, "Cancel"})
    lu.assertEquals(target.kingdom, kingdom)
    lu.assertEquals(target.general, deputy and "anjiang" or spy)
    lu.assertEquals(target.deputyGeneral, deputy and "qiao_test__qun_2" or "anjiang")
    lu.assertTrue(H.inFormationRelation(owner, target))
  end)
end

function suite:testQunArraySummonsOnlySpyDeputy()
  summonSpy("qun", "qiao_heg__qun024", true)
end

function suite:testWeiArraySummonsOnlySpyMain()
  summonSpy("wei", "qiao_heg__wei018", false)
end

function suite:testJianglueOffersCoveredSpyOnlyItsQunDeputy()
  scene(function(room, owner, target)
    local name = "qiao__skill_shu023_1"
    install(room, owner, "qiao_heg__shu023", "shu")
    room:changeKingdom(owner, "qun")
    install(room, target, spy, "qun")
    hide(room, target)
    room:setPlayerMark(target, "__heg_kingdom", "wei")
    room:setCurrent(owner)
    owner.phase = Player.Play
    local choice, offered = "revealDeputy:::qiao_test__qun_2", nil
    local hp = target.maxHp
    fixture.withSkillRequests(room, name, {
      askToChoice = function(_, who, params)
        if who ~= target then return "Cancel" end
        offered = table.simpleClone(params.choices)
        return table.contains(offered, choice) and choice or "Cancel"
      end,
    }, function() room:handleUseCardReply(owner, FkTest.ReplyUseSkill(name, {}, {})) end)
    lu.assertEquals(offered, {choice, "Cancel"})
    lu.assertEquals({target.general, target.kingdom, target.maxHp}, {"anjiang", "qun", hp + 1})
  end)
end

function suite:testDualKingdomDeputyOffersOrdinaryAndSpyCombinations()
  scene(function(room, player)
    local partner = "qiao_heg__qunwei048"
    local pair = {spy, partner}
    local result = S.validate(room, pair, pair)
    lu.assertFalse(result.fallback)
    lu.assertEquals(result.kingdoms, {"wei", "qun"})
    for _, kingdom in ipairs(result.kingdoms) do
      local locked = S.validate(room, pair, pair, kingdom)
      lu.assertFalse(locked.fallback)
      lu.assertEquals(locked.kingdoms, {kingdom})
      FkTest.setNextReplies(player, {{kingdom}})
      lu.assertEquals(S.askKingdom(room, player, result.kingdoms), kingdom)
    end
    lu.assertFalse(S.canPair(room, partner, spy, "qun"))
  end)
end

local function checkZhugedanJuyi(deputyRemoval, joinCountry, robot)
  scene(function(room, rebel, member)
    local general, skill = "qiao_heg__weiwu050", "qiao__skill_weiwu050_2"
    install(room, rebel, zhang, "qun")
    install(room, member, general, "wei")
    hide(room, member)
    room:setTag("qiao_rebel_state", {})
    room:setTag("qiao_juyi_seen", false)
    local invitations = 0
    fixture.withSkillRequests(room, I.invitation, {
      askToChoice = function(_, who, params)
        if who == rebel then return params.choices[1] end
        if who == member then
          invitations = invitations + 1
          lu.assertEquals(member.kingdom, "wei")
          return joinCountry and "qiao_rebel_join" or "Cancel"
        end
        return "Cancel"
      end,
    }, function()
      if deputyRemoval == "beforeInvitation" then
        lu.assertEquals({member.general, member.deputyGeneral}, {"anjiang", "anjiang"})
        H.removeGeneral(member, true)
        lu.assertTrue(Exchange.isSoldier(member.deputyGeneral))
      else
        member:revealGeneral(true)
      end
    end)
    lu.assertEquals(invitations, 1)
    local country = joinCountry and rebel.kingdom or "wei"
    lu.assertEquals({member.general, member.kingdom, member:getMark("__heg_join_wild")},
      {"anjiang", country, joinCountry and 1 or 0})
    if deputyRemoval == "afterInvitation" then
      H.removeGeneral(member, true)
      lu.assertTrue(Exchange.isSoldier(member.deputyGeneral))
      lu.assertEquals({member.general, member.kingdom, member:getMark("__heg_join_wild")}, {"anjiang", country, 1})
    end
    if robot then
      member.ai.personalityAxes = nil
      member.serverplayer:setState(fk.Player_Robot)
    end
    local hand, wild = member:getHandcardNum(), member:getMark("@!!wild")
    -- 新国、吴、蜀、晋、汉。拒绝归附时诸葛诞还代表魏。
    local count, seen = joinCountry and 5 or 6, 0
    fixture.withSkillRequests(room, skill, {
      askToSkillInvoke = function(self, who, params, original)
        lu.assertEquals(member.kingdom, country)
        if robot then return original(self, who, params) end
        return true
      end,
      askToGuanxing = function(self, who, params, original)
        seen = #params.cards
        return original(self, who, params)
      end,
    }, function() member:revealGeneral(false) end)
    lu.assertEquals({seen, member:getHandcardNum() - hand}, {count, count})
    local finalCountry = joinCountry and country or "wild"
    lu.assertEquals({member.kingdom, member.role, member:getMark("__heg_kingdom"), member:getMark("@!!wild")},
      {finalCountry, finalCountry, finalCountry, joinCountry and wild or wild + 1})
  end)
end

function suite:testRecruitedZhugedanKeepsCountryAfterJuyi()
  checkZhugedanJuyi(nil, true)
end

function suite:testRecruitedRobotInvokesJuyiWithoutLeavingItsTeam()
  checkZhugedanJuyi(nil, true, true)
end

function suite:testJuyiOnlyCountsPresentFactionsWhenLastShuIsRemoved()
  scene(function(room, member, qun, _, shu)
    install(room, member, "qiao_heg__weiwu050", "wu")
    member:hideGeneral(false)
    for _, p in ipairs(room.players) do
      if p ~= member and p ~= qun and p ~= shu then hide(room, p) end
      clear(room, p)
    end
    room:setCurrent(qun)
    room:useCard{from = qun, tos = {shu}, card = Fk:cloneCard("qiao__lure_tiger")}
    lu.assertTrue(shu:isRemoved())
    local sizes = H.getKingdomPlayersNum(room)
    lu.assertEquals({sizes.qun, sizes.wu, sizes.shu}, {1, 1, 0})

    local seen, hand = 0, member:getHandcardNum()
    room:setTag("qiao_juyi_seen", false)
    fixture.withSkillRequests(room, "qiao__skill_weiwu050_2", {
      askToSkillInvoke = function() return true end,
      askToGuanxing = function(self, who, params, original)
        seen = #params.cards
        return original(self, who, params)
      end,
    }, function() member:revealGeneral(false) end)
    lu.assertEquals({seen, member:getHandcardNum() - hand}, {2, 2})
  end)
end

function suite:testRecruitedZhugedanKeepsCountryAfterHiddenWeiDeputyRemoved()
  checkZhugedanJuyi("beforeInvitation", true)
end

function suite:testRecruitedZhugedanKeepsCountryWhenWeiDeputyRemovedAfterJoining()
  checkZhugedanJuyi("afterInvitation", true)
end

function suite:testZhugedanDeclinesInvitationAfterHiddenWeiDeputyRemoved()
  checkZhugedanJuyi("beforeInvitation", false)
end

function suite:testRemovingLastUndeterminedPlayerStartsInvitationAfterCard()
  scene(function(room, rebel, hidden, ally)
    install(room, rebel, zhang, "qun")
    hide(room, hidden)
    room:setCurrent(rebel)
    room:setTag("qiao_rebel_state", {})
    local card = Fk:cloneCard("qiao__lure_tiger")
    local declarations, during = 0, nil
    local trigger = room.logic.trigger
    function room.logic:trigger(event, target, data, ...)
      if event == fk.CardUseFinished and data.card == card then during = declarations end
      return trigger(self, event, target, data, ...)
    end
    fixture.withSkillRequests(room, I.invitation, {
      askToChoice = function(_, who, params)
        if who == rebel then
          declarations = declarations + 1
          return params.choices[1]
        end
        assert(who ~= hidden, "移出者收到了拉拢询问")
        return who == ally and params.choices[1] or "Cancel"
      end,
    }, function() room:useCard{from = rebel, tos = {hidden}, card = card} end)
    lu.assertTrue(hidden:isRemoved())
    lu.assertEquals({during, declarations}, {0, 1})
    lu.assertEquals({ally.kingdom, ally:getMark("__heg_join_wild")}, {rebel.kingdom, 1})
  end)
end

function suite:testZhuangjieReplacesRewardAndPreservesKillInvitation()
  scene(function(room, rebel, hidden, ally, _, _, victim, fuxie)
    install(room, rebel, zhang, "qun")
    install(room, fuxie, "qiao_heg__han050", "han")
    hide(room, hidden)
    clear(room, rebel)
    local discarded = give(room, rebel)
    local declarations = 0
    fixture.withSkillRequests(room, I.invitation, {
      askToChoice = function(_, who, params)
        if who == rebel then
          declarations = declarations + 1
          lu.assertEquals(room:getCardArea(discarded), Card.DiscardPile)
          return params.choices[1]
        end
        return who == ally and params.choices[1] or "Cancel"
      end,
    }, function() room:killPlayer{who = victim, killer = rebel} end)
    lu.assertTrue(victim.dead)
    lu.assertEquals(room:getCardArea(discarded), Card.DiscardPile)
    lu.assertEquals({rebel:getHandcardNum(), rebel:getMark("qiao_baoshi_reward"), rebel:getMark("qiao_baoshi_punishment")},
      {0, 0, 0})
    lu.assertEquals(declarations, 1)
    lu.assertEquals({ally.kingdom, ally:getMark("__heg_join_wild")}, {rebel.kingdom, 1})
  end)
end

function suite:testTwoRebelsDeclareInOrderWithSeparateResponseCaps()
  scene(function(room, a, b, c, d, e)
    install(room, a, wei, "wei")
    install(room, b, zhang, "qun")
    local founders, responders, owner = {}, {}, nil
    local order = {a,b}
    room:sortByAction(order)
    local eligible = {[c]=true,[d]=true,[e]=true}
    room:setTag("qiao_rebel_state", {})
    hide(room, b)
    local animations = trackIdentityAnimations(room)
    fixture.withSkillRequests(room, I.invitation, {
      askToChoice = function(_, who, params)
        if params.prompt == "#qiao_rebel-found" then
          owner = who
          table.insert(founders, who.id)
          responders[who] = {}
          return params.choices[1]
        end
        if eligible[who] and #params.choices > 0 then
          table.insert(responders[owner], who)
          return params.choices[1]
        end
        return "Cancel"
      end,
    }, function() b:revealGeneral(true) end)
    lu.assertEquals(founders, {order[1].id, order[2].id})
    lu.assertEquals(animations, {{I.invitation, order[1].id, order[1].general, false},
      {I.invitation, order[2].id, order[2].general, false}})
    lu.assertNotEquals(a.kingdom, b.kingdom)
    lu.assertEquals({#responders[a], #responders[b]}, {2,1})
    for _, actor in ipairs(order) do
      for _, ally in ipairs(responders[actor]) do lu.assertEquals(ally.kingdom, actor.kingdom) end
    end
    lu.assertEquals(b.general, zhang)
  end)
end

function suite:testShouzhongRangeLimitNormalAndElementalDamage()
  scene(function(room, p, _, _, far)
    install(room, p, zhang, "qun")
    local card = Fk:cloneCard("qiao__slash")
    p.phase = Player.Play
    p:addCardUseHistory(card.trueName)
    lu.assertFalse(p:inMyAttackRange(far))
    lu.assertTrue(p:canUseTo(card, far))
    far:setChainState(true)
    lu.assertEvalToFalse(p:canUseTo(card, far))
    far:setChainState(false)
    local n, m, calls = p:getHandcardNum(), far:getHandcardNum(), 0
    fixture.withSkillRequests(room, "qiao__shouzhong", {askToSkillInvoke = function(_, who)
      lu.assertEquals(who.id, far.id)
      calls = calls + 1
      return true
    end}, function()
      room:damage{from=p,to=far,damage=1,damageType=fk.FireDamage}
      lu.assertEquals(calls, 0)
      room:damage{from=p,to=far,damage=1}
    end)
    lu.assertEquals({calls, far.chained, p:getHandcardNum(), far:getHandcardNum()}, {1,true,n+1,m+1})
  end)
end

function suite:testTuidaoNeverPoolsCardsAcrossAlliesAndBothConversionsExpire()
  scene(function(room, p, ally, other, attacker)
    install(room, p, spy, "wei")
    room:changeKingdom(ally, "wei"); room:changeKingdom(other, "wei")
    clear(room,p); clear(room,ally); clear(room,other); clear(room,attacker)
    local first = give(room,ally)
    give(room,other)
    local calls, second = 0
    fixture.withSkillRequests(room, "qiao__tuidao", {
      askToChoosePlayers = function(_, _, params)
        calls = calls + 1
        lu.assertEquals(#params.targets,1)
        lu.assertEquals(params.targets[1].id,ally.id)
        return {ally}
      end,
      askToChooseCards = function() return {first,second} end,
    }, function()
      room:useVirtualCard("qiao__slash",nil,attacker,p)
      lu.assertEquals(calls,0)
      second = give(room,ally)
      room:useVirtualCard("qiao__duel",nil,attacker,p)
    end)
    lu.assertEquals({calls,room:getCardOwner(first).id,room:getCardOwner(second).id}, {1,p.id,p.id})
    lu.assertTrue(OnlyAs.isForbidden(p,Fk:getCardById(first)))
    for _, id in ipairs({first, second}) do
      for _, mode in ipairs({"use", "response"}) do
        local actions = OnlyAs.actionsForCard(room,p,id,mode)
        lu.assertEquals(table.map(actions, function(a) return a.target end), {"qiao__slash","qiao__jink"})
      end
    end
    room.logic:trigger(fk.TurnEnd, attacker, {})
    room.logic:trigger(fk.AfterTurnEnd, attacker, {})
    lu.assertFalse(OnlyAs.isForbidden(p,Fk:getCardById(first)))
  end)
end

function suite:testQingduFireSlashHitsTwoTargetsThenHuocaiMovesEquipment()
  scene(function(room, owner, near, _, far, carrier, receiver)
    local other = room.players[8]
    install(room, owner, wei, "wei")
    clear(room, near); clear(room, other)
    local blade = room:printCard("qiao__blade", Card.Spade, 5)
    room:moveCardIntoEquip(carrier, blade.id, "test", true)
    local n, hp1, hp2 = owner:getHandcardNum(), near.hp, other.hp
    local used, decisions = 0, 0
    fixture.withSkillRequests(room, "qiao__huocai", {
      askToChooseToMoveCardInBoard = function() return {carrier,receiver} end,
      askToChooseCards = function() return {blade.id} end,
    }, function()
      fixture.withSkillRequests(room, "qiao__qingdu", {
        askToChoosePlayers = function(_, _, params)
          used = used + 1
          assert(table.contains(params.targets,near) and table.contains(params.targets,other))
          return {near,other}
        end,
        askToSkillInvoke = function() return true end,
        askToChoice = function()
          decisions = decisions + 1
          return decisions == 1 and "qiao_face_down" or "qiao_face_up"
        end,
      }, function()
        room:damage{from=receiver,to=far,damage=1}
        room:damage{from=receiver,to=far,damage=1}
      end)
    end)
    lu.assertEquals({used, decisions, near.hp, other.hp}, {1,2,hp1-1,hp2-1})
    lu.assertEquals({owner.faceup,owner:getHandcardNum(),near:getHandcardNum(),other:getHandcardNum()}, {true,n+2,1,1})
    lu.assertEquals({room:getCardArea(blade.id),room:getCardOwner(blade.id).id}, {Card.PlayerEquip,receiver.id})
  end)
end

function suite:testZhejiUsesSourceFactionEquipmentAndRecipientUsesDifferentCard()
  scene(function(room, p, attacker, carrier, receiver)
    install(room,p,spy,"wei")
    room:changeKingdom(carrier,attacker.kingdom)
    local blade = room:printCard("qiao__blade", Card.Spade, 5)
    room:moveCardIntoEquip(carrier, blade.id, "test", true)
    local peach = give(room,receiver)
    room:setPlayerProperty(receiver,"hp",receiver.maxHp - 1)
    fixture.withSkillRequests(room, "qiao__zheji", {
      askToChoosePlayers = function(_, _, params)
        local target = params.prompt == "#qiao__zheji-from" and carrier or receiver
        assert(table.contains(params.targets,target))
        return {target}
      end,
      askToChooseCard = function() return blade.id end,
      askToUseCard = function(_, who)
        assert(who == receiver)
        return {from=who,tos={who},card=Fk:getCardById(peach)}
      end,
    }, function() room:damage{from=attacker,to=p,damage=1} end)
    lu.assertEquals({room:getCardOwner(blade.id).id,room:getCardArea(blade.id),receiver.hp}, {receiver.id,Card.PlayerHand,receiver.maxHp})
    local commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
    lu.assertNil(commander.viewAsCardForClient(p,spy))
    p.dying = true
    lu.assertEquals(commander.viewAsCardForClient(p,spy).trueName,"analeptic")
  end)
end

function suite:testCoverFreesSlotBeforeAllyOverflowAndBeforeWinner()
  scene(function(room, p, ally, second, third, last)
    install(room,p,spy,"qun"); hide(room,p)
    p:revealGeneral(true)
    room:changeKingdom(second,"qun"); room:changeKingdom(third,"qun")
    hide(room,last); room:setPlayerMark(last,"__heg_kingdom","qun")
    last:revealGeneral(false)
    lu.assertEquals({p.general,p.kingdom,last.kingdom}, {spy,"wei","qun"})
    room:changeKingdom(second,"shu")
    p:hideGeneral(false)
    lu.assertEquals(p.kingdom,"qun")
    for _, who in ipairs(room.alive_players) do
      if who ~= p then room:setPlayerProperty(who,"kingdom","qun") end
    end
    lu.assertEquals(room:getGameMode():getWinner(ally),"")
    lu.assertEquals({p.general,p.kingdom}, {spy,"wei"})
  end)
end

function suite:testSpyDiesAsTrueFactionAndMayOverflow()
  scene(function(room, p, _, _, killer)
    install(room,p,spy,"qun"); hide(room,p); p:revealGeneral(true)
    for i=2,5 do room:changeKingdom(room.players[i],"wei") end
    room:killPlayer{who=p,killer=killer}
    lu.assertEquals({p.dead,p.general,p.kingdom},{true,spy,"wild"})
  end)
end

function suite:testRebelFriendlyKillAwardsAndStartsRecruitmentBeforeDetermination()
  scene(function(room, p, victim, _, hidden)
    install(room,p,zhang,"qun")
    hide(room,hidden)
    local n = p:getHandcardNum()
    local declarations = 0
    fixture.withSkillRequests(room,I.invitation,{askToChoice=function(_,who,params)
      if who == p then declarations = declarations + 1; return params.choices[1] end
      return "Cancel"
    end},function() room:killPlayer{who=victim,killer=p} end)
    lu.assertEquals({victim.dead,declarations,p:getMark("qiao_baoshi_reward")},{true,1,1})
    assert(p:getHandcardNum() > n)
    local founded = p.kingdom
    room:changeKingdom(p,"wu")
    lu.assertEquals(p.kingdom,founded)
  end)
end


function suite:testSecondRebelRechecksMajorityAfterFirstCardFinishes()
  scene(function(room, a,b,c,d,e,f,g,last)
    install(room,a,wei,"wei"); install(room,b,zhang,"qun")
    room:setCurrent(a)
    room:changeKingdom(c,"wei"); room:changeKingdom(d,"qun")
    room:changeKingdom(e,"wu"); room:changeKingdom(f,"jin"); room:changeKingdom(g,"han")
    hide(room,last); room:setPlayerMark(last,"__heg_kingdom","shu")
    room:setTag("qiao_rebel_state",{})
    local declarations, invitations, during = {}, {}, nil
    local card = Fk:cloneCard("qiao__peach")
    local trigger = room.logic.trigger
    function room.logic:trigger(t, target, data, ...)
      if t == fk.CardUsing and data.card == card then
        last:revealGeneral(false)
        during = #declarations
      end
      return trigger(self,t,target,data,...)
    end
    fixture.withSkillRequests(room,I.invitation,{askToChoice=function(_,who,params)
      if params.prompt == "#qiao_rebel-found" then
        table.insert(declarations,who.id)
        return params.choices[1]
      end
      table.insert(invitations,who.id)
      return params.choices[1] or "Cancel"
    end},function()
      room:setPlayerProperty(a,"hp",a.maxHp-1)
      room:useCard{from=a,tos={a},card=card}
    end)
    lu.assertEquals(during,0)
    lu.assertEquals(declarations,{a.id})
    lu.assertEquals(#invitations,2)
    lu.assertFalse(table.contains(invitations,c.id))
    lu.assertEquals(b.kingdom,"qun")
  end)
end

function suite:testSpyRevealingDeputyAtCapacityMustRevealMainFirst()
  scene(function(room,p,ally,c,d,e,realAlly)
    local liuxie, mizhao = "qiao_heg__han001", Fk.skills["qiao__skill_han001_2"]
    fixture.installDualGenerals(room, p, {main = spy, deputy = liuxie, kingdom = "qun"})
    hide(room, p)
    room:setPlayerMark(p, "__heg_kingdom", "wei")
    for _, teammate in ipairs({c,d,e}) do room:changeKingdom(teammate,"qun") end
    room:changeKingdom(realAlly, "wei")
    -- 暗置时按群、魏、汉三个势力计。群已满，明置叛谍回魏之后只计群、汉。
    lu.assertEquals(mizhao:getMinCardNum(p), 3)
    p:revealGeneral(true)
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom},{spy,liuxie,"wei"})
    lu.assertEquals(mizhao:getMinCardNum(p), 2)
    lu.assertEquals(ally.kingdom,"qun")
  end)
end
local function openWithPairs(options, ask)
  local original = S.ask
  S.ask = ask
  local ok, room = pcall(rooms.createRoom, options)
  S.ask = original
  assert(ok, room)
  return room
end

local function playHiddenMizhao(full, yielding, reject, defer)
  local liuxie, name = "qiao_heg__han001", "qiao__skill_han001_2"
  local backend = FkTest.createFakeRoom({1, 2, 3, 4, 5, 6, 7, 8})
  backend._session_data = json.encode{
    qiao_faction_ban_v1 = {version = 1, winners = {"han", "jin"}, banned = {}},
  }
  local room = openWithPairs({mode = "qiao_free_mode", realSelection = true, backend = backend,
    settings = {qiao_debug_mode = true, qiao_faction_ban_enabled = true,
      qiao_guest_replacement = true, qiao_kingdom_limit = 4, qiao_defer_kingdom = defer == true}}, function(_, players)
    local replies = {}
    for i, p in ipairs(players) do
      local prefix = i % 2 == 0 and "qiao_test__qun" or "qiao_test__wu"
      replies[p] = i == 1 and {spy, liuxie} or {prefix .. "_1", prefix .. "_2"}
    end
    if not defer then FkTest.setNextReplies(players[1], {{"qun"}}) end
    return replies
  end)
  local ok, err
  FkTest.runInRoom(function()
    ok, err = xpcall(function()
      local owner, recipient = room.players[1], room.players[2]
      local guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
      local entry = guest.factionsOf(room, liuxie)
      lu.assertEquals(entry.source, "guest")
      lu.assertTrue(table.contains(entry.kingdoms, "qun"))
      lu.assertEquals({owner.general, owner.deputyGeneral, owner.kingdom}, {"anjiang", "anjiang", "unknown"})
      if defer then
        lu.assertItemsEquals(Deferred.options(room,owner), {"wei","qun"})
        lu.assertNil(I.spyCover(owner))
      else
        lu.assertEquals({owner:getMark("__heg_kingdom"), I.spyCover(owner)}, {"wei", "qun"})
      end
      recipient:revealGeneral(false)
      room.players[3]:revealGeneral(false)
      lu.assertEquals({recipient.kingdom, room.players[3].kingdom}, {"qun", "wu"})
      local hidden = room.players[4]
      if full then
        -- 公开桌面完全相同：四群、一魏；其中一群的主将暗置。
        install(room, hidden, yielding and diaochan or "qiao_test__qun_1", "qun")
        hide(room, hidden)
        hidden:revealGeneral(true)
        room:changeKingdom(room.players[3], "wei")
        for i = 5, 6 do
          install(room, room.players[i], "qiao_test__qun_1", "qun")
        end
      end
      for _, p in ipairs(room.players) do clear(room, p) end
      local id = give(room, owner)
      local extra = (full or not reject) and give(room, owner, "qiao__jink")
      -- 三张备选防止客户端因只剩两张牌而自动选满。
      local spare = extra and give(room, owner, "qiao__slash")
      room:setCurrent(owner)
      owner.phase = Player.Play
      owner:prelightSkill(Fk.skills[name], true)
      local reply, prompt
      local clientRoom = __dofile("../../../tests/support/client_room.lua")
      clientRoom.run(room, function(players)
        local me = players[owner.seat]
        for _, other in ipairs(players) do
          if other ~= me then
            for _, mark in ipairs({"__heg_general", "__heg_deputy", "__heg_init_kingdom", "__heg_kingdom"}) do
              other.mark[mark] = nil
            end
          end
        end
        local client = Fk:getBoardGame("qiao_free_mode").client_klass:new(ClientInstance.client)
        local handler = client.request_handlers.PlayCard:new(me)
        handler:setup()
        lu.assertEquals({Fk.skills[name]:getMinCardNum(me), handler:skillButtonValidity(name)}, {2, not not extra})
        if not extra then handler:_finish(); return end
        prompt = Fk.skills[name]:prompt(me)
        handler:selectSkill(name, {selected = true})
        handler:update("CardItem", id, "click", {selected = true})
        handler:update("Photo", recipient.id, "click", {selected = true})
        lu.assertEquals(handler.pendings, {id})
        lu.assertFalse(handler:feasible())
        handler:update("CardItem", extra, "click", {selected = true})
        lu.assertTrue(handler:feasible())
        local notify = ClientInstance.notifyUI
        ClientInstance.notifyUI = function(_, command, payload)
          if command == "ReplyToServer" then reply = payload end
        end
        local sent, failure = pcall(handler.doOKButton, handler)
        ClientInstance.notifyUI = notify
        handler:_finish()
        assert(sent, failure)
      end)
      if full then lu.assertEquals({hidden.general, hidden.kingdom}, {"anjiang", "qun"}) end
      if reject then
        room:handleUseCardReply(owner, FkTest.ReplyUseSkill(name, {recipient}, {id}))
        lu.assertEquals({owner.kingdom, owner.general, owner.deputyGeneral}, {"unknown","anjiang","anjiang"})
        lu.assertEquals(owner:usedSkillTimes(name, Player.HistoryPhase), 0)
        lu.assertItemsEquals(owner:getCardIds("h"), extra and {id, extra, spare} or {id})
        lu.assertEquals(recipient:getCardIds("h"), {})
        if full then lu.assertEquals({hidden.general, hidden.kingdom}, {"anjiang", "qun"}) end
        return
      end
      lu.assertItemsEquals(reply.card.subcards, {id, extra})
      lu.assertEquals(prompt, "#qiao__skill_han001_2-prompt:::2")
      local asks, original = 0, room.askToUseActiveSkill
      function room:askToUseActiveSkill(who, params)
        if params.skill_name == "choose_cards_skill" and params.extra_data.skillName == name then
          asks = asks + 1
        end
        return original(self, who, params)
      end
      if defer then FkTest.setNextReplies(owner, {{"qun"}}) end
      room:handleUseCardReply(owner, reply)
      room.askToUseActiveSkill = original
      if full and not yielding then
        lu.assertEquals({owner.general, owner.deputyGeneral, owner.kingdom}, {spy, liuxie, "wei"})
      else
        lu.assertEquals({owner.general, owner.deputyGeneral, owner.kingdom}, {"anjiang", liuxie, "qun"})
      end
      if yielding then lu.assertEquals({hidden.general, hidden.kingdom}, {diaochan, "han"}) end
      lu.assertEquals(owner:usedSkillTimes(name, Player.HistoryPhase), 1)
      lu.assertItemsEquals(recipient:getCardIds("h"), {id, extra})
      lu.assertItemsEquals(owner:getCardIds("h"), {spare})
      lu.assertEquals(asks, 0)
    end, debug.traceback)
  end)
  assert(ok, err)
end

function suite:testDoubleHiddenSpyCannotUseMizhaoWithOneHandCard()
  playHiddenMizhao(false, false, true)
end

function suite:testDoubleHiddenSpyPaysMizhaoBeforeRevealing()
  playHiddenMizhao(false, false)
end

function suite:testMizhaoPaysBeforeChoosingCoveredPairAtCapacity()
  playHiddenMizhao(true, true, false, true)
end

function suite:testMizhaoAtCapacityWhenDiaochanYields()
  playHiddenMizhao(true, true)
end

function suite:testInsufficientMizhaoDoesNotExposeDiaochanOrUseSkill()
  playHiddenMizhao(true, true, true)
end

function suite:testMizhaoAtCapacityWithAnOrdinaryHiddenMain()
  playHiddenMizhao(true, false)
end

function suite:testNativeOpeningStoresRealFactionAndRevealsAllThreePrintedCards()
  local native = openWithPairs({mode="qiao_free_mode",realSelection=true,
    settings={qiao_debug_mode=true,qiao_faction_ban_enabled=false,qiao_kingdom_limit=6}}, function(room, players)
    local replies = {}
    for i,p in ipairs(players) do
      local k = ({"wei","qun","qun","wu","shu","han","jin","jin"})[i]
      local prefix = "qiao_test__" .. k
      replies[p] = {({wei,zhang,spy})[i] or prefix .. "_1", prefix .. "_2"}
    end
    return replies
  end)
  local ok, failure
  FkTest.runInRoom(function()
    ok, failure = xpcall(function()
      local spySeat
      for _, player in ipairs(native.players) do
        local main = player:getMark("__heg_general")
        if main == spy then spySeat = player end
        if main == wei or main == zhang then
          assert(I.isRebel(player))
          player:revealGeneral(false)
          assert(player:hasSkill(main == wei and "qiao__qingdu" or "qiao__shouzhong"))
        end
      end
      assert(spySeat)
      lu.assertEquals({spySeat.general,spySeat:getMark("__heg_kingdom"),I.spyCover(spySeat)},{"anjiang","wei","qun"})
      spySeat:revealGeneral(true)
      lu.assertEquals(spySeat.kingdom,"qun")
      spySeat:revealGeneral(false)
      lu.assertEquals(spySeat.kingdom,"wei")
      assert(spySeat:hasSkill("qiao__tuidao"))
    end,debug.traceback)
  end)
  assert(ok,failure)
end

function suite:testCommanderWineSavesDyingBorrowerAndGrantsXianzhenying()
  scene(function(room, owner, borrower)
    local commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
    install(room,owner,spy,"wei")
    room:changeKingdom(borrower,"wei")
    owner:hideGeneral(false)
    owner:revealGeneral(false)
    local source = assert(commander.source(room,spy))
    assert(commander.sourceAuthorizedFor(room,source,borrower))
    local main = borrower.general
    lu.assertFalse(commander.payCost(borrower,source,false))
    lu.assertEquals(borrower.general,main)
    clear(room,borrower)
    local asks = 0
    fixture.withSkillRequests(room,commander.ABILITY_SKILL,{
      askToChoice = function() return "mainGeneral" end,
    },function()
      fixture.withSkillRequests(room,"peach",{askToUseCard=function(self,who,params)
        if who ~= borrower then return nil end
        asks = asks + 1
        assert(who.dying and params.extra_data.analepticRecover and asks == 1)
        return self:handleUseCardReply(who,{
          card={skill=commander.ABILITY_SKILL,subcards={}},targets={who.id},interaction_data=spy
        },params)
      end},function()
        room:setPlayerProperty(borrower,"hp",1)
        room:loseHp(borrower,1,"test")
      end)
    end)
    lu.assertEquals({asks,borrower.dead,borrower.dying,borrower.hp}, {1,false,false,1})
    lu.assertEquals(borrower.general,"qiao_heg__retinue_xianzhenying")
  end)
end

function suite:testCollectionExcludesUndeterminedEvenWithFreeAssignment()
  local room = rooms.createRoom{mode=Modes.collection, realSelection=true,
    settings={qiao_debug_mode=true, qiao_faction_ban_enabled=false}}
  lu.assertFalse(table.contains(room:getGameMode().whitelist, Modes.undeterminedPack))
  lu.assertEquals(Fk:translate(Modes.undeterminedPack), "未定")
  local offers = {"qiao_test__qun_1", "qiao_test__qun_2"}
  local guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
  lu.assertEquals(guest.pairKingdoms(room, diaochan, offers[2]), {})
  local model = S.askData(room, offers).component.model.prop
  lu.assertEquals(model.extraData.excludedPack, Modes.undeterminedPack)
  for _, name in ipairs({wei, zhang, spy, diaochan}) do
    lu.assertFalse(table.contains(room.general_pile, name))
    for _, p in ipairs(room.players) do
      lu.assertNotEquals(p:getMark("__heg_general"), name)
      lu.assertNotEquals(p:getMark("__heg_deputy"), name)
    end
    lu.assertFalse(S.offered(room, {name}, name))
    lu.assertFalse(S.canPair(room, name, offers[2]))
    local result = assert(S.validate(room, offers, {name, offers[2]}))
    lu.assertTrue(result.fallback)
  end
  local ok, err
  FkTest.runInRoom(function()
    ok, err = xpcall(function()
      local p = room.players[1]
      local animations = trackIdentityAnimations(room)
      install(room, p, diaochan, "qun")
      hide(room, p)
      p:revealGeneral(true)
      p:revealGeneral(false)
      lu.assertNil(I.spyCover(p))
      install(room, p, zhang, "qun")
      lu.assertFalse(I.isRebel(p))
      lu.assertNil(room:getTag("qiao_rebel_state"))
      lu.assertEquals(animations, {})
    end, debug.traceback)
  end)
  assert(ok, err)
end

-- Seed one seat's two offered cards, then use the normal ChooseGeneral request,
-- same-name validation, opening marks and native reveal events for both directions.
local function chooseDiaochanVersion(from, to)
  local partner = "qiao_test__qun_2"
  local ask, seat = S.ask
  S.ask = function(room, players, offers, assigned)
    seat = players[1]
    offers[seat] = {from, partner}
    local model = S.askData(room, offers[seat]).component.model.prop
    assert(not model.convertDisabled and not S.freeAssign(room))
    assert(table.contains(model.extraData.pairing[to], partner))
    assert(not S.canPair(room, from, to))
    FkTest.setNextReplies(seat, {{to, partner}})
    return ask(room, players, offers, assigned)
  end
  local started, room = pcall(rooms.createRoom, {mode=Modes.free, realSelection=true,
    settings={_mode={[Modes.sameConvertSetting]=true, qiao_kingdom_limit=6}}})
  S.ask = ask
  assert(started, room)
  local ok, err
  FkTest.runInRoom(function()
    ok, err = xpcall(function()
      local basic, alternate = Fk.generals[ordinary], Fk.generals[diaochan]
      lu.assertEquals(alternate:getSkillNameList(), basic:getSkillNameList())
      lu.assertEquals(alternate.companions, basic.companions)
      lu.assertEquals({alternate.trueName, alternate.gender, alternate.maxHp, alternate.kingdom},
        {basic.trueName, basic.gender, basic.maxHp, "han"})
      lu.assertTrue(S.canPair(room, diaochan, "qiao_test__han_2"))
      lu.assertEquals({seat:getMark("__heg_general"),seat:getMark("__heg_deputy")}, {to,partner})
      local animations = trackIdentityAnimations(room)
      seat:revealGeneral(true)
      lu.assertEquals({seat.general,seat.kingdom},{"anjiang","qun"})
      lu.assertEquals(animations,{})
      seat:revealGeneral(false)
      lu.assertEquals({seat.general,seat.kingdom},{to,to == diaochan and "han" or "qun"})
      lu.assertEquals(animations, to == diaochan and {{"qiao_spy_revealed",seat.id,to,false}} or {})
      for _, name in ipairs(basic:getSkillNameList()) do lu.assertTrue(seat:hasSkill(name)) end
    end, debug.traceback)
  end)
  assert(ok, err)
end

function suite:testFreeModeConvertsOrdinaryDiaochanToHanSpy()
  chooseDiaochanVersion(ordinary, diaochan)
end

function suite:testFreeModeConvertsHanSpyBackToOrdinaryDiaochan()
  chooseDiaochanVersion(diaochan, ordinary)
end

local function withSelectionClient(fn)
  local client = Fk:getBoardGame(Modes.free).client_klass:new({ notifyUI = function() end })
  client.settings = {gameMode = Modes.free}
  client.disabled_packs, client.disabled_generals = {}, {}
  local previous = ClientInstance
  ClientInstance = client
  local ok, err = xpcall(fn, debug.traceback, client, require "packages.freekill-core.ltk.client.util")
  ClientInstance = previous
  assert(ok, err)
end

-- 固定五张候选，不发隐士。普通选将用同一席的配将表检查弹窗、点选、确认和实际落将。
local function ordinarySpyConversion(banHan)
  local backend = FkTest.createFakeRoom({1,2,3,4,5,6,7,8})
  backend._session_data = json.encode{
    qiao_faction_ban_v1 = {version=1, winners={banHan and "han" or "wu","shu"}, banned={}},
  }
  local cao = "qiao_heg__am_wei077"
  local deputy = banHan and ordinary or diaochan
  local ask, seat, dialog = S.ask
  local room = openWithPairs({mode=Modes.free, realSelection=true, backend=backend,
    settings={_mode={[Modes.sameConvertSetting]=true}, qiao_faction_ban_enabled=true,
      qiao_guest_replacement=false, qiao_wild_count=12, qiao_defer_kingdom=true}},
    function(r, players, offers, assigned)
      seat = players[1]
      offers[seat] = {"qiao_test__qun_1","qiao_test__qun_2",ordinary,cao,"qiao_heg__qun001"}
      for i = 2, #players do
        local base = i % 2 == 0 and "qiao_test__wei_" or "qiao_test__jin_"
        offers[players[i]] = {base..(i // 2 * 2 - 1),base..(i // 2 * 2)}
      end
      dialog = S.askData(r, offers[seat], nil, nil, seat.seat, seat)
      FkTest.setNextReplies(seat, {{cao,deputy}})
      return ask(r, players, offers, assigned)
    end)
  local prop = dialog.component.model.prop
  local extra = prop.extraData
  lu.assertEquals(table.contains(room:getBanner("qiao_banned_kingdoms"),"han"), banHan)
  lu.assertFalse(prop.convertDisabled or extra.locked or extra.freeAssign)
  lu.assertNil(extra.yinshi)
  lu.assertTrue(extra.wild[cao])
  lu.assertEquals(extra.pairing[diaochan] ~= nil, not banHan)
  lu.assertEquals({seat:getMark("__heg_general"),seat:getMark("__heg_deputy")}, {cao,deputy})
  lu.assertFalse(table.contains(room:getTag("qiao_selection_fallbacks"),seat.id))
  withSelectionClient(function(client, ui)
    local rule = Fk.choose_general_rule[prop.ruleType]
    client:notifyUI("CustomDialog",dialog)
    lu.assertEquals(table.contains(ui:getSameGenerals(ordinary),diaochan), not banHan)
    lu.assertEquals(rule.card_filter(diaochan, {}, prop.generals, extra), not banHan)
    lu.assertEquals(rule.card_filter(diaochan, {cao}, prop.generals, extra), not banHan)
    lu.assertEquals(rule.feasible({cao,diaochan}, prop.generals, extra), not banHan)
    lu.assertTrue(rule.feasible({cao,ordinary}, prop.generals, extra))
    lu.assertFalse(rule.feasible({ordinary,cao}, prop.generals, extra))
    client:notifyUI("CancelRequest")
    lu.assertNil(client.selectionPairing)
  end)
end

function suite:testOrdinaryBannedHanHidesSpyEvenWithWildMain()
  ordinarySpyConversion(true)
end

function suite:testOrdinaryAllowedHanKeepsWildMainAndConvertedDeputy()
  ordinarySpyConversion(false)
end

function suite:testRedrawUpdatesOrdinaryConversionListAndFreeAssignStaysOpen()
  scene(function() end)
  withSelectionClient(function(client, ui)
    local other = "qiao_test__qun_1"
    local function open(extra)
      client:notifyUI("CustomDialog", {component={model={prop={ruleType=S.rule,extraData=extra}}}})
    end
    open({pairing={[other]={}}})
    lu.assertEquals(ui:getSameGenerals(ordinary), {})
    client:notifyUI("UpdateMiniGame", {1,other,ordinary,{pairing={[ordinary]={},[diaochan]={}}}})
    lu.assertTrue(table.contains(ui:getSameGenerals(ordinary),diaochan))
    client:notifyUI("UpdateMiniGame", {1,ordinary,other,{pairing={[other]={}}}})
    lu.assertEquals(ui:getSameGenerals(ordinary), {})
    open({freeAssign=true, pairing={[other]={}}})
    lu.assertNil(client.selectionPairing)
    lu.assertTrue(table.contains(ui:getSameGenerals(ordinary),diaochan))
  end)
end

local function onlySpyPair(room, p)
  install(room, p, spy, "qun")
  hide(room, p)
  room:setPlayerMark(p, "__heg_kingdom", "wei")
  local options = S.validate(room, {spy,"qiao_test__qun_2"}, {spy,"qiao_test__qun_2"}).kingdoms
  lu.assertEquals(options, {"qun"})
  Deferred.store(room, p, options)
end

local function onlyAlive(room, p, ally)
  for _, who in ipairs(room.players) do
    if who ~= p and who ~= ally then
      who.dead = true
      table.removeOne(room.alive_players, who)
    end
  end
end

function suite:testDeferredCoveredSpyCannotWinForQunWhileBothHidden()
  scene(function(room,p,ally)
    onlySpyPair(room,p)
    onlyAlive(room,p,ally)
    lu.assertEquals(ally.kingdom,"qun")
    local winners = room:getGameMode():getWinner(room.players[3])
    lu.assertTrue(winners == "", "hidden spy assigned to Qun as winner")
    lu.assertEquals(p.general, "anjiang")
  end)
end

function suite:testSoleDeferredCoveredSpyWinsForWei()
  scene(function(room,p,ally)
    onlySpyPair(room,p)
    onlyAlive(room,p)
    local winners = room:getGameMode():getWinner(room.players[3])
    lu.assertEquals(p.kingdom, "wei")
    lu.assertTrue(type(winners)=="table" and table.contains(winners,p) and not table.contains(winners, ally))
  end)
end

function suite:testDoubleHiddenDeferredSpyDiesAsTrueFaction()
  scene(function(room,p,_,_,killer)
    onlySpyPair(room,p)
    room:killPlayer{who=p,killer=killer}
    lu.assertEquals({p.dead,p.general,p.kingdom},{true,spy,"wei"})
  end)
end

function suite:testQunArraySummonsPendingSpyDeputy()
  summonSpy("qun", "qiao_heg__qun024", true, true)
end
function suite:testWeiArraySummonsPendingSpyMain()
  summonSpy("wei", "qiao_heg__wei018", false, true)
end

local zhanglu = "qiao_heg__qunwei048"

-- 只替代八人的选将回包，保留原生候选、武将牌移除、明置与声明。
local function openingWithSpy(partner, fn)
  local native = openWithPairs({mode="qiao_free_mode", realSelection=true,
    settings={qiao_debug_mode=true, qiao_faction_ban_enabled=false, qiao_kingdom_limit=6,
      qiao_defer_kingdom=true}}, function(room, players)
    local replies = {}
    for i, p in ipairs(players) do
      local prefix = "qiao_test__" .. ({"wei","qun","wu","shu","han","jin","wu","shu"})[i]
      replies[p] = i == 1 and {spy,partner} or {prefix .. "_1",prefix .. "_2"}
    end
    return replies
  end)
  local ok, err
  FkTest.runInRoom(function()
    ok, err = xpcall(fn, debug.traceback, native, native.players[1])
  end)
  assert(ok, err or "房间未完成结算")
end

function suite:testForeignRemovalRevealsUndecidedSpyMainAndKeepsZhanglu()
  openingWithSpy(zhanglu, function(room, p)
    local events = trackIdentityAnimations(room)
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom}, {"anjiang","anjiang","unknown"})
    lu.assertItemsEquals(Deferred.options(room,p), {"wei","qun"})
    lu.assertNil(I.spyCover(p))
    room:setCurrent(room.players[2])
    H.removeGeneral(p, false)
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom}, {spy,"anjiang","wei"})
    lu.assertFalse(require("packages.qiao.pkg.qiao_mode.rules.general_discard").contains(room, spy))
    lu.assertNil(Deferred.options(room,p))
    lu.assertNil(I.spyCover(p))
    p:revealGeneral(true)
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom}, {spy,zhanglu,"wei"})
    lu.assertEquals(events, {})
  end)
end

function suite:testOrdinaryWeiSpyMainResistsRemovalWithoutGainingSpyIdentity()
  openingWithSpy("qiao_test__wei_2", function(room, p)
    local events = trackIdentityAnimations(room)
    room:setCurrent(room.players[2])
    H.removeGeneral(p, false)
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom}, {spy,"anjiang","wei"})
    lu.assertNil(I.spyCover(p))
    lu.assertFalse(I.publiclyProtected(p, false)) -- 变更、交换仍按普通配法
    lu.assertTrue(Exchange.isRemovalProtected(p, false))
    H.removeGeneral(p, false)
    lu.assertEquals(p.general, spy)
    lu.assertEquals(events, {})
  end)
end

function suite:testHanSpyDiaochanCannotBeRemovedEvenByDirectEvent()
  scene(function(room, p, other)
    local discard = require "packages.qiao.pkg.qiao_mode.rules.general_discard"
    install(room,p,diaochan,"han")
    hide(room,p)
    room:setCurrent(other)
    local received
    discard.removeTo(p, false, "test", function(name) received = name end)
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom}, {diaochan,"anjiang","han"})
    lu.assertNil(received)
    lu.assertFalse(discard.contains(room,diaochan))
    lu.assertNil(I.spyCover(p))
    H.removeGeneral(p, false)
    lu.assertEquals(p.general,diaochan)
  end)
end

function suite:testPrintedSpyDoesNotProtectDeputyOrOrdinaryDiaochan()
  scene(function(room,p,other)
    fixture.installDualGenerals(room,p,{main="qiao_test__wei_1",deputy=spy,kingdom="wei"})
    room:setCurrent(other)
    H.removeGeneral(p, true)
    lu.assertTrue(Exchange.isSoldier(p.deputyGeneral))
    install(room,other,ordinary,"qun")
    H.removeGeneral(other, false)
    lu.assertTrue(Exchange.isSoldier(other.general))
  end)
end

function suite:testHiddenPrintedSpyExcludedFromCommanderCostBeforeDeclaration()
  openingWithSpy(zhanglu, function(room,p)
    local commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
    local source = {holder_id=room.players[2].id}
    lu.assertTrue(Exchange.isRemovalProtected(p,false))
    lu.assertEquals(commander.costCandidates(p,source), {true})
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom}, {"anjiang","anjiang","unknown"})
    lu.assertItemsEquals(Deferred.options(room,p), {"wei","qun"})
    FkTest.setNextReplies(p, {{"wei"}})
    p:revealGeneral(true)
    lu.assertNil(I.spyCover(p))
    lu.assertEquals(commander.costCandidates(p,source), {true})
    p:revealGeneral(false)
    lu.assertEquals(commander.costCandidates(p,source), {true})
  end)
end

function suite:testFeiluCanChooseHiddenMainThenRevealsAndPreventsRemoval()
  scene(function(room,p,other)
    install(room,p,spy,"wei")
    hide(room,p)
    install(room,other,"qiao_heg__jin024","jin")
    room:setCurrent(other)
    local choices
    p.hp = 0
    fixture.withSkillRequests(room,"qiao__skill_jin024_2",{
      askToSkillInvoke = function() return true end,
      askToOptions = function() return {"#qiao__skill_jin024_2-opt1"} end,
      askToChoice = function(_, who, params)
        lu.assertEquals(who.id, other.id)
        choices = params.choices
        return "mainGeneral"
      end,
    },function() room.logic:trigger(fk.EnterDying, p, {who=p}) end)
    lu.assertEquals(choices, {"mainGeneral","deputyGeneral"})
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom}, {spy,"anjiang","wei"})
    lu.assertFalse(require("packages.qiao.pkg.qiao_generals.util.quan_common").canRemoveOrdinaryPosition(p,false))
  end)
end

function suite:testOwnFeiluCannotSelectOrRevealHiddenSpyMain()
  scene(function(room,p)
    install(room,p,spy,"wei")
    p:hideGeneral(false)
    room:setCurrent(p)
    local skill = "qiao__skill_jin024_2"
    room:handleAddLoseSkills(p,skill)
    p.hp = 0
    fixture.withSkillRequests(room,skill,{
      askToSkillInvoke = function() return true end,
      askToOptions = function() return {"#qiao__skill_jin024_2-opt1"} end,
      askToChoice = function() error("仅副将可移除，不应再询问位置") end,
    },function() room.logic:trigger(fk.EnterDying, p, {who=p}) end)
    lu.assertEquals({p.general,Exchange.actualGeneral(p,false)}, {"anjiang",spy})
    lu.assertTrue(Exchange.isSoldier(p.deputyGeneral))
  end)
end

local function keepUndecidedMain(choice)
  openingWithSpy(zhanglu, function(room, p)
    local events = trackIdentityAnimations(room)
    lu.assertNil(I.spyCover(p))
    FkTest.setNextReplies(p, {{choice}})
    p:revealGeneral(true)
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom}, {"anjiang",zhanglu,choice})
    if choice == "qun" then lu.assertEquals(I.spyCover(p),"qun") else lu.assertNil(I.spyCover(p)) end
    p:revealGeneral(false)
    lu.assertEquals(p.kingdom, "wei")
    lu.assertEquals(#events, choice == "qun" and 1 or 0)
  end)
end

function suite:testZhangluDeclaresQunAndSpyReturnsToWei()
  keepUndecidedMain("qun")
end

function suite:testZhangluDeclaresWeiWithoutSpyIdentity()
  keepUndecidedMain("wei")
end

function suite:testOnlyCoveredPairPreventsForeignMainRemovalEvenWhileHidden()
  openingWithSpy("qiao_test__qun_2", function(room,p)
    lu.assertEquals(Deferred.options(room,p), {"qun"})
    lu.assertEquals(I.spyCover(p),"qun")
    room:setCurrent(room.players[2])
    H.removeGeneral(p,false)
    lu.assertEquals({p.general,p.deputyGeneral,p.kingdom},{spy,"anjiang","wei"})
  end)
end

local function checkFenye(main, kingdom, canTurn)
  scene(function(room, weiSeat, qunSeat, dying, _, _, dongfu)
    local to = kingdom == "wei" and weiSeat or qunSeat
    install(room, dongfu, "qiao_heg__han059", "han")
    install(room, to, main, kingdom)
    if main == spy and kingdom == "qun" then
      hide(room, to)
      room:setPlayerMark(to, "__heg_kingdom", "wei")
      to:revealGeneral(true)
      lu.assertEquals({ to.general, to.kingdom }, { "anjiang", "qun" })
    end
    local name, prompts = "qiao__skill_han059_2", 0
    local role, stored, departed = to.role, to:getMark("__heg_kingdom"), to.tag.qiao_departed_kingdom
    local before, data = to:getHandcardNum(), { who = dying }
    fixture.withSkillRequests(room, name, {
      askToChoosePlayers = function(_, _, params)
        lu.assertTrue(table.contains(params.targets, to))
        return { to }
      end,
      askToSkillInvoke = function()
        prompts = prompts + 1
        return true
      end,
    }, function()
      room.logic:trigger(fk.EnterDying, dying, data)
      room.logic:trigger(fk.AfterDying, dying, data)
    end)
    lu.assertEquals(to:getHandcardNum(), before + 1)
    lu.assertTrue(dongfu:hasSkill(name))
    if canTurn then
      lu.assertEquals({ prompts, to.kingdom, to.role, to:getMark("__heg_kingdom") }, { 1, "wild", "wild", "wild" })
      lu.assertEquals(to.tag.qiao_departed_kingdom, kingdom)
    else
      lu.assertEquals({ prompts, to.kingdom, to.role, to:getMark("__heg_kingdom") }, { 0, kingdom, role, stored })
      lu.assertEquals(to.tag.qiao_departed_kingdom, departed)
    end
  end)
end

function suite:testFenyeRebelDrawsWithoutTurningWild()
  checkFenye(zhang, "qun", false)
end

function suite:testFenyeCoveredSpyDrawsWithoutTurningWild()
  checkFenye(spy, "qun", false)
end

function suite:testFenyeOrdinaryWeiPairCanTurnWild()
  checkFenye(spy, "wei", true)
end

return {name="qiao_rebel_spy"}
