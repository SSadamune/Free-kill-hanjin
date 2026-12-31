local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
local W = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local data = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.data"
local function id(code) return "ziqiao__skill_" .. code end
local function run(fn)
  local done = false
  FkTest.runInRoom(function()
    local room = FkTest.room
    fn(room, table.unpack(room.players))
    done = true
  end)
  lu.assertTrue(done, "原生场景应执行完全部断言")
end
local function general(room, p, code)
  fixture.installDualGenerals(room, p, { main = "ziqiao_heg__" .. code, deputy = "ziqiao_test__han_2" })
end
local function card(room, p, name, suit, n)
  local c = room:printCard(name, suit or Card.Spade, n or 7)
  room:obtainCard(p, c, false, fk.ReasonJustMove)
  return c
end
local function activate(room, p, name, to)
  room:handleUseCardReply(p, FkTest.ReplyUseSkill(name, { to }, {}))
end
local function accept(room, name, fn)
  fixture.withSkillRequests(room, name, { askToSkillInvoke = function() return true end }, fn)
end
local function pick(room, name, to, fn)
  fixture.withSkillRequests(room, name, { askToChoosePlayers = function() return { to } end }, fn)
end
local function turn(p, reason)
  FkTest.setNextReplies(p, { "" })
  GameEvent.Turn:create(TurnData:new(p, reason or "game_rule", { Player.Play })):exec()
end

Testziqiao_zongheng_generals = {
  setup = function()
    rooms.initZiqiaoRoom()
    run(function(room, p)
      fixture.installBlankGenerals(room, { "han", "han", "wei", "shu" })
      room.current = p
      p.phase = Player.Play
    end)
  end,
  tearDown = rooms.clearRoom,
}
local T = Testziqiao_zongheng_generals

Testziqiao_zongheng_generals_metadata = {}

