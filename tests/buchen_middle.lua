local support = __dofile("../../../tests/support/hegemony.lua")
local T = __dofile("../../../tests/support/skill_test.lua")
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
Testziqiao_buchen_middle = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function play(code, run)
  local room = FkTest.room
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, { "wei", "wei", "shu", "wu", "han", "jin", "qun", "qun" })
    local p = room.players[1]
    local name = "ziqiao_heg__" .. code
    T.installDualGenerals(
      room,
      p,
      { main = name, deputy = "ziqiao_test__wei_2", kingdom = Fk.generals[name].kingdom }
    )
    room.current, p.phase = p, Player.Play
    run(room, p, room.players[2], room.players[3])
  end)
end

local function give(room, p, name, suit, n)
  local card = room:printCard("ziqiao__" .. name, suit or Card.Heart, n or 6)
  room:obtainCard(p, card, false, fk.ReasonJustMove)
  return card
end

function Testziqiao_buchen_middle:testJusangLowersNumberAndRetrievesOwnCard()
  play("hanwu071", function(room, p, other)
    local a, b = give(room, p, "slash", nil, 9), give(room, other, "slash", nil, 7)
    local data = { from = other, fromCard = b, tos = { p }, reason = "test", results = { [p] = { toCard = a } } }
    T.withSkillRequests(room, "ziqiao__skill_hanwu071_1", {
      askToSkillInvoke = function()
        return true
      end,
    }, function()
      room:pindian(data)
    end)
    lu.assertEquals(data.results[p].toCard.number, 6)
    lu.assertIs(data.results[p].winner, other)
    lu.assertEquals(room:getCardArea(b.id), Card.DiscardPile)
    lu.assertTrue(table.contains(p:getCardIds("h"), a.id))
  end)
end

function Testziqiao_buchen_middle:testJusangCanRetrieveOwnSlashBeforeHanzhan()
  play("hanwu071", function(room, p, other)
    local jusang, hanzhan = "ziqiao__skill_hanwu071_1", "ziqiao__skill_wu012_2"
    room:handleAddLoseSkills(p, hanzhan, nil, false, true)
    local a, b = give(room, p, "slash", nil, 9), give(room, other, "slash", nil, 5)
    local data = { from = other, fromCard = b, tos = { p }, reason = "test", results = { [p] = { toCard = a } } }
    local labels
    T.withSkillRequests(room, "trigger", {
      askToChoices = function(self, who, params)
        lu.assertIs(who, p)
        labels = table.map(params.choices, function(choice) return Fk:translate(choice) end)
        return { assert(table.find(params.choices, function(choice) return Fk:translate(choice) == "居丧" end)) }
      end,
    }, function()
      T.withSkillRequests(room, jusang, { askToSkillInvoke = Util.TrueFunc }, function()
        T.withSkillRequests(room, hanzhan, { askToSkillInvoke = Util.TrueFunc }, function()
          room:pindian(data)
        end)
      end)
    end)
    lu.assertItemsEquals(labels, { "居丧", "酣战" })
    lu.assertTrue(table.contains(p:getCardIds("h"), a.id))
    lu.assertTrue(table.contains(p:getCardIds("h"), b.id))
  end)
end

function Testziqiao_buchen_middle:testXumingDrawsForPlayersBetweenAfterUsingTrick()
  play("shuhan053", function(room, p, nextPlayer, between)
    local name = "ziqiao__skill_shuhan053_1"
    local material = give(room, p, "dismantlement")
    local card = Fk.skills[name]:viewAs(p, { material.id })
    local target = room.players[4]
    local beforeNext, beforeBetween = nextPlayer:getHandcardNum(), between:getHandcardNum()
    local asked = 0
    T.withSkillRequests(room, name, {
      askToChoosePlayers = function(self, who, params)
        lu.assertIs(who, p)
        lu.assertTrue(table.contains(params.targets, nextPlayer))
        asked = asked + 1
        return { nextPlayer }
      end,
    }, function()
      room:useCard { from = p, tos = { target }, card = card }
    end)
    lu.assertEquals(asked, 1)
    lu.assertEquals(nextPlayer:getHandcardNum(), beforeNext + 1)
    lu.assertEquals(between:getHandcardNum(), beforeBetween + 1)
  end)
end

function Testziqiao_buchen_middle:testQingzhongChoosesSelfAmongTiedMinimum()
  play("weijin069", function(room, p)
    local skill = "ziqiao__skill_weijin069_2"
    T.withSkillRequests(room, skill, {
      askToSkillInvoke = function()
        return true
      end,
      askToChoosePlayers = function(_, who, params)
        lu.assertTrue(table.contains(params.targets, p))
        return { p }
      end,
    }, function()
      local before = p:getHandcardNum()
      room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Play })
      lu.assertEquals(p:getHandcardNum(), before + 2)
      room:throwCard(p:getCardIds("h"), skill, p, p)
      room.logic:trigger(fk.EventPhaseEnd, p, { phase = Player.Play })
      lu.assertEquals(p:getHandcardNum(), 0)
    end)
  end)
end

function Testziqiao_buchen_middle:testWeiguUsesSuitOfDiscardAndOnlyBansUse()
  play("shuwu081", function(room, p, other)
    local heart = give(room, p, "jink", Card.Heart)
    local slash = give(room, other, "slash", Card.Spade)
    T.withSkillRequests(room, "ziqiao__skill_shuwu081_1", {
      askToChoice = function()
        return "discard1"
      end,
      askToDiscard = function(_, who, params)
        lu.assertTrue(params.skip)
        return { heart.id }
      end,
    }, function()
      room:useCard { from = other, tos = { p }, card = slash, disresponsiveList = { p } }
      lu.assertTrue(other:prohibitUse(heart))
      lu.assertTrue(p:prohibitUse(heart))
      lu.assertFalse(p:prohibitUse(slash))
      local status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
      for _, affected in ipairs({p, other}) do
        local entry = table.find(status.forPlayer(affected), function(s) return s.title == "维谷" end)
        lu.assertEquals(entry.value, "♥")
        lu.assertTrue(status.watches(entry.id))
      end
    end)
  end)
