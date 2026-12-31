local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local clientRoom = __dofile("../../../tests/support/client_room.lua")
local Asc = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Han = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_han"
local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_wei"
local Shu = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_shu"
local Grants = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_lord_grants"
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local H = require "packages.hegemony.util"

Testziqiao_fa_lords_hws = {
  setup = function()
    rooms.createRoom {mode = "ziqiao_heg_mode", realSelection = true,
      settings = {ziqiao_faction_ban_enabled = false}}
  end,
  tearDown = rooms.clearRoom,
}
local T = Testziqiao_fa_lords_hws

local function scenario(fn)
  local done = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    fixture.installBlankGenerals(room, {"han", "wei", "shu", "wu", "qun", "jin", "wei", "shu"})
    fn(room, table.unpack(room.players))
    done = true
  end)
  lu.assertTrue(done)
end
local function ascend(room, lord, code)
  local kingdom = code:sub(1,3)
  if code:startsWith("wei") then kingdom = "wei" end
  local normal = "ziqiao_heg__" .. code
  local version = "ziqiao_heg__em_" .. code
  fixture.installDualGenerals(room, lord, {main = normal, deputy = "ziqiao_test__" .. kingdom .. "_2"})
  room.current = lord
  Asc.ascend(room, lord, version, kingdom, {kind = "lord"})
  lu.assertEquals(lord.general, version)
end
local function trigger(room, p, phase)
  p.phase = phase
  room.logic:trigger(fk.EventPhaseStart, p, PhaseData:new{who = p, phase = phase})
end
local function card(room, owner, name, suit)
  local c = room:printCard(name, suit or Card.Spade, 9)
  room:obtainCard(owner, c, false, fk.ReasonJustMove)
  return c.id
end