function Testziqiao_zongheng_generals_metadata:testCompletePack()
  local originals, variants = 0, 0
  local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
  lu.assertEquals(#Fk.packages.ziqiao_zongheng.generals, 12)
  for _, g in ipairs(data.generals) do
    local general = Fk.generals["ziqiao_heg__" .. g.code]
    lu.assertEquals(general.kingdom, g.code:match("^%a+"))
    lu.assertEquals(Guest.guestKingdoms(general.name), g.guests or {})
    for i = 1, g.skills do
      local name = id(g.code .. "_" .. i)
      lu.assertTrue(table.contains(general:getSkillNameList(), name))
      lu.assertNotNil(Fk.skills[name])
      originals = originals + 1
      if g.variant == i then
        lu.assertNotNil(Fk.skills[name .. "_zongheng"])
        lu.assertFalse(table.contains(general:getSkillNameList(), name .. "_zongheng"))
        variants = variants + 1
      end
    end
  end
  lu.assertEquals({ originals, variants }, { 24, 6 })
end

function T:testWanglangTieAndLoss()
  run(function(room, p, to)
    general(room, p, "wei058")
    local name = id("wei058_1")
    local function contest(a, b)
      local c = card(room, p, "ziqiao__slash", Card.Diamond, a)
      local d = card(room, to, "ziqiao__slash", Card.Club, b)
      FkTest.setNextReplies(p, { FkTest.ReplyChooseCards({ c.id }) })
      FkTest.setNextReplies(to, { FkTest.ReplyChooseCards({ d.id }) })
      activate(room, p, name, to)
    end
    local hp, hand = p.hp, p:getHandcardNum()
    contest(7, 7)
    lu.assertTrue(to:hasSkill(name .. "_zongheng"))
    lu.assertEquals({ p.hp, p:getHandcardNum(), p:getMark(Z.gusheLimit) }, { hp, hand, 0 })
    -- 让王朗作为被拼点者落败。此前已经用过的一次鼓舌仍然记在本阶段。
    local c = card(room, p, "ziqiao__slash", Card.Diamond, 2)
    local d = card(room, to, "ziqiao__slash", Card.Club, 10)
    FkTest.setNextReplies(p, { FkTest.ReplyChooseCards({ c.id }) })
    FkTest.setNextReplies(to, { FkTest.ReplyChooseCards({ d.id }) })
    to:pindian({ p }, "test")
    lu.assertEquals({ p.hp, p:getHandcardNum() }, { hp - 1, hand + 3 })
    lu.assertEquals(to:getMark(Z.gusheLimit), 1)
    lu.assertEquals(p:usedSkillTimes(name, Player.HistoryPhase), 1)
    lu.assertTrue(Fk.skills[name]:canUse(p))
  end)
end

function T:testGrantDuringRecipientsTurn()
  run(function(room, p, owner)
    local base = id("wu089_2")
    general(room, owner, "wu089")
    room:handleAddLoseSkills(p, base)
    local grantOnce = fk.CreateSkill { name = "#ziqiao_test_zongheng_turn_grant" }
    grantOnce:addEffect(fk.EventPhaseStart, {
      can_refresh = function(self, event, target, who)
        return target == p and who == p and p.phase == Player.Play and p:getMark("ziqiao_test_granted") == 0
      end,
      on_refresh = function()
        Z.offer(room, owner, { p }, base, true)
        room:setPlayerMark(p, "ziqiao_test_granted", 1)
      end,
    })
    room:addSkill(grantOnce:createSkill())
    turn(p)
    lu.assertTrue(p:hasSkill(base .. "_zongheng"))
    -- 受授者失去自己原有的原版，不影响已经获授的纵横版。
    room:handleAddLoseSkills(p, "-" .. base)
    turn(owner)
    lu.assertTrue(p:hasSkill(base .. "_zongheng"))
    p:turnOver()
    turn(p)
    lu.assertTrue(p:hasSkill(base .. "_zongheng"))
    turn(p, "ziqiao_test_extra_turn")
    lu.assertFalse(p:hasSkill(base .. "_zongheng"))
    lu.assertTrue(owner:hasSkill(base))
  end)
end

function T:testBoyanHandBanAndVariant()
  run(function(room, p, to, third)
    general(room, p, "wu089")
    local base = id("wu089_2")
    pick(room, base, to, function() activate(room, p, base, to) end)
    lu.assertEquals(to:getHandcardNum(), to.maxHp)
    lu.assertEquals(to:getMark(Z.handBanSource), base)
    local c = Fk:getCardById(to:getCardIds("h")[1])
    lu.assertTrue(to:prohibitUse(c))
    lu.assertTrue(to:prohibitResponse(c))
    lu.assertFalse(to:prohibitUse(Fk:cloneCard("ziqiao__slash")))
    local before = third:getHandcardNum()
    activate(room, to, base .. "_zongheng", third)
    lu.assertEquals(third:getHandcardNum(), before)
    lu.assertEquals(third:getMark(Z.handBan), 1)
    lu.assertEquals(third:getMark(Z.handBanSource), base .. "_zongheng")
    lu.assertFalse(third:hasSkill(base .. "_zongheng"))
    room:handleAddLoseSkills(p, base .. "_zongheng")
    activate(room, p, base .. "_zongheng", to)
    lu.assertEquals(p:usedSkillTimes(base .. "_zongheng", Player.HistoryPhase), 1)
    lu.assertEquals(to:getMark(Z.handBanSource), base)
    turn(p)
    lu.assertEquals({ to:getMark(Z.handBan), to:getMark(Z.handBanSource) }, { 0, 0 })
  end)
end

function T:testWeimengUsesActualTakeAndDifferentCaps()
  run(function(room, p, to)
    general(room, p, "shu074")
    room:setPlayerProperty(p, "hp", 1)
    local base = id("shu074_2")
    for i = 1, 4 do card(room, to, "ziqiao__slash") end
    local before = to:getHandcardNum()
    local function exchange(name, expectedCap, take)
      local returned
      fixture.withSkillRequests(room, name, {
        askToChooseCards = function(_, chooser, params)
          local fields = params.prompt:split(":")
          lu.assertEquals(fields[4], name)
          if params.target == to then
            lu.assertEquals(params.max, expectedCap)
            lu.assertEquals(tonumber(fields[5]), expectedCap)
            lu.assertStrContains(Fk:translate(fields[1]), "交给其等量的牌")
            local cards = to:getCardIds("h")
            return { table.unpack(cards, 1, take) }
          end
          lu.assertEquals(params.min, take)
          returned = true
          return { table.unpack(p:getCardIds("h"), 1, take) }
        end,
        askToChoosePlayers = function() return {} end,
      }, function() activate(room, p, name, to) end)
      lu.assertEquals(to:getHandcardNum(), before)
      lu.assertTrue(returned or p:getHandcardNum() == 0)
    end
    exchange(base, 1, 1)
    room:handleAddLoseSkills(p, base .. "_zongheng")
    exchange(base .. "_zongheng", math.min(before, p.maxHp), 2)
  end)
end

function T:testWeimengReturnsOneForWanweiReplacingTwo()
  run(function(room, p, bian, to)
    general(room, p, "shu074")
    general(room, bian, "wei022")
    local name = id("shu074_2")
    local first, second = card(room, to, "ziqiao__slash"), card(room, to, "ziqiao__jink")
    local replacement = card(room, bian, "ziqiao__peach")
    local gift = card(room, p, "ziqiao__jink")
    FkTest.setNextReplies(bian, { FkTest.ReplyChooseCards({ replacement.id }) })
    fixture.withSkillRequests(room, name, {
      askToChooseCards = function(_, chooser, params)
        if params.target == to then return { first.id, second.id } end
        lu.assertEquals({ params.min, params.max }, { 1, 1 })
        return { gift.id }
      end,
      askToChoosePlayers = function() return {} end,
    }, function() activate(room, p, name, to) end)
    lu.assertTrue(table.contains(p:getCardIds("h"), replacement.id))
    for _, c in ipairs({ first, second, gift }) do lu.assertTrue(table.contains(to:getCardIds("h"), c.id)) end
  end)
end

function T:testAnyongLivingWithBothGeneralsShown()
  run(function(room, p, ally, victim)
    general(room, p, "qun078")
    room:setPlayerProperty(ally, "kingdom", "qun")
    local hp, old = p.hp, victim.hp
    accept(room, id("qun078_2"), function() room:damage { from = ally, to = victim, damage = 1 } end)
    lu.assertEquals(victim.hp, old - 2)
    lu.assertEquals(p.hp, hp - 1)
    lu.assertFalse(p:hasSkill(id("qun078_2")))
  end)
end

function T:testSankuMaxHpZero()
  run(function(room, p)
    general(room, p, "jin042")
    room:setPlayerProperty(p, "maxHp", 2)
    room:setPlayerProperty(p, "hp", 1)
    room:loseHp(p, 1)
    lu.assertEquals({ p.hp, p.maxHp }, { 1, 1 })
    room:loseHp(p, 1)
    lu.assertTrue(p.dead)
  end)
end

function T:testJizhanIgnoresDeadTargetsWhenComparingRange()
  run(function(room, p, a, b, c)
    for i = 5, #room.players do room:setPlayerMark(room.players[i], MarkEnum.PlayerRemoved .. "-turn", 1) end
    general(room, p, "jin045")
    c.dead = true
    room:setPlayerProperty(c, "dead", true)
    local weapon = card(room, p, "ziqiao__qinggang_sword") -- 攻击范围2
    local view = Fk.skills[id("jin045_1")]
    view.interaction.data = "ziqiao__archery_attack"
    lu.assertNotNil(view:viewAs(p, { weapon.id }), "死亡角色不应计入万箭齐发的合法目标数")
  end)
end

function T:testJizhanAllLegalTargetsAndArmor()
  run(function(room, p, a, b, c)
    for i = 5, #room.players do room:setPlayerMark(room.players[i], MarkEnum.PlayerRemoved .. "-turn", 1) end
    general(room, p, "jin045")
    local name = id("jin045_1")
    local short = card(room, p, "ziqiao__qinggang_sword")
    local long = card(room, p, "ziqiao__spear")
    local view = Fk.skills[name]
    view.interaction.data = "ziqiao__archery_attack"
    lu.assertNil(view:viewAs(p, { short.id }))
    local vine = card(room, c, "ziqiao__vine")
    room:moveCardTo(vine, Card.PlayerEquip, c, fk.ReasonJustMove)
    local converted = view:viewAs(p, { long.id })
    lu.assertNotNil(converted)
    local hp = { a.hp, b.hp, c.hp }
    local partial = FkTest.ReplyUseSkill(name, { a }, { long.id })
    partial.interaction_data = "ziqiao__archery_attack"
    room:handleUseCardReply(p, partial)
    lu.assertEquals(room:getCardArea(long.id), Card.PlayerHand)
    local all = FkTest.ReplyUseSkill(name, {}, { long.id })
    all.interaction_data = "ziqiao__archery_attack"
    room:handleUseCardReply(p, all)
    lu.assertEquals({ a.hp, b.hp, c.hp }, { hp[1] - 1, hp[2] - 1, hp[3] - 1 })
    -- 调虎移出一人后只剩两个合法目标。
    room:setPlayerMark(c, MarkEnum.PlayerRemoved .. "-turn", 1)
    view.interaction.data = "ziqiao__archery_attack"
    converted = view:viewAs(p, { short.id })
    lu.assertNotNil(converted)
    lu.assertEquals(#converted:getDefaultTarget(p), 2)
  end)
end

function T:testKuangcaiTracksUseAndActualDamage()
  run(function(room, p, to)
    general(room, p, "qun060")
    local max = p:getMaxCards()
    local equip = card(room, p, "ziqiao__crossbow")
    room:useCard { from = p, tos = { p }, card = equip }
    lu.assertEquals(p:getMaxCards(), max - 2)
    room:damage { from = p, to = to, damage = 1 }
    lu.assertEquals(p:getMaxCards(), max - 1)
  end)
end

function T:testLieshiActualSlashAndGrant()
  run(function(room, p, to, third)
    general(room, p, "han027")
    local base = id("han027_1")
    local cost = card(room, third, "ziqiao__jink", Card.Diamond)
    local hp = to.hp
    fixture.withSkillRequests(room, base, {
      askToDiscard = function(_, who, params)
        if who ~= third then return {} end
        lu.assertTrue(Exppattern:Parse(params.pattern):match(cost))
        room:throwCard(cost.id, base, third, third)
        return { cost.id }
      end,
      askToChoosePlayers = function(_, who, params)
        lu.assertEquals(#params.targets, 1)
        lu.assertIs(params.targets[1], third)
        return { third }
      end,
    }, function() activate(room, p, base, to) end)
    lu.assertEquals(to.hp, hp - 1)
    lu.assertTrue(third:hasSkill(base .. "_zongheng"))
    local diamond = card(room, third, "ziqiao__jink", Card.Diamond)
    local heart = card(room, third, "ziqiao__jink", Card.Heart)
    local asked = false
    fixture.withSkillRequests(room, base .. "_zongheng", {
      askToDiscard = function(_, who, params)
        asked = true
        lu.assertFalse(Exppattern:Parse(params.pattern):match(diamond))
        lu.assertTrue(Exppattern:Parse(params.pattern):match(heart))
        return {}
      end,
    }, function() activate(room, third, base .. "_zongheng", to) end)
    lu.assertTrue(asked)
  end)
end

function T:testQiongjiePaysForAlliedEmptyHand()
  run(function(room, p, to)
    general(room, p, "han027")
    if to:isKongcheng() then card(room, to, "ziqiao__jink") end
    local before = p.maxHp
    fixture.withSkillRequests(room, id("han027_2"), {
      askToChoice = function() return "ziqiao-qiongjie-hp" end,
    }, function() room:throwCard(to:getCardIds("h"), "test", to, to) end)
    lu.assertEquals({ p.maxHp, to:getHandcardNum() }, { before - 1, 2 })
  end)
end

function T:testHonghuanMingzheAndDunmu()
  run(function(room, p, ally)
    general(room, p, "wu018")
    room:setPlayerProperty(ally, "kingdom", "wu")
    local red = card(room, p, "ziqiao__jink", Card.Heart)
    local initial = p:getHandcardNum()
    p.phase, room.current = Player.NotActive, ally
    local judge = { who = ally, reason = "test", pattern = ".|.|heart" }
    fixture.withSkillRequests(room, id("wu018_1"), {
      askToCards = function() return { red.id } end,
    }, function()
      accept(room, id("wu018_3"), function() room:judge(judge) end)
    end)
    lu.assertEquals(p:usedSkillTimes(id("wu018_1"), Player.HistoryGame), 1, "弘缓需要真正打出")
    lu.assertEquals(p:usedSkillTimes(id("wu018_3"), Player.HistoryGame), 1)
    lu.assertEquals(p:getHandcardNum(), initial)
    lu.assertEquals(room:getCardArea(red.id), Card.DiscardPile)
    room.current, p.phase = p, Player.Play
    local old = card(room, p, "ziqiao__slash")
    local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
    lu.assertFalse(cards.hasAllianceMark(old))
    fixture.withSkillRequests(room, id("wu018_2"), {
      askToCards = function() return { old.id } end,
    }, function() p:drawCards(2, "test") end)
    lu.assertTrue(cards.hasAllianceMark(old))
    turn(p)
    lu.assertFalse(cards.hasAllianceMark(old))
  end)
end

local function yusuiDiscardSufficiency(enough)
  run(function(room, p, source)
    general(room, p, "wu089")
    source:throwAllCards("he")
    local equipped = card(room, source, "ziqiao__crossbow")
    room:moveCardTo(equipped, Card.PlayerEquip, source, fk.ReasonJustMove)
    if enough then
      for _ = 1, source.maxHp - 1 do card(room, source, "ziqiao__jink") end
    end
    local slash = card(room, source, "ziqiao__slash")
    local before = p.hp
    fixture.withSkillRequests(room, id("wu089_1"), {
      askToSkillInvoke = function() return true end,
      askToChoice = function(_, _, params)
        lu.assertEquals(table.contains(params.choices, "ziqiao-yusui-discard"), enough)
        return enough and "ziqiao-yusui-discard" or "ziqiao-yusui-hp"
      end,
    }, function() room:useCard { from = source, tos = { p }, card = slash } end)
    lu.assertEquals(p:usedSkillTimes(id("wu089_1"), Player.HistoryGame), 1)
    lu.assertTrue(p.hp < before)
    lu.assertEquals(room:getCardArea(equipped.id), enough and Card.DiscardPile or Card.PlayerEquip)
  end)
end

function T:testYusuiLosesHpThenDiscardsEquipment() yusuiDiscardSufficiency(true) end
function T:testYusuiDoesNotOfferIncompleteDiscard() yusuiDiscardSufficiency(false) end

function T:testWangguiSharedDamageLimitAndOtherGeneral()
  run(function(room, p, to)
    fixture.installDualGenerals(room, p, { main = "ziqiao_heg__wei084", deputy = "ziqiao_heg__wei004" })
    local old = p:getHandcardNum()
    accept(room, id("wei084_1"), function()
      room:damage { from = to, to = p, card = Fk:cloneCard("ziqiao__slash", Card.Spade, 8), damage = 1 }
      room:damage { from = p, to = to, damage = 1 }
    end)
    lu.assertEquals(p:getHandcardNum(), old + 1)
    lu.assertEquals({ p.general, p.deputyGeneral }, { "ziqiao_heg__wei084", "anjiang" })
    lu.assertEquals(p:usedSkillTimes(id("wei084_1"), Player.HistoryGame), 1)
  end)
end

function T:testFeiduSourceChoosesAndHidesDeputy()
  run(function(room, p, source)
    fixture.installDualGenerals(room, p, { main = "ziqiao_heg__jin001", deputy = "ziqiao_heg__jin045" })
    room:setPlayerProperty(p, "maxHp", 6)
    room:setPlayerProperty(p, "hp", 6)
    local asks = 0
    fixture.withSkillRequests(room, id("jin045_2"), {
      askToSkillInvoke = function(_, who)
        lu.assertIs(who, source)
        asks = asks + 1
        return asks == 2
      end,
    }, function()
      room:damage { from = source, to = p, damage = 1 }
      lu.assertEquals(p.deputyGeneral, "ziqiao_heg__jin045")
      room:damage { from = source, to = p, damage = 1 }
      lu.assertEquals(p.deputyGeneral, "anjiang")
    end)
    lu.assertEquals(asks, 2)
    local slash = card(room, source, "ziqiao__slash")
    local jink = card(room, p, "ziqiao__jink")
    local hp = p.hp
    FkTest.setNextReplies(p, { { card = jink.id, targets = {} } })
    room:useCard { from = source, tos = { p }, card = slash }
    lu.assertTrue(table.contains(p:getCardIds("h"), jink.id))
    lu.assertEquals(p.hp, hp - 1)
  end)
end

function T:testFenglueIncludesJudgementZone()
  run(function(room, p, to)
    general(room, p, "qun078")
    local a = card(room, p, "ziqiao__slash", Card.Spade, 12)
    local b = card(room, to, "ziqiao__slash", Card.Club, 1)
    local weapon = card(room, to, "ziqiao__spear")
    local delayed = card(room, to, "ziqiao__indulgence")
    room:moveCardTo(weapon, Card.PlayerEquip, to, fk.ReasonJustMove)
    room:moveCardTo(delayed, Card.PlayerJudge, to, fk.ReasonJustMove)
    FkTest.setNextReplies(p, { FkTest.ReplyChooseCards({ a.id }) })
    FkTest.setNextReplies(to, { FkTest.ReplyChooseCards({ b.id }) })
    fixture.withSkillRequests(room, id("qun078_1"), {
      askToChooseCards = function(_, who, params)
        lu.assertIs(who, to)
        lu.assertEquals(params.flag, "hej")
        return { weapon.id, delayed.id }
      end, askToChoosePlayers = function() return {} end,
    }, function() activate(room, p, id("qun078_1"), to) end)
    lu.assertIs(room:getCardOwner(delayed.id), p)
    lu.assertIs(room:getCardOwner(weapon.id), p)
    lu.assertEquals(room:getCardArea(delayed.id), Card.PlayerHand)
  end)
end

function T:testJianliangTiedMinimumAndZiqiaoCosts()
  run(function(room, p, ally, enemy)
    general(room, p, "shu074")
    room:setPlayerProperty(ally, "kingdom", "shu")
    for _, to in ipairs(room.players) do
      if not to:isKongcheng() then room:throwCard(to:getCardIds("h"), "test", to, to) end
    end
    accept(room, id("shu074_1"), function()
      GameEvent.Turn:create(TurnData:new(p, "game_rule", { Player.Draw })):exec()
    end)
    lu.assertEquals(ally:getHandcardNum(), 1)
    lu.assertEquals(enemy:getHandcardNum(), 0)
    general(room, p, "shu078")
    local other = card(room, enemy, "ziqiao__jink")
    local slash = card(room, enemy, "ziqiao__slash")
    local before = p:getHandcardNum()
    fixture.withSkillRequests(room, id("shu078_1"), {
      askToSkillInvoke = function() return true end,
      askToChooseCard = function(_, who, params)
        lu.assertIs(who, p)
        lu.assertIs(params.target, enemy)
        return other.id
      end,
    }, function() room:useCard { from = enemy, tos = { p }, card = slash } end)
    lu.assertEquals(room:getCardArea(other.id), Card.DiscardPile)
    lu.assertEquals(p:getHandcardNum(), before - 1)
  end)
end

function T:testZiqiaoNudeOwnerCannotUseSharedWoodAsCondition()
  run(function(room, p, lord, enemy)
    general(room, p, "shu078")
    general(room, lord, "em_wu010")
    room:setPlayerProperty(p, "kingdom", "wu")
    room:setPlayerProperty(lord, "kingdom", "wu")
    room:setPlayerProperty(enemy, "kingdom", "wei")
    p:throwAllCards("he")
    local wood = card(room, lord, "ziqiao__jink", Card.Heart, 3)
    lord:addToPile(W.pile, wood.id, true, W.source)
    local other = card(room, enemy, "ziqiao__jink", Card.Club, 2)
    local slash = card(room, enemy, "ziqiao__slash", Card.Spade, 7)
    -- “薪”确实是合法代弃候选，只有“本人有牌”这一门槛应阻止发动。
    local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
    lu.assertTrue(Discard.discardableCount(p, {
      include_equip = true, skill_name = id("shu078_1"),
    }) > 0)
    fixture.withSkillRequests(room, id("shu078_1"), {
      askToSkillInvoke = function() error("宗预本人无牌时不应询问气傲") end,
    }, function()
      room:useCard { from = enemy, tos = { p }, card = slash }
    end)
    -- “若你有牌”只看本人手牌区和装备区；旗上的“薪”不能使条件成立。
    lu.assertEquals(room:getCardArea(wood.id), Card.PlayerSpecial)
    lu.assertEquals(#lord:getPile(W.pile), 1)
    lu.assertTrue(table.contains(enemy:getCardIds("h"), other.id))
    lu.assertEquals(p:getCardIds("he"), {})
    lu.assertEquals(p:usedSkillTimes(id("shu078_1"), Player.HistoryGame), 0)
  end)
end

function T:testCihuangUsesOwnersHistoryAndBarsOnlyLoser()
  run(function(room, p, opponent, ally)
    general(room, p, "jin042")
    local base = id("jin042_1")
    local slash = card(room, p, "ziqiao__slash")
    local jink = card(room, opponent, "ziqiao__jink", Card.Heart)
    FkTest.setNextReplies(opponent, { { card = jink.id, targets = {} } })
    room:useCard { from = p, tos = { opponent }, card = slash }
    lu.assertEquals(p:getTableMark(Z.responses), { "ziqiao__slash" })
    lu.assertEquals(#opponent:getTableMark(Z.responses), 0)
    local dodge = card(room, p, "ziqiao__jink", Card.Heart)
    local low = card(room, p, "ziqiao__slash", Card.Club, 2)
    local high = card(room, opponent, "ziqiao__slash", Card.Heart, 12)
    room:handleAddLoseSkills(p, base .. "_zongheng")
    FkTest.setNextReplies(p, { FkTest.ReplyChooseCards({ low.id }), { card = dodge.id, targets = {} } })
    FkTest.setNextReplies(opponent, { FkTest.ReplyChooseCards({ high.id }) })
    local chosen
    fixture.withSkillRequests(room, base .. "_zongheng", {
      askToUseVirtualCard = function(_, winner, params)
        lu.assertIs(winner, opponent)
        lu.assertEquals(params.name, { "ziqiao__slash" })
        lu.assertStrContains(Fk:translate(params.prompt), "雌黄·纵横")
        lu.assertStrContains(Fk:translate(params.prompt), "没赢的角色不能响应此牌")
        chosen = Fk:cloneCard("ziqiao__slash")
        chosen.skillName = base .. "_zongheng"
        return { from = winner, card = chosen, tos = { p }, extraUse = true }
      end,
    }, function() activate(room, p, base .. "_zongheng", opponent) end)
    local last = room.logic:getEventsByRule(GameEvent.UseCard, 1, function(e) return e.data.card == chosen end,
      nil, Player.HistoryGame)[1]
    lu.assertNotNil(last)
    lu.assertIs(last.data.from, opponent)
    lu.assertIs(last.data.disresponsiveList[1], p)
    lu.assertFalse(table.contains(last.data.disresponsiveList, ally))
    lu.assertTrue(table.contains(p:getCardIds("h"), dodge.id))
  end)
end

function T:testShejianRejectsMultipleAndYuyanSelectsUndamagedTarget()
  run(function(room, p, opponent, ally)
    general(room, opponent, "qun060")
    local slash = card(room, p, "ziqiao__slash")
    local before = opponent:getHandcardNum()
    if before == 0 then card(room, opponent, "ziqiao__slash") end
    general(room, p, "shu078")
    local counter = card(room, opponent, "ziqiao__jink", Card.Heart)
    local gift = card(room, opponent, "ziqiao__peach", Card.Heart)
    FkTest.setNextReplies(opponent, { { card = counter.id, targets = {} } })
    local asks = 0
    fixture.withSkillRequests(room, id("qun060_2"), {
      askToSkillInvoke = function() error("多目标杀不能发动舌剑") end,
    }, function()
      fixture.withSkillRequests(room, id("shu078_2"), {
        askToChoosePlayers = function(_, who, params)
          lu.assertEquals(#params.targets, 1)
          lu.assertIs(params.targets[1], opponent)
          lu.assertStrContains(Fk:translate(params.prompt), "由其选择让你弃置其一张牌，或交给你一张手牌")
          return { opponent }
        end,
        askToChoice = function(_, who, params)
          asks = asks + 1
          lu.assertIs(who, opponent)
          lu.assertEquals(params.prompt, "#ziqiao_yuyan-choice::" .. p.id)
          return "ziqiao-yuyan-give"
        end,
        askToChooseCards = function(_, who) lu.assertIs(who, opponent) return { gift.id } end,
      }, function() room:useCard { from = p, tos = { opponent, ally }, card = slash } end)
    end)
    lu.assertEquals(asks, 1)
    lu.assertIs(room:getCardOwner(gift.id), p)
    local hp = p.hp
    fixture.withSkillRequests(room, id("qun060_2"), {
      askToSkillInvoke = function() return true end,
      askToChoice = function() return "ziqiao-shejian-damage" end,
    }, function() room:useCard { from = p, tos = { opponent }, card = card(room, p, "ziqiao__slash") } end)
    lu.assertEquals(p.hp, hp - 1)
    lu.assertTrue(opponent:isKongcheng())
  end)
end

function T:testAnyongReadsRevealsAfterDamage()
  run(function(room, p, ally, victim)
    general(room, p, "qun078")
    room:setPlayerProperty(ally, "kingdom", "qun")
    fixture.installDualGenerals(room, victim, { main = "ziqiao_heg__wei004", deputy = "ziqiao_heg__wei005" })
    victim:hideGeneral(true)
    local reveal = fk.CreateSkill { name = "#ziqiao_test_anyong_on_damage" }
    reveal:addEffect(fk.Damaged, {
      can_refresh = function(self, e, to, who) return to == victim and who == victim end,
      on_refresh = function() victim:revealGeneral(true) end,
    })
    room:addSkill(reveal:createSkill())
    local hp = p.hp
    accept(room, id("qun078_2"), function() room:damage { from = ally, to = victim, damage = 1 } end)
    lu.assertEquals(victim.deputyGeneral, "ziqiao_heg__wei005")
    lu.assertFalse(p:hasSkill(id("qun078_2")))
    lu.assertEquals(p.hp, hp - 1)
  end)
end

function T:testAnyongDeadCountsAsZero()
  run(function(room, _, ally, victim, other)
    general(room, other, "qun078")
    room:setPlayerProperty(ally, "kingdom", "qun")
    room:setPlayerProperty(victim, "hp", 1)
    local hp = other.hp
    accept(room, id("qun078_2"), function() room:damage { from = ally, to = victim, damage = 2 } end)
    lu.assertTrue(victim.dead)
    lu.assertEquals(other.hp, hp)
    lu.assertTrue(other:hasSkill(id("qun078_2")))
  end)
end

return { name = "ziqiao_zongheng_generals" }, { name = "ziqiao_zongheng_generals_metadata" }