end

function Testziqiao_buchen_middle:testWunanCostsAtLeastTwoAndOnlyOnce()
  play("wujin046", function(room, p, other)
    local name = "ziqiao__retinue_skill_wunan_jun"
    room:handleAddLoseSkills(p, name)
    local calls = 0
    T.withSkillRequests(room, name, {
      askToDiscard = function(_, who, params)
        calls = calls + 1
        lu.assertEquals(params.min_num, 2)
        return { who:getCardIds("h")[1], who:getCardIds("h")[2] }
      end,
    }, function()
      local first = { from = p, tos = { other }, card = Fk:cloneCard("ziqiao__slash") }
      room.logic:trigger(fk.CardUsing, p, first)
      lu.assertTrue(table.contains(first.disresponsiveList, other))
      room.logic:trigger(fk.CardUsing, p, { from = p, tos = { other }, card = Fk:cloneCard("ziqiao__slash") })
      lu.assertEquals(calls, 1)
    end)
  end)
end

function Testziqiao_buchen_middle:testZhongshiOnlyAddsDamageForAnActualUnchain()
  play("wu038", function(room, p, ally, source)
    p.hp, p.maxHp = 8, 8
    room:setPlayerProperty(ally, "kingdom", "wu")
    p:setChainState(true)
    room:damage { from = source, to = p, damage = 1, damageType = fk.FireDamage }
    lu.assertEquals(p.hp, 7)
    p:setChainState(true)
    ally:setChainState(true)
    ally.faceup = false
    room:damage { from = source, to = p, damage = 1, damageType = fk.FireDamage }
    lu.assertEquals(p.hp, 5)
    lu.assertFalse(ally.chained)
    lu.assertFalse(ally.faceup)
  end)
end

function Testziqiao_buchen_middle:testChuhaiTwoActualVictimsGrantMouduan()
  play("wujin046", function(room, p, one, two)
    local a = give(room, p, "jink")
    local b = give(room, p, "jink")
    for _, other in ipairs({ one, two }) do
      room:throwCard(other:getCardIds("h"), "test", other, other)
      other.hp, other.maxHp = 6, 6
    end
    local sk = Fk.skills["ziqiao__skill_wujin046_1"]
    sk:onUse(room, { from = p, cards = { a.id, b.id }, tos = { one, two } })
    lu.assertEquals(one.hp, 5)
    lu.assertEquals(two.hp, 5)
    lu.assertTrue(p:hasSkill("ziqiao__skill_wu003_2"))
    lu.assertFalse(sk:canUse(p))
  end)
end

function Testziqiao_buchen_middle:testGuifaColorlessSlashRewritesDamage()
  play("qun044045", function(room, p, other)
    other.hp, other.maxHp = 6, 6
    room:useCard { from = p, card = Fk:cloneCard("ziqiao__slash"), tos = { other }, disresponsiveList = { other } }
    lu.assertEquals(other.hp, 5)
    local events = room.logic:getActualDamageEvents(1, function(e)
      return e.data.from == p and e.data.to == other
    end, Player.HistoryGame)
    lu.assertEquals(events[1].data.damageType, fk.FireDamage)
  end)
end

function Testziqiao_buchen_middle:testHuiShengCannotPreventDamageBeforeSourceUsedAnyCard()
  play("shu037", function(room, p, other)
    p.hp, p.maxHp = 6, 6
    T.withSkillRequests(room, "ziqiao__skill_shu037_2", {
      askToCards = function()
        error("不应询问展示零张牌")
      end,
    }, function()
      room:damage { from = other, to = p, damage = 1 }
    end)
    lu.assertEquals(p.hp, 5)
  end)
end

function Testziqiao_buchen_middle:testJiezhaoUsesOriginalPlayersTargetLegality()
  play("jin038", function(room, p, source, friend)
    local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    local enemy = room.players[4]
    room:setPlayerProperty(friend, "kingdom", source.kingdom)
    room:setPlayerProperty(enemy, "kingdom", "wu")
    local selected = false
    local use = UseCardData:new {
      from = source,
      card = Fk:cloneCard("ziqiao__archery_attack"),
      tos = { friend, enemy },
      subTos = { {}, {} },
    }
    T.withSkillRequests(room, "ziqiao__buchen_jiezhao_pick", {
      askToUseActiveSkill = function(_, who, params)
        selected = true
        local targets = params.extra_data.legal_targets.ziqiao__befriend_attacking
        lu.assertFalse(table.contains(targets, friend.id))
        lu.assertTrue(table.contains(targets, enemy.id))
        return true, { targets = { enemy }, interaction = "ziqiao__befriend_attacking" }
      end,
    }, function()
      room.logic:trigger(A.SupportFinished, source, { use = use, entry = { support = { player = p.id } } })
    end)
    lu.assertTrue(selected)
    lu.assertEquals(use.tos, {})
  end)
end

function Testziqiao_buchen_middle:testDizaiAsksTheGuardOnlyWhenYanrouIsShown()
  local finalState
  play("weihan088", function(room, yanrou, guard, source)
    local skill = "ziqiao__skill_weihan088_2"
    yanrou.hp, yanrou.maxHp, guard.hp, guard.maxHp = 7, 7, 7, 7
    yanrou:hideGeneral(false)
    lu.assertEquals(yanrou.general, "anjiang")
    lu.assertNotEquals(yanrou.deputyGeneral, "anjiang")
    local asked = {}
    T.withSkillRequests(room, skill, {
      askToSkillInvoke = function(_, who, params)
        lu.assertEquals(params.prompt, "#ziqiao_dizai-guard:" .. yanrou.id)
        table.insert(asked, who.id)
        return true
      end,
    }, function()
      room.callbacks.prelight(room, yanrou.id, { "", "prelight", skill, "true" })
      room:damage { from = source, to = yanrou, damage = 1 }
      lu.assertEquals(asked, {})
      lu.assertEquals(yanrou.general, "anjiang")
      lu.assertEquals({ yanrou.hp, guard.hp, yanrou:getMark(skill .. "-turn") }, { 6, 7, 0 })
      lu.assertTrue(table.contains(yanrou.prelighted_skills, Fk.skills[skill]))

      yanrou:revealGeneral(false)
      room:damage { from = source, to = yanrou, damage = 1 }
      lu.assertEquals(asked, { guard.id })
      finalState = { yanrou.hp, guard.hp, yanrou:getMark(skill .. "-turn") }
    end)
  end)
  lu.assertEquals(finalState, { 6, 6, 1 })