local function assertHanLabels(room, holder, expected)
  clientRoom.run(room, function(players)
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players = players
    local states = client:skillStates(holder.id)
    lu.assertNil(table.find(states, function(state) return state.id == Han.STATUS_MARK end))
    local labels = table.filter(states, function(state) return state.action == "derivedSkills" end)
    lu.assertEquals(#labels, #expected > 0 and 1 or 0)
    if #expected == 0 then return end
    local label = labels[1]
    lu.assertEquals(label.title, "拥有")
    lu.assertEquals(#label.skills, #expected)
    if #expected == 3 then lu.assertEquals(label.value, "衍生技能×3") end
    for _, skill in ipairs(expected) do
      local name = Fk:translate(skill)
      local description = Fk:getDescription(skill)
      lu.assertNotEquals(description, ":" .. skill)
      local item = assert(table.find(label.skills, function(row) return row.name == name end))
      lu.assertStrContains(item.heading, "〖宇内曲衡铨〗")
      lu.assertEquals(item.description, description)
    end
  end)
end

function T:testHanDistributionOwnershipKillsAndExpiry()
  scenario(function(room, lord, first, second, third)
    ascend(room, lord, "han003")
    local ordered = {first, second, third}
    local step = 0
    fixture.withSkillRequests(room, Han.skill, {
      askToChoosePlayers = function(_, _, args)
        step = step + 1
        lu.assertTrue(table.contains(args.targets, ordered[step]))
        return {ordered[step]}
      end,
    }, function() trigger(room, lord, Player.Start) end)
    lu.assertEquals(step, 3)
    for i, id in ipairs(Han.defaults) do lu.assertTrue(ordered[i]:hasShownSkill(id)) end
    local ownersBeforeTransfer = {}
    fixture.observeDeathed(room, function(dead)
      ownersBeforeTransfer[dead.id] = Han.owners(lord)
    end)
    room:killPlayer{who = second, killer = first}
    lu.assertEquals(ownersBeforeTransfer[second.id][Han.defaults[2]], second.id)
    lu.assertTrue(first:hasShownSkill(Han.defaults[2]))
    lu.assertFalse(Han.collected(lord, first))
    room:killPlayer{who = third, killer = first}
    lu.assertEquals(ownersBeforeTransfer[third.id][Han.defaults[3]], third.id)
    lu.assertTrue(Han.collected(lord, first))
    assertHanLabels(room, first, Han.defaults)
    room:handleAddLoseSkills(lord, "-" .. Han.skill)
    for _, id in ipairs(Han.defaults) do lu.assertFalse(first:hasShownSkill(id)) end
  end)
end
function T:testHanFlagInitialTwoHoldersAndIndependentSkill()
  scenario(function(room, lord, other)
    ascend(room, lord, "han003")
    room:handleAddLoseSkills(other, Han.defaults[2])
    Han.redraft(room, lord, "ziqiao__skill_wei014_2", {Han.defaults[1], Han.defaults[3]})
    lu.assertTrue(Han.distribute(room, lord, {other, lord}))
    lu.assertFalse(Han.collected(lord, other))
    local before = Han.owners(lord)
    lu.assertFalse(Han.distribute(room, lord, {lord, lord}))
    lu.assertEquals(Han.owners(lord), before)
    room:handleAddLoseSkills(lord, "-" .. Han.skill)
    lu.assertTrue(other:hasShownSkill(Han.defaults[2]))
  end)
end
function T:testGongshiTakesBackTheVeryCoinGiven()
  scenario(function(room, lord, to)
    ascend(room, lord, "han003")
    local coin = card(room, lord, "ziqiao__sihai_liuqian")
    local n = 0
    fixture.withSkillRequests(room, "ziqiao__skill_em_han003_2", {
      askToChooseCardsAndPlayers = function() n = n+1 return {to}, {coin} end,
    }, function() trigger(room, lord, Player.Play) end)
    lu.assertEquals(n, 1)
    lu.assertIs(room:getCardOwner(coin), lord)
    lu.assertEquals(room:getCardArea(coin), Card.PlayerHand)
  end)
end
function T:testWeiFlagHpAndKillRanksIndependently()
  scenario(function(room, enemy, lord, shu)
    ascend(room, lord, "wei014")
    local other = room.players[7]
    for _, p in ipairs(room.players) do p.hp = 2 end
    lord.hp, other.hp = 4, 3
    lu.assertEquals(Wei.rank(room, lord, "hp"), 2)
    enemy.hp = 4
    lu.assertEquals(Wei.rank(room, lord, "hp"), 1)
    other.hp = 4
    lu.assertEquals(Wei.rank(room, lord, "hp"), 0)
    local slash = Fk:cloneCard("ziqiao__slash")
    local limit = slash:getSkill(lord):getMaxUseTime(lord, Player.HistoryPhase, slash)
    room:killPlayer{who=shu, killer=lord}
    lu.assertEquals(Wei.rank(room, lord, "kills"), 2)
    lu.assertEquals(slash:getSkill(lord):getMaxUseTime(lord, Player.HistoryPhase, slash), limit+2)
  end)
end
function T:testChenyinFourSuitsRememberCardsThatLeftDiscard()
  scenario(function(room, _, lord)
    ascend(room, lord, "wei014")
    local to = room.players[7]
    local phase = GameEvent.Phase:create(PhaseData:new{who=lord, phase=Player.Play, reason="game_rule"})
    function phase:main()
      lord.phase = Player.Play
      local a = card(room, lord, "ziqiao__slash", Card.Club)
      local b = card(room, lord, "ziqiao__slash", Card.Heart)
      room:throwCard({a,b}, "test", lord, lord)
      room:obtainCard(lord, a, true, fk.ReasonPrey)
      local x = card(room, to, "ziqiao__slash", Card.Spade)
      local y = card(room, to, "ziqiao__slash", Card.Diamond)
      to.hp = to.maxHp - 1
      local start = lord:getHandcardNum()
      local id = "ziqiao__skill_em_wei014_2"
      fixture.withSkillRequests(room, id, {
        askToDiscard = function()
          room:throwCard({x,y}, id, to, to)
          return {x,y}
        end,
      }, function() Fk.skills[id]:onUse(room, {from=lord, tos={to}}) end)
      lu.assertEquals(lord:getHandcardNum(), start+2)
      lu.assertEquals(to.hp, to.maxHp)
    end
    phase:exec()
  end)
end
function T:testShuFlagHistoryIncludesCompanionGrantedOutsideReveal()
  scenario(function(room, _, _, lord)
    ascend(room, lord, "shu013")
    local ally = room.players[8]
    local current = ally:getMark(Shu.companion)
    if current > 0 then H.removeHegMark(room, ally, "companion", current) end
    local range = ally:getAttackRange()
    H.addHegMark(ally, "companion")
    lu.assertTrue(Shu.hasReceived(ally))
    lu.assertEquals(ally:getAttackRange(), range-1)
    H.removeHegMark(room, ally, "companion")
    lu.assertTrue(Shu.hasReceived(ally))
    lu.assertEquals(ally:getAttackRange(), range)
    lord.hp = 1
    fixture.withSkillRequests(room, Shu.yanxi, {
      askToSkillInvoke = function() return true end,
    }, function() trigger(room, lord, Player.Start) end)
    lu.assertFalse(lord:hasShownSkill(Shu.yanxi))
    lu.assertEquals(ally:getMark(Shu.companion), 1)
  end)
end
function T:testPingmingGivesFangquanOnlyUntilLordsOwnTurn()
  scenario(function(room, ally, _, lord)
    ascend(room, lord, "shu013")
    H.addHegMark(ally, "companion")
    local start = ally:getHandcardNum()
    fixture.withSkillRequests(room, "ziqiao__skill_em_shu013_2", {
      askToChoosePlayers = function(_,_,params)
        lu.assertTrue(table.contains(params.targets,ally))
        return {ally}
      end,
    }, function() trigger(room, lord, Player.Start) end)
    lu.assertEquals(ally:getHandcardNum(), start+1)
    lu.assertTrue(ally:hasShownSkill("ziqiao__skill_shu013_2"))
    lu.assertNotNil(table.find(ally:getTableMark("ziqiao_derived_skills"), function(record)
      return record.from == lord.id and record.via == "ziqiao__skill_em_shu013_2" and record.skill == "ziqiao__skill_shu013_2"
    end))
    room.logic:trigger(fk.TurnStart, ally, TurnData:new{who=ally})
    lu.assertTrue(ally:hasShownSkill("ziqiao__skill_shu013_2"))
    room.logic:trigger(fk.TurnStart, lord, TurnData:new{who=lord})
    lu.assertFalse(ally:hasShownSkill("ziqiao__skill_shu013_2"))
  end)
end

function T:testGezhiObtainsUnlabelledSkillOfDeadHan()
  scenario(function(room, lord, dead)
    ascend(room, lord, "han003")
    fixture.installDualGenerals(room, dead, {main="ziqiao_test__han_1", deputy="ziqiao_test__han_2"})
    local ordinary, locked = "ziqiao__skill_wei014_2", "ziqiao__skill_qun007_1"
    room:handleAddLoseSkills(dead, ordinary .. "|" .. locked)
    room:killPlayer{who=dead}
    local options = Han.unlabelled(dead, lord)
    lu.assertTrue(table.contains(options, ordinary))
    lu.assertFalse(table.contains(options, locked))
    local id = "ziqiao__skill_em_han003_3"
    fixture.withSkillRequests(room, id, {
      askToChoice = function(_,_,params)
        return assert(table.find(params.choices, function(c) return c:endsWith(ordinary) end))
      end,
      askToChoices = function() return {Han.defaults[1], Han.defaults[3]} end,
    }, function() room.logic:trigger(fk.TurnStart, lord, TurnData:new{who=lord}) end)
    lu.assertEquals(Han.cards(lord), {Han.defaults[2], ordinary})
    lu.assertEquals(lord:usedSkillTimes(id, Player.HistoryGame), 1)
  end)
end

function T:testYanxiDeathWithNoSuccessorOffersEachAllyAndZhanjueResolves()
  scenario(function(room, enemy, _, lord, declines)
    ascend(room, lord, "shu013")
    fixture.installDualGenerals(room, declines, {main="ziqiao_test__shu_1", deputy="ziqiao_test__shu_2"})
    local accepts = room.players[8]
    room:setCurrent(accepts)
    local before, offered = accepts.hp, {}
    fixture.withSkillRequests(room, Shu.yanxi, {
      askToSkillInvoke = function(_, q)
        table.insert(offered, q.seat)
        return q == accepts
      end,
    }, function() room:killPlayer{who=lord, killer=enemy} end)
    lu.assertEquals(offered, {accepts.seat, declines.seat})
    lu.assertEquals({accepts.hp, accepts.kingdom, declines.kingdom}, {before-1, "shu", "wild"})
    lu.assertTrue(accepts:hasShownSkill(Shu.zhanjue))
    lu.assertNotNil(table.find(accepts:getTableMark("ziqiao_derived_skills"), function(record)
      return record.from == lord.id and record.via == "ziqiao__xutong_fuchenzhao" and record.skill == Shu.zhanjue
    end))
    -- 每次用全部手牌结算真实【决斗】，对手无手牌；各自摸一张，使用者第二次摸后封住本阶段。
    local previous = enemy:getCardIds("h")
    if #previous > 0 then room:throwCard(previous, "test", enemy, enemy) end
    enemy.hp, enemy.maxHp = 6, 6
    accepts.phase = Player.Play
    for i=1,2 do
      previous = enemy:getCardIds("h")
      if #previous > 0 then room:throwCard(previous, "test", enemy, enemy) end
      card(room, accepts, "ziqiao__jink")
      local hand = accepts:getCardIds("h")
      local reply
      clientRoom.run(room, function(players, client)
        local me = players[accepts.seat]
        client.current = me
        local board = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
        local handler = board.request_handlers.PlayCard:new(me)
        handler:setup()
        lu.assertTrue(handler:skillButtonValidity(Shu.zhanjue))
        handler:selectSkill(Shu.zhanjue, {selected=true})
        lu.assertTrue(handler:targetValidity(enemy.id))
        handler:update("Photo",enemy.id,"click",{selected=true})
        lu.assertTrue(handler:feasible())
        local notify = ClientInstance.notifyUI
        ClientInstance.notifyUI = function(_, command, data)
          if command == "ReplyToServer" then reply = data end
        end
        local ok, err = pcall(handler.doOKButton,handler)
        ClientInstance.notifyUI = notify
        handler:_finish()
        assert(ok,err)
      end)
      room:handleUseCardReply(accepts, assert(reply))
      for _, used in ipairs(hand) do lu.assertEquals(room:getCardArea(used),Card.DiscardPile) end
      lu.assertEquals(accepts:getHandcardNum(),1)
      lu.assertEquals(enemy:getHandcardNum(),1)
      lu.assertEquals(enemy.hp,6-i)
    end
    lu.assertFalse(Fk.skills[Shu.zhanjue]:enabledAtPlay(accepts))
  end)
end

function T:testNormalShuSuccessionSkipsYanxiDeathWindow()
  scenario(function(room, killer, _, lord, successor)
    ascend(room, lord, "shu013")
    fixture.installDualGenerals(room, successor, {main="ziqiao_heg__shu001", deputy="ziqiao_test__shu_2"})
    local ally, asked = room.players[8], 0
    local before = ally.hp
    fixture.withSkillRequests(room, Asc.RULE_SKILL, {
      askToChoice = function(_, who)
        lu.assertIs(who, successor)
        return Asc.ASCEND_ACCEPT
      end,
    }, function()
      fixture.withSkillRequests(room, Shu.yanxi, {
        askToSkillInvoke = function() asked = asked+1 return true end,
      }, function() room:killPlayer{who=lord, killer=killer} end)
    end)
    lu.assertEquals(successor.general,"ziqiao_heg__em_shu001")
    lu.assertEquals({asked, ally.hp, ally.kingdom}, {0, before, "shu"})
    lu.assertFalse(ally:hasShownSkill(Shu.zhanjue))
  end)
end

function T:testHuandouMovesAFieldTreasureWhileSealStaysDiscarded()
  scenario(function(room, from, cao, to)
    ascend(room, cao, "wei014")
    local seal = card(room, cao, "ziqiao__zhoujun_lingbingyin")
    room:throwCard(seal, "test", cao, cao)
    local coin = card(room, from, "ziqiao__sihai_liuqian")
    room:moveCardIntoEquip(from, coin, "test", false, from)
    local name = "ziqiao__skill_em_wei014_3"
    fixture.withSkillRequests(room,name,{
      askToSkillInvoke = function() return true end,
      askToChooseToMoveCardInBoard = function(_,_,params)
        lu.assertTrue(table.contains(params.froms,from) and table.contains(params.tos,to))
        return {from,to}
      end,
      askToChooseCards = function() return {coin} end,
    }, function() trigger(room,cao,Player.Start) end)
    lu.assertIs(room:getCardOwner(coin), to)
    lu.assertEquals(room:getCardArea(coin), Card.PlayerEquip)
    lu.assertEquals(room:getCardArea(seal), Card.DiscardPile)
  end)
end

function T:testYixingReplacesArmorAndOnlyReplenishesMissingCompanion()
  scenario(function(room, to, _, lord)
    ascend(room,lord,"shu013")
    local first = card(room,to,"ziqiao__jinxiu_zhengpao")
    room:moveCardIntoEquip(to, first, "test", false, to)
    local n = to:getMark(Shu.companion)
    if n > 0 then H.removeHegMark(room,to,"companion",n) end
    local name = "ziqiao__skill_em_shu013_3"
    for i = 1, 2 do
      local id = card(room,lord,"ziqiao__jinxiu_zhengpao")
      fixture.withSkillRequests(room,name,{
        askToOptions = function() return {"ziqiao_yixing_put"} end,
        askToCards = function() return {id} end,
        askToChoosePlayers = function() return {to} end,
      }, function() trigger(room,lord,Player.Finish) end)
      lu.assertIs(room:getCardOwner(id),to)
      lu.assertEquals(room:getCardArea(id),Card.PlayerEquip)
      lu.assertEquals(room:getCardArea(first),Card.DiscardPile)
      lu.assertEquals(to:getMark(Shu.companion),1)
      first = id
    end
  end)
end

function T:testJiupinPortraitAndFlagFollowPublicRankChanges()
  scenario(function(room, outsider, lord)
    ascend(room, lord, "wei014")
    local ally = room.players[7]
    for _, p in ipairs(room.players) do
      p:throwAllCards("h")
      p.hp = 2
    end
    card(room, ally, "ziqiao__slash")
    room:setPlayerMark(lord, Wei.kills, 1)
    room:setPlayerMark(outsider, Wei.kills, 1)
    clientRoom.run(room, function(players)
      local client = ZiqiaoClient:new(ClientInstance.client)
      client.players = players
      local function state(p)
        return table.find(client:skillStates(p.id), function(s) return s.id == "ziqiao_jiupin" end)
      end
      lu.assertEquals(state(ally).value, "抵+2")
      lu.assertEquals(state(lord).value, "杀+1")
      lu.assertNil(state(outsider))
      lu.assertStrContains(client:jiupinSummary(), "抵消牌后摸牌：" .. Fk:translate("seat#7") .. " +2")
      lu.assertStrContains(client:jiupinSummary(), "回复量：无")
      players[7].hp = 3
      players[7]:setMark(Wei.kills, 2)
      lu.assertEquals(state(ally).value, "抵+2 杀+2 桃+2")
      lu.assertNil(state(lord))
      lu.assertStrContains(client:jiupinSummary(), "回复量：" .. Fk:translate("seat#7") .. " +2")
      players[2].hp = 3
      players[2]:setMark(Wei.kills, 2)
      players[7].player_cards[Player.Hand] = {}
      lu.assertNil(state(ally))
      lu.assertNil(state(lord))
      local _, empty = client:jiupinSummary():gsub("：无", "")
      lu.assertEquals(empty, 3)
    end)
  end)
end

function T:testHuangchuActualCancellerAndDyingPeachUserReceiveDoubledBonuses()
  scenario(function(room, attacker, lord, dying)
    ascend(room,lord,"wei014")
    for _,p in ipairs(room.players) do p:throwAllCards("h") end
    local blocker = room.players[7]
    local slash = card(room, attacker, "ziqiao__slash")
    local jink = card(room, blocker, "ziqiao__jink")
    for i=1,4 do card(room, blocker, "ziqiao__slash") end
    local before = blocker:getHandcardNum()
    FkTest.setNextReplies(blocker, {{card=jink}})
    room:useCard{from=attacker,tos={blocker},card=Fk:getCardById(slash)}
    lu.assertEquals(blocker:getHandcardNum(),before-1+2)
    lu.assertEquals(blocker.hp,blocker.maxHp)
    for _,p in ipairs(room.players) do p.hp = 2 end
    lord.hp, dying.hp, dying.dying = 4, 0, true
    local peach = card(room,lord,"ziqiao__peach")
    room:useCard{from=lord,tos={dying},card=Fk:getCardById(peach)}
    lu.assertEquals(dying.hp,3)
  end)
end

local function reconnectSkills(viewer)
  local snapshot, notify = nil, viewer.doNotify
  function viewer:doNotify(command, data)
    if command == "Reconnect" then snapshot = data end
    return notify(self, command, data)
  end
  local ok, err = pcall(viewer.reconnect,viewer)
  viewer.doNotify = notify
  assert(ok,err)
  return assert(snapshot).players
end

function T:testHanSkillCardsReconnectRedistributeRevokeAndReacquire()
  scenario(function(room, lord, first, second, third, viewer)
    ascend(room,lord,"han003")
    local holders = {first, second, third}
    room:handleAddLoseSkills(second,Han.defaults[2])
    lu.assertTrue(Han.distribute(room,lord,holders))
    local own, other = reconnectSkills(second), reconnectSkills(viewer)
    local labelMark = Han.STATUS_MARK
    lu.assertTrue(SkillStatus.watches(labelMark))
    for i,id in ipairs(Han.defaults) do
      local q = holders[i]
      lu.assertTrue(table.contains(own[q.id].skills,id))
      lu.assertTrue(table.contains(other[q.id].skills,id))
      lu.assertEquals(cbor.decode(other[q.id].mark)[labelMark], {id})
      local grants = cbor.decode(other[q.id].mark).ziqiao_derived_skills
      lu.assertNotNil(table.find(grants, function(e)
        return e.skill == id and e.from == lord.id and e.via == "ziqiao__yunei_quhengquan"
      end))
      assertHanLabels(room, q, {id})
    end
    lu.assertTrue(Han.distribute(room,lord,{third, first, second}))
    other = reconnectSkills(viewer)
    lu.assertFalse(table.contains(other[first.id].skills,Han.defaults[1]))
    lu.assertTrue(table.contains(other[first.id].skills,Han.defaults[2]))
    lu.assertEquals(cbor.decode(other[first.id].mark)[labelMark], {Han.defaults[2]})
    assertHanLabels(room, first, {Han.defaults[2]})
    lu.assertTrue(table.contains(other[second.id].skills,Han.defaults[2]))
    room:handleAddLoseSkills(lord,"-" .. Han.skill)
    own = reconnectSkills(second)
    lu.assertTrue(table.contains(own[second.id].skills,Han.defaults[2]))
    lu.assertFalse(table.contains(own[second.id].skills,Han.defaults[3]))
    lu.assertFalse(table.contains(own[third.id].skills,Han.defaults[1]))
    lu.assertNil(cbor.decode(own[third.id].mark)[labelMark])
    assertHanLabels(room, third, {})
    room:handleAddLoseSkills(lord,Han.skill)
    lu.assertEquals(Han.owners(lord),{})
    lu.assertTrue(Han.distribute(room,lord,holders))
    lu.assertTrue(table.contains(reconnectSkills(first)[first.id].skills,Han.defaults[1]))
  end)
end

function T:testHiddenHeJinCanUsePublicMouzhuWithoutRevealingOrSpendingPrintedUse()
  scenario(function(room, lord, holder, victim, third, viewer)
    ascend(room,lord,"han003")
    fixture.installDualGenerals(room,holder,{main="ziqiao_heg__han005",deputy="ziqiao_test__han_2"})
    holder:hideGeneral(false)
    local printed = Han.defaults[2]
    lu.assertTrue(Han.distribute(room,lord,{victim, holder, third}))
    local public = Grants.instance(holder, printed, Han.skill)
    lu.assertNotEquals(public,printed)
    lu.assertTrue(holder:hasShownSkill(public))
    local seen = reconnectSkills(viewer)[holder.id].skills
    lu.assertTrue(table.contains(seen,public))
    lu.assertFalse(table.contains(seen,printed))
    holder:throwAllCards("h")
    victim:throwAllCards("h")
    holder.phase = Player.Play
    room:setCurrent(holder)
    room:handleUseCardReply(holder, FkTest.ReplyUseSkill(public, {victim}, {}))
    lu.assertEquals(holder:usedSkillTimes(public,Player.HistoryPhase),0)
    -- 两个来源各交一张，交牌后仍有至少两张手牌，不进入后续用牌分支。
    local first = card(room, victim, "ziqiao__slash")
    local second = card(room, victim, "ziqiao__jink")
    card(room, victim, "ziqiao__slash")
    card(room, victim, "ziqiao__jink")
    clientRoom.run(room, function(players,client)
      local me = players[holder.seat]
      client.current = me
      local board = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
      local handler = board.request_handlers.PlayCard:new(me)
      handler:setup()
      lu.assertTrue(handler:skillButtonValidity(public))
      handler:selectSkill(public,{selected=true})
      lu.assertTrue(handler:targetValidity(victim.id))
      handler:_finish()
    end)
    FkTest.setNextReplies(victim, { FkTest.ReplyChooseCards({first}) })
    room:handleUseCardReply(holder,{card={skill=public,subcards={}},targets={victim.id}})
    lu.assertIs(room:getCardOwner(first), holder)
    lu.assertEquals(holder.general,"anjiang")
    lu.assertEquals(holder:usedSkillTimes(public,Player.HistoryPhase),1)
    lu.assertEquals(holder:usedSkillTimes(printed,Player.HistoryPhase),0)
    holder:revealGeneral(false)
    FkTest.setNextReplies(victim, { FkTest.ReplyChooseCards({second}) })
    room:handleUseCardReply(holder,{card={skill=printed,subcards={}},targets={victim.id}})
    lu.assertIs(room:getCardOwner(second), holder)
    lu.assertEquals(holder:usedSkillTimes(printed,Player.HistoryPhase),1)
    room:handleAddLoseSkills(lord,"-"..Han.skill)
    lu.assertTrue(holder:hasShownSkill(printed))
    lu.assertFalse(holder:hasShownSkill(public))
  end)
end

function T:testExistingPublicMouzhuKeepsSpentUseWhenChangingGeneralToHeJin()
  scenario(function(room, lord, holder, victim, third)
    ascend(room,lord,"han003")
    local printed = Han.defaults[2]
    lu.assertTrue(Han.distribute(room,lord,{victim,holder,third}))
    holder:throwAllCards("h")
    victim:throwAllCards("h")
    holder.phase = Player.Play
    room:setCurrent(holder)
    local gift = card(room, victim, "ziqiao__slash")
    card(room, victim, "ziqiao__jink")
    FkTest.setNextReplies(victim, { FkTest.ReplyChooseCards({gift}) })
    room:handleUseCardReply(holder,FkTest.ReplyUseSkill(printed,{victim},{}))
    lu.assertIs(room:getCardOwner(gift), holder)
    lu.assertEquals(holder:usedSkillTimes(printed,Player.HistoryPhase),1)
    room:changeHero(holder,"ziqiao_heg__han005",true,false,false,false,false)
    local public = Grants.instance(holder, printed, Han.skill)
    lu.assertNotEquals(public,printed)
    lu.assertTrue(holder:hasShownSkill(printed))
    lu.assertTrue(holder:hasShownSkill(public))
    lu.assertEquals(holder:usedSkillTimes(printed,Player.HistoryPhase),0)
    lu.assertEquals(holder:usedSkillTimes(public,Player.HistoryPhase),1)
    room:handleAddLoseSkills(lord,"-"..Han.skill)
    lu.assertTrue(holder:hasShownSkill(printed))
    lu.assertFalse(holder:hasShownSkill(public))
  end)
end

return {name = "ziqiao_fa_lords_hws"}