end

function Testziqiao_buchen_middle:testDizaiHiddenYanrouCanRevealToGuardAlly()
  local afterSecondHit
  play("weihan088", function(room, yanrou, ally, otherGuard)
    local skill = "ziqiao__skill_weihan088_2"
    local source = room.players[4]
    room:setPlayerProperty(otherGuard, "kingdom", "wei")
    room.current = otherGuard
    yanrou.hp, yanrou.maxHp, ally.hp, ally.maxHp = 7, 7, 7, 7
    yanrou:hideGeneral(false)
    room.callbacks.prelight(room, yanrou.id, { "", "prelight", skill, "true" })
    local formation = require("packages.hegemony.util").getFormationRelation(ally)
    lu.assertTrue(table.contains(formation, yanrou) and table.contains(formation, otherGuard))
    local asked = {}
    for _, player in ipairs(room.players) do
      FkTest.setRoomBreakpoint(player, "AskForSkillInvoke", function(request)
        if request[1] == skill then
          table.insert(asked, { player.id, request[2] })
        end
        return false
      end)
    end

    room:setPlayerMark(yanrou, MarkEnum.RevealProhibited, { "m" })
    room:damage { from = source, to = ally, damage = 1 }
    lu.assertEquals(asked, {})
    lu.assertEquals({ yanrou.general, yanrou.hp, ally.hp, yanrou:getMark(skill .. "-turn") },
      { "anjiang", 7, 6, 0 })
    room:setPlayerMark(yanrou, MarkEnum.RevealProhibited, 0)

    FkTest.setNextReplies(yanrou, { "1" })
    room:damage { from = source, to = ally, damage = 1 }
    lu.assertEquals(asked, { { yanrou.id, "#ziqiao_dizai-guard:" .. ally.id } })
    lu.assertEquals({ yanrou.general, yanrou.hp, ally.hp, yanrou:getMark(skill .. "-turn") },
      { "ziqiao_heg__weihan088", 6, 6, 1 })
    room:damage { from = source, to = ally, damage = 1 }
    lu.assertEquals(#asked, 1)
    afterSecondHit = { yanrou.hp, ally.hp }
  end)
  lu.assertEquals(afterSecondHit, { 6, 5 })
end

function Testziqiao_buchen_middle:testDizaiDeclinesThenTransfersOnlyOnce()
  play("weihan088",function(room,p,ally,source)
    p.hp,p.maxHp,ally.hp,ally.maxHp=7,7,7,7
    local accept=false
    T.withSkillRequests(room,"ziqiao__skill_weihan088_2",{askToSkillInvoke=function(_,who)
      return accept and who==p
    end},function()
      room:damage{from=source,to=ally,damage=1}
      lu.assertEquals(ally.hp,6)
      accept=true
      room:damage{from=source,to=ally,damage=1}
      lu.assertEquals(ally.hp,6)
      lu.assertEquals(p.hp,6)
      room:damage{from=source,to=ally,damage=1}
      lu.assertEquals(ally.hp,5)
    end)
  end)
end

function Testziqiao_buchen_middle:testJingdeRevealsSourcesDeputyToReduceDamage()
  play("shuhan053",function(room,p,source)
    source:hideGeneral(true)
    lu.assertEquals(source.deputyGeneral,"anjiang")
    local hp=p.hp
    T.withSkillRequests(room,"ziqiao__skill_shuhan053_2",{askToChoice=function(_,who,params)
      lu.assertTrue(table.contains(params.choices,"ziqiao_jingde_source_deputy"))
      return "ziqiao_jingde_source_deputy"
    end},function()
      room:damage{from=source,to=p,damage=1}
    end)
    lu.assertNotEquals(source.deputyGeneral,"anjiang")
    lu.assertEquals(p.hp,hp)
  end)
end

function Testziqiao_buchen_middle:testShiliTieHidesZulangAndDrawsNothing()
  play("qunwu254",function(room,p,other)
    for _,to in ipairs({p,other}) do
      room:throwCard(to:getCardIds("h"),"test",to,to)
      give(room,to,"jink",Card.Club,7)
    end
    Fk.skills["ziqiao__buchen_shili&"]:onUse(room,{from=other,tos={p},cards={}})
    lu.assertEquals(p.general,"anjiang")
    lu.assertTrue(p:isKongcheng())
  end)
end

function Testziqiao_buchen_middle:testGongqinDiscardsFourDistinctSuitsForPeach()
  play("jinhan092",function(room,p,other)
    local ids={}
    for _,suit in ipairs({Card.Spade,Card.Club,Card.Heart,Card.Diamond}) do
      table.insert(ids,give(room,p,"jink",suit).id)
    end
    other.hp=0
    FkTest.setNextReplies(p,{FkTest.ReplyDiscard(ids)})
    T.withSkillRequests(room,"ziqiao__skill_jinhan092_1",{
      askToSkillInvoke=function() return true end,
    },function()
      room.logic:trigger(fk.EnterDying,other,{who=other})
    end)
    lu.assertEquals(other.hp,1)
    lu.assertTrue(table.contains(p:getTableMark("ziqiao_peach_recipients"),other.id))
    for _,id in ipairs(ids) do lu.assertEquals(room:getCardArea(id),Card.DiscardPile) end
  end)
end

function Testziqiao_buchen_middle:testGongqinCountsSuitsOfDiscardActionIncludingVoidedCard()
  play("jinhan092",function(room,p,other)
    local ids={give(room,p,"strengthen_state",Card.Heart).id}
    for _,suit in ipairs({Card.Spade,Card.Club,Card.Diamond}) do
      table.insert(ids,give(room,p,"jink",suit).id)
    end
    other.hp=0
    FkTest.setNextReplies(p,{FkTest.ReplyDiscard(ids)})
    T.withSkillRequests(room,"ziqiao__skill_jinhan092_1",{
      askToSkillInvoke=function() return true end,
    },function()
      room.logic:trigger(fk.EnterDying,other,{who=other})
    end)
    -- 红桃【固国安邦】移出游戏，仍是本次弃置的第四种花色。
    lu.assertEquals(room:getCardArea(ids[1]),Card.Void)
    for i=2,#ids do lu.assertEquals(room:getCardArea(ids[i]),Card.DiscardPile) end
    lu.assertEquals(other.hp,1)
    lu.assertTrue(table.contains(p:getTableMark("ziqiao_peach_recipients"),other.id))
  end)
end

function Testziqiao_buchen_middle:testGongqinPreventedSuitDoesNotCompletePeach()
  play("jinhan092", function(room, p, other)
    room:handleAddLoseSkills(p, "ziqiao__skill_shu007_2", nil, false, true)
    local sword = give(room, p, "qinggang_sword", Card.Spade)
    room:moveCardTo(sword, Card.PlayerEquip, p, fk.ReasonJustMove)
    local ids = {sword.id}
    for _, suit in ipairs({Card.Heart, Card.Club, Card.Diamond}) do
      table.insert(ids, give(room, p, "jink", suit).id)
    end
    other.hp = 0
    FkTest.setNextReplies(p, { FkTest.ReplyDiscard(ids), FkTest.ReplyChooseCards({sword.id}) })
    T.withSkillRequests(room, "ziqiao__skill_jinhan092_1", {
      askToSkillInvoke = function() return true end,
    }, function()
      room.logic:trigger(fk.EnterDying, other, {who = other})
    end)
    lu.assertEquals(room:getCardArea(sword.id), Card.PlayerEquip)
    for i = 2, #ids do lu.assertEquals(room:getCardArea(ids[i]), Card.DiscardPile) end
    lu.assertEquals(other.hp, 0)
    lu.assertFalse(table.contains(p:getTableMark("ziqiao_peach_recipients"), other.id))
  end)
end

function Testziqiao_buchen_middle:testHiddenJiecaoKeepsPeachHistoryWithoutOfferingAid()
  local skill = "ziqiao__skill_jinhan092_2"
  local asked = {}
  local shown, savedId
  play("jinhan092", function(room, owner, saved)
    savedId = saved.id
    owner:hideGeneral(false)
    owner:prelightSkill(skill, true)
    lu.assertFalse(owner:hasSkill(skill), "客户端的预亮请求不能启用暗置的结草")
    saved.hp = 0
    room:useCard { from = owner, tos = { saved }, card = give(room, owner, "peach", Card.Heart) }
    lu.assertEquals(saved.hp, 1)
    lu.assertTrue(table.contains(owner:getTableMark("ziqiao_peach_recipients"), saved.id))
    T.withSkillRequests(room, skill, {
      askToSkillInvoke = function(_, who)
        table.insert(asked, { who.id, owner:hasShownSkill(skill) })
        return false
      end,
    }, function()
      -- 各触发一次濒死时机，验证明置后仍可使用暗置期间的桃目标记录。
      owner.hp = 0
      room.logic:trigger(fk.EnterDying, owner, { who = owner })
      shown = owner:hasShownSkill(skill)
      owner:revealGeneral(false, true)
      room.logic:trigger(fk.EnterDying, owner, { who = owner })
    end)
  end)
  lu.assertFalse(shown)
  lu.assertEquals(asked, { { savedId, true } }, "只在刘氏明置后询问曾获桃者")
end

function Testziqiao_buchen_middle:testJiecaoGongqinCountsEffectiveSuitsAtDiscard()
  play("jinhan092",function(room,p,other)
    T.installDualGenerals(room,other,{main="ziqiao_heg__wu011",deputy="ziqiao_test__wu_2",kingdom="wu"})
    room:throwCard(other:getCardIds("he"),"test",other,other)
    -- 刘氏先用【桃】救小乔，记入〖结草〗名单。
    other.hp=0
    local peach=give(room,p,"peach",Card.Heart)
    room:useCard{from=p,tos={other},card=peach}
    lu.assertEquals(other.hp,1)
    lu.assertTrue(table.contains(p:getTableMark("ziqiao_peach_recipients"),other.id))
    -- 小乔摸四张后弃印刷黑红梅方各一张；〖红颜〗使黑桃在弃置动作时视为红桃。
    local ids={}
    for _,suit in ipairs({Card.Spade,Card.Heart,Card.Club,Card.Diamond}) do
      table.insert(ids,give(room,other,"jink",suit).id)
    end
    p.hp=0
    FkTest.setNextReplies(other,{FkTest.ReplyDiscard(ids)})
    T.withSkillRequests(room,"ziqiao__skill_jinhan092_2",{
      askToSkillInvoke=function() return true end,
    },function()
      room.logic:trigger(fk.EnterDying,p,{who=p})
    end)
    -- 有效花色只有红桃、梅花、方块三种，不产生【桃】，刘氏仍为 0 血。
    lu.assertEquals(p.hp,0)
    lu.assertFalse(table.contains(other:getTableMark("ziqiao_peach_recipients"),p.id))
    for _,id in ipairs(ids) do lu.assertEquals(room:getCardArea(id),Card.DiscardPile) end
  end)
end

function Testziqiao_buchen_middle:testHengziCannotRemoveCurrentPlayer()
  play("shuqun038",function(room,p,other)
    local to=p
    T.withSkillRequests(room,"ziqiao__skill_shuqun038_2",{askToChoosePlayers=function() return {to} end},function()
      local use={from=p,tos={p},card=Fk:cloneCard("ziqiao__crossbow")}
      room.logic:trigger(fk.CardUseFinished,p,use)
      lu.assertFalse(p:isRemoved())
      to=other
      room.logic:trigger(fk.CardUseFinished,p,use)
      lu.assertTrue(other:isRemoved())
    end)
  end)
end

function Testziqiao_buchen_middle:testXingshenCountsCurrentInvocation()
  play("jinqun079",function(room,p,source)
    local minimums={}
    p.hp,p.maxHp=8,8
    T.withSkillRequests(room,"ziqiao__skill_jinqun079_1",{
      askToSkillInvoke=function() return true end,
      askToDiscard=function(_,who,params)
        table.insert(minimums,params.min_num)
        local ids=table.slice(who:getCardIds("h"),1,params.min_num+1)
        room:throwCard(ids,params.skill_name,who,who)
        return ids
      end,
    },function()
      room:damage{from=source,to=p,damage=1}
      room:damage{from=source,to=p,damage=1}
    end)
    lu.assertEquals(minimums,{1,2})
  end)
end

function Testziqiao_buchen_middle:testRecommendationsIgnoreBannedPrintedKingdoms()
  play("wei041", function(room, p, other)
    local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
    local J = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.recommendations"
    local yuji, blocked = "ziqiao_heg__qun011", "ziqiao_test__qun_1"
    room:setBanner("all_kingdoms", {"wei", "shu", "wu", "han"})
    room:setTag(Guest.key, nil)
    lu.assertEquals(J.kingdoms(room, blocked), {})
    Guest.ensureFree(room, {yuji, blocked})
    lu.assertEquals(J.kingdoms(room, yuji), {"wu"})
    lu.assertEquals(J.kingdoms(room, blocked, other), {})
    room.disabled_generals = {}
    room.general_pile = {yuji, "ziqiao_heg__wu012", "ziqiao_heg__shu004"}
    local n = p:getHandcardNum()
    T.withSkillRequests(room, "ziqiao__skill_wei041_1", {
      askToCustomDialog = function() return {general = yuji} end,
    }, function() room:damage {from = other, to = p, damage = 1} end)
    lu.assertItemsEquals(p:getTableMark(J.mark), {yuji, "ziqiao_heg__shu004"})
    lu.assertEquals(p:getHandcardNum(), n + 1)
  end)
end

function Testziqiao_buchen_middle:testJianjiRequiresThreeAvailableGenerals()
  play("wei041",function(room,p,other)
    local names={"ziqiao_heg__qun007","ziqiao_heg__qun012"}
    room.general_pile=table.simpleClone(names)
    for _,name in ipairs(names) do table.removeOne(room.disabled_generals,name) end
    room:damage { from = other, to = p, damage = 1 }
    lu.assertEquals(room.general_pile,names)
    lu.assertEquals(p:getTableMark("@ziqiao_buchen_jian"),{})
    lu.assertEquals(p:usedSkillTimes("ziqiao__skill_wei041_1", Player.HistoryGame),0)
  end)
end

function Testziqiao_buchen_middle:testJianjiRemovesOverlappingMultifactionRecommendations()
  play("wei041",function(room,p,other)
    local Guest=require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
    local names={"ziqiao_heg__shuwu081","ziqiao_heg__shuqun038","ziqiao_heg__qunwu254"}
    room.general_pile=table.simpleClone(names)
    for _,name in ipairs(names) do table.removeOne(room.disabled_generals,name) end
    room:setBanner("all_kingdoms", {"shu", "qun", "wu"})
    Guest.store(room,{
      [names[1]]=Guest.resolve(names[1],{"shu","qun","wu"}),
      [names[2]]=Guest.resolve(names[2],{"shu","qun","wu"}),
      [names[3]]=Guest.resolve(names[3],{"shu","qun","wu"}),
    })
    local n=p:getHandcardNum()
    local prompt
    T.withSkillRequests(room, "ziqiao__skill_wei041_1", {
      askToCustomDialog = function(_, _, params)
        prompt = Fk:translate(params.component.prop.prompt)
        return { general = names[2] }
      end,
    }, function() room:damage { from = other, to = p, damage = 1 } end)
    lu.assertStrContains(prompt, "荐极：选择被保留的武将牌")
    lu.assertStrContains(prompt, "每移去一张你摸一张牌")
    lu.assertEquals(p:getTableMark("@ziqiao_buchen_jian"),{names[2]})
    lu.assertEquals(p:getHandcardNum(),n+2)
    lu.assertEquals(#room.general_pile,0)
  end)
end

local function withHiddenGongsunZan(run)
  FkTest.runInRoom(function()
    local room = FkTest.room
    T.installBlankGenerals(room, { "qun", "qun", "wei", "shu", "wu", "han", "jin", "wei" })
    local owner, ally = room.players[1], room.players[2]
    T.installDualGenerals(room, owner, {
      main = "ziqiao_test__qun_1", deputy = "ziqiao_heg__qunhan026", kingdom = "qun",
    })
    owner:hideGeneral(true)
    lu.assertEquals(owner.deputyGeneral, "anjiang")
    run(room, owner, ally)
  end)
end

function Testziqiao_buchen_middle:testYanhangNeverAsksAnAllyThroughAHiddenDeputy()
  local remainsPrelit
  withHiddenGongsunZan(function(room, owner, ally)
    local skill = "ziqiao__skill_qunhan026_2"
    local asked = {}
    T.withSkillRequests(room, skill, {
      askToChooseCardsAndPlayers = function(_, holder)
        table.insert(asked, holder.id)
        return {}, {}, false
      end,
    }, function()
      room.callbacks.prelight(room, owner.id, { "", "prelight", skill, "true" })
      local jink = give(room, ally, "jink")
      lu.assertEquals(asked, {})
      lu.assertEquals(owner.deputyGeneral, "anjiang")
      lu.assertNil(table.find(SkillStatus.forPlayer(ally), function(state) return state.id == "ziqiao_yanhang_" .. owner.id end))
      lu.assertEquals(owner:getMark(skill .. "jink-turn"), 0)
      lu.assertTrue(table.contains(ally:getCardIds("h"), jink.id))
      remainsPrelit = table.contains(owner.prelighted_skills, Fk.skills[skill])
    end)
  end)
  lu.assertTrue(remainsPrelit)
end

function Testziqiao_buchen_middle:testYanhangHiddenGongsunZanCanRevealToGiveOwnCard()
  local usage
  withHiddenGongsunZan(function(room, owner, ally)
    local skill = "ziqiao__skill_qunhan026_2"
    room.callbacks.prelight(room, owner.id, { "", "prelight", skill, "true" })
    local asked = {}
    for _, player in ipairs(room.players) do
      FkTest.setRoomBreakpoint(player, "AskForUseActiveSkill", function(request)
        if request[4] and request[4].skillName == skill then
          table.insert(asked, player.id)
        end
        return false
      end)
    end
    room:setPlayerMark(owner, MarkEnum.RevealProhibited, { "d" })
    local oldSlash = give(room, owner, "slash")
    lu.assertEquals(asked, {})
    lu.assertEquals({ owner.deputyGeneral, owner:getMark(skill .. "slash-turn") }, { "anjiang", 0 })
    room:setPlayerMark(owner, MarkEnum.RevealProhibited, 0)

    local drawn = room:printCard("ziqiao__peach", Card.Heart, 9)
    room:moveCards { ids = { drawn.id }, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    local slash = room:printCard("ziqiao__slash", Card.Heart, 5)
    local shown, showCards = {}, room.showCards
    function room:showCards(ids, from, ...)
      table.insert(shown, { from.id, from.deputyGeneral, ids })
      return showCards(self, ids, from, ...)
    end
    FkTest.setNextReplies(owner, { FkTest.ReplyUseSkill("ex__choose_skill", { ally }, { slash.id }) })
    local before = owner:getHandcardNum()
    room:obtainCard(owner, slash, false, fk.ReasonJustMove)
    room.showCards = showCards
    lu.assertEquals(asked, { owner.id })
    lu.assertEquals(shown, { { owner.id, "ziqiao_heg__qunhan026", { slash.id } } })
    lu.assertTrue(table.contains(ally:getCardIds("h"), slash.id))
    lu.assertTrue(table.contains(owner:getCardIds("h"), oldSlash.id))
    lu.assertTrue(table.contains(owner:getCardIds("h"), drawn.id))
    lu.assertEquals(owner:getHandcardNum(), before + 1)
    usage = { owner:getMark(skill .. "slash-turn"), owner:getMark(skill .. "jink-turn") }
    local status = table.find(SkillStatus.forPlayer(ally), function(state) return state.id == "ziqiao_yanhang_" .. owner.id end)
    lu.assertEquals(status.title, "雁行")
    lu.assertEquals(status.value, "")
    lu.assertEquals(status.tooltipLines[2], { label = "【杀】：", value = "已触发", tone = "loss" })
    lu.assertEquals(status.tooltipLines[3], { label = "【闪】：", value = "可触发", tone = "gain" })
  end)
  lu.assertEquals(usage, { 1, 0 })
end

function Testziqiao_buchen_middle:testGongsunZanGivesTheAcquiredSlashAndDraws()
  play("qunhan026",function(room,p,ally)
    room:setPlayerProperty(ally,"kingdom",p.kingdom)
    local slash=room:printCard("ziqiao__slash",Card.Heart,9)
    local used=false
    T.withSkillRequests(room,"ziqiao__skill_qunhan026_2",{
      askToChooseCardsAndPlayers=function(_,holder,params)
        if not used and holder==ally and table.contains(holder:getCardIds("h"),slash.id) then
          used=true
          lu.assertTrue(table.contains(params.targets,p))
          return {p},{slash.id},true
        end
        return {},{},false
      end,
    },function()
      local size=ally:getHandcardNum()
      room:obtainCard(ally,slash,false,fk.ReasonJustMove)
      lu.assertTrue(used)
      lu.assertTrue(table.contains(p:getCardIds("h"),slash.id))
      lu.assertEquals(ally:getHandcardNum(),size+1)
    end)
  end)
end

function Testziqiao_buchen_middle:testGongsunZanToleratesMissingCardAfterChoice()
  play("qunhan026",function(room,p,ally)
    room:setPlayerProperty(ally,"kingdom",p.kingdom)
    local slash=room:printCard("ziqiao__slash",Card.Heart,9)
    local missing=99999999
    local asked=false
    T.withSkillRequests(room,"ziqiao__skill_qunhan026_2",{
      askToChooseCardsAndPlayers=function(_,holder)
        if holder==ally then asked=true return {p},{missing},true end
        return {},{},false
      end,
    },function()
      local ok,err=pcall(room.obtainCard,room,ally,slash,false,fk.ReasonJustMove)
      if not ok then error(err,0) end
    end)
    lu.assertTrue(asked,"应实际进入雁行的选牌请求")
    -- 取不到实体牌时只应结束本次结算，不应抛错或写入按牌名计的限次标记。
    lu.assertEquals(p:getMark("ziqiao__skill_qunhan026_2slash-turn"),0)
    lu.assertTrue(table.contains(ally:getCardIds("h"),slash.id))
  end)
end

function Testziqiao_buchen_middle:testHuangquanCanKeepARecommendationAlone()
  play("shuwei052",function(room,p)
    local chosen
    for _,other in ipairs(room:getOtherPlayers(p)) do room:setPlayerProperty(other,"kingdom","wei") end
    T.withSkillRequests(room,"ziqiao__skill_shuwei052_1",{
      askToSkillInvoke=function() return true end,
      askToPoxi=function(_,who,params)
        lu.assertEquals(params.poxi_type,"ziqiao_jianshu")
        lu.assertEquals(#params.data,2)
        local top,bottom=params.data[1][2],params.data[2][2]
        chosen=top[1] or bottom[1]
        return {chosen}
      end,
    },function()
      p.phase=Player.Start
      room.logic:trigger(fk.EventPhaseStart,p,{phase=Player.Start})
      lu.assertNotNil(chosen)
      lu.assertEquals(p:getPile("ziqiao_buchen_shu"),{chosen})
      lu.assertEquals(p.general,"ziqiao_heg__shuwei052")
      p.hp=1
      local sk=Fk.skills["ziqiao__skill_shuwei052_2"]
      local card=sk:viewAs(p,{})
      lu.assertEquals(card.name,"ziqiao__guozhan__nullification")
      lu.assertEquals(card.subcards,{chosen})
    end)
  end)
end

function Testziqiao_buchen_middle:testJieshouSkipsSelfAndHalfShownTeammate()
  play("shujin082", function(room, owner, ally)
    owner:hideGeneral(true)
    ally:hideGeneral(true)
    room:setPlayerProperty(ally, "kingdom", owner.kingdom)
    local requested = 0
    T.withSkillRequests(room, "ziqiao__skill_shujin082_1", {
      askToSkillInvoke = function() requested = requested + 1; return false end,
    }, function()
      for _, source in ipairs({owner, ally}) do
        give(room, source, "jink")
        local card = Fk:cloneCard("ziqiao__slash")
        local use = UseCardData:new{from = source, tos = {owner}, card = card}
        local aim = AimData:new{from = source, to = owner, card = card, use = use, tos = AimData:initAimGroup({owner})}
        room.logic:trigger(fk.TargetConfirmed, owner, aim)
      end
    end)
    lu.assertEquals(requested, 0)
  end)
end

function Testziqiao_buchen_middle:testJieshouOwnerCanRevealOwnOtherGeneralForTwoCards()
  play("shujin082",function(room,p,source)
    p:hideGeneral(true)
    source:hideGeneral(false)
    room:setPlayerProperty(source,"kingdom","unknown")
    room:setPlayerMark(source,"__heg_kingdom","wei")
    local n=p:getHandcardNum()
    local hp=p.hp
    local sk="ziqiao__skill_shujin082_1"
    local use=UseCardData:new{from=source,tos={p},card=Fk:cloneCard("ziqiao__slash")}
    local aim=AimData:new{from=source,to=p,card=use.card,use=use,tos=AimData:initAimGroup({p})}
    T.withSkillRequests(room,sk,{
      askToSkillInvoke=function() return true end,
      askToChoice=function(_,who,params)
        if who==p then
          return table.find(params.choices,function(choice) return choice:startsWith("revealDeputy") end)
        end
        return "Cancel"
      end,
    },function() room.logic:trigger(fk.TargetConfirmed,p,aim) end)
    lu.assertEquals(p:getHandcardNum(),n+2)
    lu.assertEquals(p.hp,hp)
    lu.assertNotEquals(p.deputyGeneral,"anjiang")
  end)
end

function Testziqiao_buchen_middle:testDuanGuiClearsDeferredHideWhenTrickTargetsRecipientAgain()
  play("han038",function(room,p,other,source)
    room:setPlayerMark(other,"ziqiao_jiejun_owners",{p.id})
    local card=Fk:cloneCard("ziqiao__duel")
    local use=UseCardData:new{from=source,tos={other},card=card}
    room.logic:trigger(fk.TargetConfirming,other,AimData:new{
      from=source,to=other,card=card,use=use,tos=AimData:initAimGroup({other}),
    })
    lu.assertEquals(other:getMark("ziqiao_jiejun_owners"),0)
    other.phase=Player.Start
    room.logic:trigger(fk.EventPhaseStart,other,{phase=Player.Start})
    lu.assertEquals(p.general,"ziqiao_heg__han038")
  end)
end

function Testziqiao_buchen_middle:testJuyiDeputyDrawsButDoesNotBecomeWild()
  play("weiwu050",function(room,p)
    local name="ziqiao_heg__weiwu050"
    T.installDualGenerals(room,p,{main="ziqiao_test__wei_1",deputy=name,kingdom="wei"})
    -- 测试桌按明置资料安装，本次事件是此实例第一次实际明置。
    room:setTag("ziqiao_juyi_seen",false)
    local H=require "packages.hegemony.util"
    local n=0
    for _ in pairs(H.getKingdomPlayersNum(room)) do n=n+1 end
    local hand=p:getHandcardNum()
    T.withSkillRequests(room,"ziqiao__skill_weiwu050_2",{askToSkillInvoke=function() return true end},function()
      room.logic:trigger(fk.GeneralRevealed,p,{d=name})
      room.logic:trigger(fk.GeneralRevealed,p,{d=name})
    end)
    lu.assertEquals(p:getHandcardNum(),hand+n)
    lu.assertEquals(p.kingdom,"wei")
    lu.assertEquals(p:getMark("@!!wild"),0)
  end)
end

function Testziqiao_buchen_middle:testWunanDoesNotApplyToLightningOrCollateral()
  play("wujin046",function(room,p,other)
    local name="ziqiao__retinue_skill_wunan_jun"
    room:handleAddLoseSkills(p,name)
    T.withSkillRequests(room,name,{askToDiscard=function() error("此牌不能发动无难军") end},function()
      for _,card in ipairs({"ziqiao__lightning","ziqiao__collateral"}) do
        local use={from=p,tos={other},card=Fk:cloneCard(card)}
        room.logic:trigger(fk.CardUsing,p,use)
        lu.assertNil(use.disresponsiveList)
      end
    end)
  end)
end

function Testziqiao_buchen_middle:testJiezhaoCanSupportOwnTrickWithBasicCardOnTop()
  play("jin038",function(room,p,other)
    local A=require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    local basic=give(room,p,"jink",Card.Club)
    local reply=FkTest.ReplyUseSkill("ziqiao__buchen_jiezhao_support",{}, {basic.id})
    reply.interaction_data="ziqiao_jiezhao_top"
    FkTest.setNextReplies(p,{reply})
    local use=UseCardData:new{from=p,tos={other},card=Fk:cloneCard("ziqiao__duel"),extra_data={}}
    local ok,paid=A.askForSupport(room,use)
    lu.assertTrue(ok)
    lu.assertEquals(paid.player,p.id)
    lu.assertEquals(room.draw_pile[1],basic.id)
    lu.assertEquals(room:getCardArea(basic.id),Card.DrawPile)
  end)
end

function Testziqiao_buchen_middle:testJiezhaoSelfSupportTriggersNonZhuzhanTrickEffect()
  play("jin038", function(room, p, other)
    local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    local basic = give(room, p, "jink", Card.Club)
    local reply = FkTest.ReplyUseSkill("ziqiao__buchen_jiezhao_support", {}, { basic.id })
    reply.interaction_data = "ziqiao_jiezhao_top"
    local use = UseCardData:new { from = p, tos = { other }, card = Fk:cloneCard("ziqiao__duel"), extra_data = {} }
    local entryId = "jiezhao_self_support_canqu"
    A.addEntry(use, { id = entryId, condition = "canqu", effect = "draw" })
    lu.assertFalse(A.conditionSatisfied(room, p, "canqu"))
    local before = #p:getCardIds("h")
    FkTest.setNextReplies(p, { reply })
    local result = A.resolve(room, use)
    local entry = table.find(result.entries, function(item) return item.id == entryId end)
    lu.assertEquals(entry.support, { player = p.id, card = basic.id })
    lu.assertTrue(A.hasEffect(use, "draw"), "截诏助战应能触发非助战条件的应变效果")
    lu.assertEquals(#p:getCardIds("h"), before, "置顶一张后摸一张，手牌数不变")
    lu.assertEquals(room:getCardArea(basic.id), Card.PlayerHand)
  end)
end

function Testziqiao_buchen_middle:testJianStatusShowsCountAndPopupListAcrossUpdates()
  play("wei041", function(room, p)
    local client_room = __dofile("../../../tests/support/client_room.lua")
    local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
    local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local J = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.recommendations"
    lu.assertTrue(SkillStatus.watches(J.mark))

    local g1, g2, g3 = "ziqiao_heg__wei001", "ziqiao_heg__shu001", "ziqiao_heg__wu001"
    room:setPlayerMark(p, J.mark, { g1, g2, g3 })

    local function checkStates(expectedValue, expectedNames)
      client_room.run(room, function(clients)
        local client = ZiqiaoClient:new(ClientInstance.client)
        client.players = clients
        local savedSelf = Self
        Self = clients[2]
        local ok, err = pcall(function()
          local entry = table.find(client:skillStates(p.id), function(s) return s.id == J.mark end)
          if expectedValue == nil then
            lu.assertNil(entry)
          else
            lu.assertNotNil(entry)
            lu.assertEquals(entry.title, "荐")
            lu.assertEquals(entry.value, expectedValue)
            lu.assertEquals(entry.qml, {
              uri = "LunarLtk.Pages.InfoPopups",
              name = "ViewGeneralPile",
              prop = { name = J.mark, cardNames = expectedNames },
            })
          end
        end)
        Self = savedSelf
        if not ok then error(err, 0) end
      end)
    end

    checkStates("3", { g1, g2, g3 })
    room:removeTableMark(p, J.mark, g2)
    checkStates("2", { g1, g3 })
    room:setPlayerMark(p, J.mark, 0)
    checkStates(nil, nil)
  end)
end

function Testziqiao_buchen_middle:testSijuCardNameLabelMapsBackToCard()
  play("shujin096",function(room,p)
    local skill=assert(Fk.skills["ziqiao__skill_shujin096_2"])
    local viewas
    for _,spec in ipairs(skill:getSkeleton().effect_spec_list or {}) do
      if spec[1]=="viewas" then viewas=spec[3] break end
    end
    lu.assertNotNil(viewas and viewas.view_as,"缺少死拒的 ViewAs 效果")
    local fake={interaction={data=Fk:translate("ziqiao__archery_attack")}}
    local card=viewas.view_as(fake,p,{})
    lu.assertNotNil(card,"下拉框译文应能反查回实际牌名")
    lu.assertEquals(card.name,"ziqiao__archery_attack")
  end)
end

function Testziqiao_buchen_middle:testWeijingResponseDefaultsToRequestedJinkAndConsumesRound()
  local result={}
  play("weijin069",function(room,p)
    local ok,e=pcall(function()
      local skill=assert(Fk.skills["ziqiao__skill_weijin069_1"])
      local viewas
      for _,spec in ipairs(skill:getSkeleton().effect_spec_list or {}) do
        if spec[1]=="viewas" then viewas=spec[3] break end
      end
      lu.assertNotNil(viewas and viewas.view_as,"缺少卫境的 ViewAs 效果")
      local old=Fk.currentResponsePattern
      Fk.currentResponsePattern="jink"
      result.card=viewas.view_as({interaction=nil},p,{})
      Fk.currentResponsePattern=old
      lu.assertNotNil(result.card,"服务端重建求闪时应回退到闪")
      lu.assertEquals(result.card.trueName,"jink")
      Fk.currentResponsePattern=nil
      result.cardNoPattern=viewas.view_as({interaction={data="jink"}},p,{})
      lu.assertNotNil(result.cardNoPattern,"pattern 已清除时应信任交互框回传的闪")
      lu.assertEquals(result.cardNoPattern.trueName,"jink")
      room:setPlayerMark(p,skill.name.."-round",1)
      Fk.currentResponsePattern="jink"
      result.again=viewas.view_as({interaction=nil},p,{})
      Fk.currentResponsePattern=old
      lu.assertNil(result.again,"本轮已发动后不能重复使用")
    end)
    if not ok then result.err=e end
  end)
  lu.assertNil(result.err)
  lu.assertNotNil(result.card)
  lu.assertNil(result.again)
end

function Testziqiao_buchen_middle:testFengyangStatusLabelsEveryQueueMember()
  play("wu086", function(room, p, other, outsider)
    room:setPlayerProperty(other, "kingdom", "wu")
    local function state(who)
      return table.find(SkillStatus.forPlayer(who), function(entry) return entry.id == "ziqiao_fengyang" end)
    end
    lu.assertNotNil(state(p), "风扬持有者应在队列中显示风扬标签")
    lu.assertNotNil(state(other), "风扬队列其他成员应显示风扬标签")
    lu.assertNil(state(outsider), "队列外角色不应显示风扬标签")
  end)
end

return { name = "ziqiao_buchen_middle" }
