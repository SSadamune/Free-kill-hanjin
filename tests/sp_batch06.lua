-- SP 第 06 批定向回归：同势力协作、弃牌堆动态计数与合纵改写（7 将，12 项牌面技能）。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local function inRoom(fn)
  local ok, result
  FkTest.runInRoom(function()
    ok, result = pcall(fn)
  end)
  if not ok then error(result, 0) end
  return result
end

local function clearCards(player)
  local ids = player:getCardIds("hej")
  if #ids > 0 then
    FkTest.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
  end
end

local function give(player, name, suit, number)
  local card = FkTest.room:printCard(name, suit or Card.Spade, number or 7)
  FkTest.room:obtainCard(player, card, false, fk.ReasonJustMove)
  return card
end

local function equip(player, name, suit, number)
  local card = FkTest.room:printCard(name, suit or Card.Spade, number or 2)
  FkTest.room:moveCardIntoEquip(player, card.id, "test", true)
  return card
end

local function killSeatsFrom(room, firstDeadSeat)
  for i = firstDeadSeat, #room.players do
    room:killPlayer { who = room.players[i] }
  end
end

local function pickPlayers(ids)
  return { card = { skill = "choose_players_skill", subcards = {} }, targets = ids }
end

local function pickHand(ids)
  return { card = { skill = "choose_cards_skill", subcards = ids }, targets = {} }
end

local function replyActive(skillName, ids, targetIds, interaction)
  return {
    card = { skill = skillName, subcards = ids or {} },
    targets = targetIds or {},
    interaction_data = interaction,
  }
end

Testziqiao_sp_batch06 = {
  setup = function()
    support.initBlankZiqiaoRoom({ "han", "han", "wei", "qun", "wu", "jin", "shu", "wei" })
  end,
  tearDown = support.clearRoom,
}

function Testziqiao_sp_batch06:testBatch06MetadataCompanionsGuestsAndBadges()
  local expected = {
    { id = "ziqiao_heg__han016b", kingdom = "han", hp = 3, prefix = "ziqiao_prefix_sp_fenbi", gender = General.Male, guests = {} },
    { id = "ziqiao_heg__han029", kingdom = "han", hp = 4, prefix = "ziqiao_prefix_sp_zongji", gender = General.Male, guests = {} },
    { id = "ziqiao_heg__han056", kingdom = "han", hp = 4, prefix = "ziqiao_prefix_sp_biece", gender = General.Male, guests = { "qun" } },
    { id = "ziqiao_heg__qun089", kingdom = "qun", hp = 4, prefix = "ziqiao_prefix_sp_baishuo", gender = General.Female, guests = {} },
    { id = "ziqiao_heg__jin033", kingdom = "jin", hp = 4, prefix = "ziqiao_prefix_sp_zongji", gender = General.Male, guests = {} },
    { id = "ziqiao_heg__qun174", kingdom = "qun", hp = 4, prefix = "ziqiao_prefix_sp_biece", gender = General.Male, guests = { "han", "wei" } },
    { id = "ziqiao_heg__wu054", kingdom = "wu", hp = 3, prefix = "ziqiao_prefix_sp_zunjiu", gender = General.Male, guests = { "shu" } },
  }
  for _, e in ipairs(expected) do
    local g = assert(Fk.generals[e.id], "missing general " .. e.id)
    lu.assertEquals(g.kingdom, e.kingdom)
    lu.assertEquals(g.hp, e.hp)
    lu.assertEquals(g.prefix, e.prefix)
    lu.assertEquals(g.gender, e.gender)
    lu.assertEquals(Guest.guestKingdoms(e.id), e.guests)
    for _, skName in ipairs(g:getSkillNameList(true)) do
      local desc = Fk:translate(":" .. skName)
      lu.assertNotEquals(desc, ":" .. skName)
    end
  end
  -- 珠联璧合：骆俊-刘宠(han016)、吴匡-何进(han005)。
  lu.assertTrue(Fk.generals.ziqiao_heg__han016b:isCompanionWith(Fk.generals.ziqiao_heg__han016))
  lu.assertTrue(Fk.generals.ziqiao_heg__han029:isCompanionWith(Fk.generals.ziqiao_heg__han005))
end

function Testziqiao_sp_batch06:testHan016bLuojunMinzeAndJiebing()
  local room = FkTest.room
  local luojun, ally, enemy, far = table.unpack(room.players, 1, 4)

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, luojun, { main = "ziqiao_heg__han016b", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, ally, { main = "ziqiao_test__han_1", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, enemy, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, far, { main = "ziqiao_test__qun_1", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    for _, p in ipairs({ luojun, ally, enemy, far }) do clearCards(p) end
    room.current = luojun
    luojun.phase = Player.Play
    SP.syncJiebing(room)
  end)

  -- 1. 〖悯泽〗：甲(ally) 0 手牌、骆俊 2 手牌，敌各有 2 手牌；骆俊交 2 张给甲，两条件同成立仍只摸 1 张，且次数改限 2 次。
  inRoom(function()
    local c1 = give(luojun, "ziqiao__slash", Card.Spade, 4)
    local c2 = give(luojun, "ziqiao__jink", Card.Heart, 5)
    give(enemy, "ziqiao__jink", Card.Club, 6)
    give(enemy, "ziqiao__jink", Card.Club, 7)
    give(far, "ziqiao__jink", Card.Diamond, 8)
    give(far, "ziqiao__jink", Card.Diamond, 9)

    room:handleUseCardReply(luojun, FkTest.ReplyUseSkill("ziqiao__skill_han016b_1", { ally }, { c1.id, c2.id }), nil)
    lu.assertEquals(ally:getHandcardNum(), 2)
    lu.assertEquals(luojun:getHandcardNum(), 1)
    lu.assertEquals(luojun:getMark(SP.MINZE_TWICE), 1)
    -- 第二次发动〖悯泽〗：交出唯一手牌给 enemy，交后骆俊手牌再次最少，再摸 1 张。
    local c3 = luojun:getCardIds("h")[1]
    room:handleUseCardReply(luojun, FkTest.ReplyUseSkill("ziqiao__skill_han016b_1", { enemy }, { c3 }), nil)
    lu.assertEquals(luojun:getHandcardNum(), 1)
    -- 本阶段已累计发动两次，不可再发动。
    lu.assertFalse(Fk.skills["ziqiao__skill_han016b_1"]:canUse(luojun))
  end)

  -- 2. 〖皆兵〗：同势力甲(ally)获附着技，两红一黑全部手牌当无距离【杀】或普通【无懈可击】；
  -- 检验部分手牌拒绝、全黑拒绝、决斗纯打出拒绝、不能转国无懈。
  inRoom(function()
    lu.assertTrue(ally:hasSkill(SP.JIEBING_ATTACHED))
    clearCards(ally)
    clearCards(far)
    local r1 = give(ally, "ziqiao__jink", Card.Heart, 2)
    local r2 = give(ally, "ziqiao__jink", Card.Diamond, 3)
    local b1 = give(ally, "ziqiao__slash", Card.Spade, 4)

    -- 部分手牌被拒绝；国无懈被拒绝；纯打出（response = true）被拒绝。
    local sk = Fk.skills[SP.JIEBING_ATTACHED]
    sk.interaction = { data = "ziqiao__slash" }
    lu.assertNil(sk:viewAs(ally, { r1.id, b1.id }))
    sk.interaction = { data = "ziqiao__guozhan__nullification" }
    lu.assertNil(sk:viewAs(ally, { r1.id, r2.id, b1.id }))
    lu.assertFalse(sk:enabledAtResponse(ally, true))
    lu.assertTrue(sk:enabledAtNullification(ally))

    -- 用全部 3 张手牌当普通【无懈可击】抵消敌方【顺手牵羊】。
    sk.interaction = { data = "ziqiao__nullification" }
    local nullCard = sk:viewAs(ally, {})
    lu.assertNotNil(nullCard)
    lu.assertEquals(nullCard.name, "ziqiao__nullification")
    lu.assertEquals(#nullCard.subcards, 3)

    -- 用全部 3 张手牌当无距离限制的【杀】攻击距离 2 的 far（无武器基础攻击范围 1）。
    lu.assertEquals(ally:distanceTo(far), 2)
    lu.assertFalse(ally:inMyAttackRange(far))
    local farHp = far.hp
    local turnPlay = GameEvent.Turn:create(TurnData:new(ally, "game_rule", { Player.Play }))
    FkTest.setNextReplies(ally, { replyActive(SP.JIEBING_ATTACHED, {}, { far.id }, "ziqiao__slash"), "" })
    FkTest.setNextReplies(far, { "" })
    turnPlay:exec()
    lu.assertEquals(ally:getHandcardNum(), 0)
    lu.assertEquals(far.hp, farHp - 1)

    -- 手里全黑时不可发动。
    give(ally, "ziqiao__slash", Card.Spade, 9)
    give(ally, "ziqiao__jink", Card.Club, 10)
    lu.assertFalse(sk:enabledAtPlay(ally))
    lu.assertFalse(sk:enabledAtNullification(ally))
  end)
end

function Testziqiao_sp_batch06:testHan029WukuangWeigongAndLianzhu()
  local room = FkTest.room
  local enemy, wukuang, allyA, allyB = table.unpack(room.players, 1, 4)

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, enemy, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, wukuang, { main = "ziqiao_heg__han029", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, allyA, { main = "ziqiao_test__han_1", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, allyB, { main = "ziqiao_test__han_1", deputy = "ziqiao_test__han_2", kingdom = "han" })
    for _, p in ipairs({ enemy, wukuang, allyA, allyB }) do clearCards(p) end
    -- 重置本回合弃牌堆类别标记（clearCards 把牌移进了弃牌堆）。
    room.current = enemy
    room:setPlayerMark(enemy, SP.DISCARD_TYPES_MARK, 0)
  end)

  -- 1. X = 0 时（正在结算的【杀】尚未入弃牌堆），不能发动〖卫宫〗。
  inRoom(function()
    local slash = give(enemy, "ziqiao__slash", Card.Spade, 7)
    FkTest.setNextReplies(allyA, { "" })
    local hpBefore = enemy.hp
    room:useCard { from = enemy, tos = { allyA }, card = slash }
    lu.assertEquals(enemy.hp, hpBefore)
    -- 刚才那张【杀】结算完才进入弃牌堆，现在清空再测标准验收场景。
    room:setPlayerMark(enemy, SP.DISCARD_TYPES_MARK, 0)
  end)

  -- 2. 先有 1 张锦囊进弃牌堆(X=1)；allyA 用 1 张黑色装备转化【杀】被闪抵消（黑色不触发联诛），
  --    轮到 allyB 时弃牌堆已有锦囊+装备+基本(X=3)，allyB 用 2 红 1 黑转化无色【杀】被闪抵消 -> 触发吴匡〖联诛〗火【杀】造伤！
  inRoom(function()
    local trick = give(enemy, "ziqiao__duel", Card.Club, 1)
    room:moveCardTo(trick, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
    lu.assertEquals(SP.discardTypesCount(room), 1)

    local eqBlack = equip(allyA, "ziqiao__crossbow", Card.Club, 1)
    local b1 = give(allyB, "ziqiao__jink", Card.Heart, 2)
    local b2 = give(allyB, "ziqiao__jink", Card.Diamond, 3)
    local b3 = give(allyB, "ziqiao__jink", Card.Spade, 4)
    local eJink1 = give(enemy, "ziqiao__jink", Card.Heart, 6)
    local eJink2 = give(enemy, "ziqiao__jink", Card.Diamond, 7)
    local eSlash = give(enemy, "ziqiao__slash", Card.Spade, 8)
    enemy.hp = 4

    -- 询问顺序：
    -- allyA 取消闪受伤 -> 按行动顺序从 enemy(不参与) -> wukuang(无牌跳过) -> allyA(X=1，选黑装备)
    -- -> enemy 出 eJink1 闪掉（此时弃牌堆变 3 类：trick+equip+basic） -> allyB(X=3，选红红黑) -> enemy 出 eJink2 闪掉
    -- -> 吴匡触发〖联诛〗确认发动 -> enemy 无闪受 1 点火伤！
    FkTest.setNextReplies(wukuang, { "1" }) -- 只确认〖联诛〗
    FkTest.setNextReplies(allyA, { "", pickHand({ eqBlack.id }) })
    FkTest.setNextReplies(allyB, { pickHand({ b1.id, b2.id, b3.id }) })
    FkTest.setNextReplies(enemy, {
      { card = eJink1.id, targets = {} },
      { card = eJink2.id, targets = {} },
      "",
    })

    room:useCard { from = enemy, tos = { allyA }, card = eSlash }
    lu.assertEquals(SP.discardTypesCount(room), 3)
    lu.assertEquals(wukuang:usedSkillTimes("ziqiao__skill_han029_2", Player.HistoryTurn), 1)
    lu.assertEquals(enemy.hp, 3)
  end)

  -- 3. 卫宫中途来源已受伤害 -> 立即停止后续询问。
  inRoom(function()
    clearCards(enemy); clearCards(wukuang); clearCards(allyA); clearCards(allyB)
    room:setPlayerMark(enemy, SP.DISCARD_TYPES_MARK, 0)
    local trick = give(enemy, "ziqiao__duel", Card.Spade, 2)
    room:moveCardTo(trick, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
    local wCard = give(wukuang, "ziqiao__slash", Card.Spade, 3)
    local aCard = give(allyA, "ziqiao__slash", Card.Spade, 4)
    give(allyA, "ziqiao__slash", Card.Spade, 5) -- 入堆类别变成两种后，甲仍然付得起
    local eSlash = give(enemy, "ziqiao__slash", Card.Heart, 5)
    local enemyHp = enemy.hp

    FkTest.setNextReplies(wukuang, { pickHand({ wCard.id }) })
    FkTest.setNextReplies(allyA, { "" })
    FkTest.setNextReplies(enemy, { "" })

    local asked = {}
    skill_test.withSkillRequests(room, "ziqiao__skill_han029_1", {
      askToCards = function(r, who, params, ask)
        table.insert(asked, who.id)
        return ask(r, who, params)
      end,
    }, function() room:useCard { from = enemy, tos = { allyA }, card = eSlash } end)
    lu.assertEquals(enemy.hp, enemyHp - 1)
    lu.assertEquals(asked, {wukuang.id})
    -- allyA 未被消耗手牌（已提前中止询问）。
    lu.assertTrue(table.contains(allyA:getCardIds("h"), aCard.id))
  end)
end

local WEIGONG = "ziqiao__skill_han029_1"

local function hiddenWeigongScenario(action)
  inRoom(function()
    local room = FkTest.room
    local source, earlier, owner, later = table.unpack(room.players, 1, 4)
    skill_test.installBlankGenerals(room, {"wei", "han", "han", "han", "wu", "qun", "jin", "shu"})
    skill_test.installDualGenerals(room, owner, {
      main = "ziqiao_test__han_1", deputy = "ziqiao_heg__han029", kingdom = "han",
    })
    for _, p in ipairs(room.players) do clearCards(p) end
    owner:hideGeneral(true)
    owner:prelightSkill(WEIGONG, true)
    room:setCurrent(source)
    room:setPlayerMark(source, SP.DISCARD_TYPES_MARK, 0)
    room:moveCardTo(give(source, "ziqiao__duel"), Card.DiscardPile, nil, fk.ReasonDiscard, "test")
    lu.assertEquals(SP.discardTypesCount(room), 1)
    action(room, source, earlier, owner, later)
  end)
end

local function attackAndWatchWeigong(room, source, target, choose)
  local asked = {}
  skill_test.withSkillRequests(room, WEIGONG, {
    askToSkillInvoke = function() error("〖卫宫〗不能先问吴匡是否授权反击") end,
    askToCards = function(r, who, params, ask)
      table.insert(asked, who.id)
      local ids = choose(who, params.min_num)
      FkTest.setNextReplies(who, {ids and pickHand(ids) or ""})
      return ask(r, who, params)
    end,
  }, function()
    room:useCard { from = source, tos = {target}, card = give(source, "ziqiao__slash") }
  end)
  return asked
end

function Testziqiao_sp_batch06:testHiddenWeigongCannotRevealOnAllysCards()
  hiddenWeigongScenario(function(room, source, earlier, owner, later)
    give(earlier, "ziqiao__crossbow")
    give(later, "ziqiao__crossbow")
    local asked = attackAndWatchWeigong(room, source, earlier, function() end)
    lu.assertEquals(asked, {})
    lu.assertEquals(owner.deputyGeneral, "anjiang")
  end)
end

function Testziqiao_sp_batch06:testHiddenWeigongOwnerDeclines()
  hiddenWeigongScenario(function(room, source, earlier, owner, later)
    local cost = give(owner, "ziqiao__crossbow")
    give(later, "ziqiao__crossbow")
    local asked = attackAndWatchWeigong(room, source, earlier, function() end)
    lu.assertEquals(asked, {owner.id})
    lu.assertEquals(room:getCardArea(cost.id), Card.PlayerHand)
    lu.assertEquals(owner.deputyGeneral, "anjiang")
    lu.assertEquals(owner:usedSkillTimes(WEIGONG), 0)
  end)
end

function Testziqiao_sp_batch06:testHiddenWeigongCannotUseProhibitedSuit()
  hiddenWeigongScenario(function(room, source, earlier, owner, later)
    local cost = give(owner, "ziqiao__crossbow", Card.Spade)
    give(later, "ziqiao__crossbow")
    local suitMark = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status").fuliSuitMark
    room:setPlayerMark(owner, suitMark(Card.Spade), 1)
    local asked = attackAndWatchWeigong(room, source, earlier, function() return {cost.id} end)
    lu.assertEquals(asked, {})
    lu.assertEquals(room:getCardArea(cost.id), Card.PlayerHand)
    lu.assertEquals(owner.deputyGeneral, "anjiang")
  end)
end

function Testziqiao_sp_batch06:testHiddenWeigongCancelledBeforeDeclaration()
  hiddenWeigongScenario(function(room, source, earlier, owner, later)
    local cost = give(owner, "ziqiao__crossbow")
    give(later, "ziqiao__crossbow")
    local stopped = 0
    local cancel = fk.CreateSkill {name = "#ziqiao_test_cancel_weigong"}
    cancel:addEffect(fk.PreCardUse, {
      global = true, priority = 10,
      can_trigger = function(self, event, target, player, data)
        return target == owner and player == owner and table.contains(data.card.skillNames, WEIGONG)
      end,
      on_trigger = function()
        stopped = stopped + 1
        return true
      end,
    })
    local blocker = cancel:createSkill()
    Fk.skills[blocker.name] = blocker
    room:addSkill(blocker)
    local asked = attackAndWatchWeigong(room, source, earlier, function() return {cost.id} end)
    Fk.skills[blocker.name] = nil
    lu.assertEquals(stopped, 1)
    lu.assertEquals(asked, {owner.id})
    lu.assertEquals(room:getCardArea(cost.id), Card.PlayerHand)
    lu.assertEquals(owner.deputyGeneral, "anjiang")
    lu.assertEquals(owner:usedSkillTimes(WEIGONG), 0)
  end)
end

function Testziqiao_sp_batch06:testWeigongRevealsOnOwnSlashAndContinuesInOrder()
  hiddenWeigongScenario(function(room, source, earlier, owner, later)
    give(earlier, "ziqiao__crossbow")
    local own = give(owner, "ziqiao__crossbow")
    local laterCards = {}
    for i = 1, 3 do laterCards[i] = give(later, "ziqiao__slash").id end
    local jink = give(source, "ziqiao__jink")
    FkTest.setNextReplies(source, {FkTest.ReplyCard(jink, {}), ""})
    local hp = source.hp
    local asked = attackAndWatchWeigong(room, source, earlier, function(who, x)
      if who == owner then
        lu.assertFalse(owner:hasShownSkill(WEIGONG))
        lu.assertEquals(x, 1)
        return {own.id}
      end
      lu.assertIs(who, later)
      lu.assertTrue(owner:hasShownSkill(WEIGONG))
      lu.assertEquals(x, 3)
      return laterCards
    end)
    lu.assertEquals(asked, {owner.id, later.id})
    lu.assertEquals(room:getCardArea(own.id), Card.DiscardPile)
    lu.assertEquals(source.hp, hp - 1)
    lu.assertEquals(owner:usedSkillTimes(WEIGONG), 1)
  end)
end

function Testziqiao_sp_batch06:testShownWeigongAlliesChooseWithoutOwnerPermission()
  hiddenWeigongScenario(function(room, source, earlier, owner, later)
    owner:revealGeneral(true)
    give(earlier, "ziqiao__crossbow")
    give(owner, "ziqiao__crossbow")
    local cost = give(later, "ziqiao__crossbow")
    local hp = source.hp
    local asked = attackAndWatchWeigong(room, source, earlier, function(who)
      if who == later then return {cost.id} end
    end)
    lu.assertEquals(asked, {earlier.id, owner.id, later.id})
    lu.assertEquals(source.hp, hp - 1)
    lu.assertEquals(owner:usedSkillTimes(WEIGONG), 1)
  end)
end

function Testziqiao_sp_batch06:testHan056ZerongYufo()
  local room = FkTest.room
  local zerong, dyingAlly, fieldOwner, attacker = table.unpack(room.players, 1, 4)

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, zerong, { main = "ziqiao_heg__han056", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, dyingAlly, { main = "ziqiao_test__han_1", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, fieldOwner, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, attacker, { main = "ziqiao_test__qun_1", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    for _, p in ipairs({ zerong, dyingAlly, fieldOwner, attacker }) do clearCards(p) end
    room.current = attacker
  end)

  -- 1. 甲濒死，笮融将乙装备区的黑桃武器当【桃】救甲，笮融与乙各摸 1 张；本回合再次濒死不可再用。
  inRoom(function()
    dyingAlly.hp = 1
    local spear = equip(fieldOwner, "ziqiao__spear", Card.Spade, 12)
    local spear2 = equip(attacker, "ziqiao__qinggang_sword", Card.Spade, 6)
    lu.assertNotNil(spear2)

    FkTest.setNextReplies(dyingAlly, { "" })
    FkTest.setNextReplies(zerong, { replyActive("ziqiao__skill_han056_1", { spear.id }, {}) })
    FkTest.setNextReplies(fieldOwner, { "" })
    FkTest.setNextReplies(attacker, { "" })

    local zHand, fHand = zerong:getHandcardNum(), fieldOwner:getHandcardNum()
    room:damage { from = attacker, to = dyingAlly, damage = 1, skillName = "test" }
    lu.assertEquals(dyingAlly.hp, 1)
    lu.assertFalse(dyingAlly.dead)
    lu.assertEquals(zerong:getHandcardNum(), zHand + 1)
    lu.assertEquals(fieldOwner:getHandcardNum(), fHand + 1)
    lu.assertEquals(#fieldOwner:getCardIds("e"), 0)

    -- 本回合已发动一次，不能再次发动〖浴佛〗。
    lu.assertFalse(Fk.skills["ziqiao__skill_han056_1"]:enabledAtResponse(zerong, false))
    lu.assertFalse(Fk.skills["ziqiao__skill_han056_1"]:enabledAtPlay(zerong))
  end)

  -- 2. 新回合重置次数：乙只有黑桃手牌（场上无黑桃）时不可发动；乙判定区有黑桃时可在出牌阶段当【桃】自救。
  inRoom(function()
    zerong:setSkillUseHistory("ziqiao__skill_han056_1", 0, Player.HistoryTurn)
    zerong:setSkillUseHistory("#ziqiao__skill_han056_1_main_skill", 0, Player.HistoryTurn)
    for _, p in ipairs({ zerong, dyingAlly, fieldOwner, attacker }) do clearCards(p) end
    give(fieldOwner, "ziqiao__slash", Card.Spade, 9)
    zerong.hp = 2
    room.current = zerong
    zerong.phase = Player.Play
    lu.assertFalse(Fk.skills["ziqiao__skill_han056_1"]:enabledAtPlay(zerong))
    lu.assertFalse(Fk.skills["ziqiao__skill_han056_1"]:enabledAtResponse(zerong, false))

    -- 放一张黑桃【乐不思蜀】到乙判定区 -> 笮融在真实出牌阶段可用其当【桃】自救，双方各摸 1 张。
    local ind = room:printCard("ziqiao__indulgence", Card.Spade, 6)
    room:moveCardTo(ind, Card.PlayerJudge, fieldOwner, fk.ReasonJustMove, "test")
    lu.assertTrue(Fk.skills["ziqiao__skill_han056_1"]:enabledAtPlay(zerong))
    local zHand, fHand = zerong:getHandcardNum(), fieldOwner:getHandcardNum()
    local turnZ = GameEvent.Turn:create(TurnData:new(zerong, "game_rule", { Player.Play }))
    FkTest.setNextReplies(zerong, { replyActive("ziqiao__skill_han056_1", { ind.id }, {}), "" })
    turnZ:exec()
    lu.assertEquals(zerong.hp, 3)
    lu.assertEquals(zerong:getHandcardNum(), zHand + 1)
    lu.assertEquals(fieldOwner:getHandcardNum(), fHand + 1)
  end)
end

function Testziqiao_sp_batch06:testQun089LvlingqiJiwuAndXiaoji()
  local room = FkTest.room
  local llq, ally, t1, t2, t3, bystander = table.unpack(room.players, 1, 6)

  inRoom(function()
    killSeatsFrom(room, 7)
    skill_test.installDualGenerals(room, llq, { main = "ziqiao_heg__qun089", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, ally, { main = "ziqiao_test__qun_1", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, t1, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, t2, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    skill_test.installDualGenerals(room, t3, { main = "ziqiao_test__wu_1", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    skill_test.installDualGenerals(room, bystander, { main = "ziqiao_test__han_1", deputy = "ziqiao_test__han_2", kingdom = "han" })
    for _, p in ipairs({ llq, ally, t1, t2, t3, bystander }) do clearCards(p) end
    room.current = llq
    llq.phase = Player.Play
  end)

  -- 1. 〖虓姬〗：同势力共 2 人 -> 攻击范围 = 1 + 2 = 3；对距离 3 的 t2 可用【杀】，但距离仍为 3 不能正常用【顺手牵羊】。
  inRoom(function()
    lu.assertEquals(llq:getAttackRange(), 3)
    lu.assertEquals(llq:distanceTo(t2), 3)
    lu.assertTrue(llq:inMyAttackRange(t2))
    give(t2, "ziqiao__slash", Card.Spade, 5)
    local snatch = Fk:cloneCard("ziqiao__snatch")
    lu.assertFalse(not not snatch.skill:targetFilter(llq, t2, {}, {}, snatch))
  end)

  -- 2. 〖戟舞〗：原指 t1，追加 t2、t3；t1 请援，t2 打出【闪】视为 t1 使用；t2 自己结算时无闪受伤；非目标 bystander 不会被问。
  inRoom(function()
    local slash = give(llq, "ziqiao__slash", Card.Spade, 7)
    local t2Jink = give(t2, "ziqiao__jink", Card.Heart, 2)
    local byJink = give(bystander, "ziqiao__jink", Card.Diamond, 3)
    local t1Hp, t2Hp, t3Hp = t1.hp, t2.hp, t3.hp

    FkTest.setNextReplies(llq, { pickPlayers({ t2.id, t3.id }) })
    -- t1 确认发动请援 -> t2 打出 t2Jink（t1 免伤）；
    -- 轮到 t2 结算 -> t2 拒绝请援并无闪受伤；
    -- 轮到 t3 结算 -> t3 拒绝请援并无闪受伤。
    FkTest.setNextReplies(t1, { "1" })
    FkTest.setNextReplies(t2, { { card = t2Jink.id, targets = {} }, "", "" })
    FkTest.setNextReplies(t3, { "", "" })

    room:useCard { from = llq, tos = { t1 }, card = slash }
    lu.assertEquals(t1.hp, t1Hp)
    lu.assertEquals(t2.hp, t2Hp - 1)
    lu.assertEquals(t3.hp, t3Hp - 1)
    lu.assertEquals(room:getCardArea(t2Jink.id), Card.DiscardPile)
    lu.assertTrue(table.contains(bystander:getCardIds("h"), byJink.id))
  end)

  -- 3. 未追加目标时不能调用请援。
  inRoom(function()
    local slash = give(llq, "ziqiao__slash", Card.Club, 8)
    local t1Hp = t1.hp
    -- llq 取消追加目标 -> t1 仅走正常出闪询问（1 次 ""），若触发请援则不会扣血或消耗额外回复。
    FkTest.setNextReplies(llq, { "" })
    FkTest.setNextReplies(t1, { "" })
    room:useCard { from = llq, tos = { t1 }, card = slash }
    lu.assertEquals(t1.hp, t1Hp - 1)
  end)
end

function Testziqiao_sp_batch06:testJin033SimazhouBifengAndSuwang()
  local room = FkTest.room
  local attacker, simazhou, otherTarget, unpicked = table.unpack(room.players, 1, 4)

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, attacker, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, simazhou, { main = "ziqiao_heg__jin033", deputy = "ziqiao_test__jin_2", kingdom = "jin" })
    skill_test.installDualGenerals(room, otherTarget, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    skill_test.installDualGenerals(room, unpicked, { main = "ziqiao_test__wu_1", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    for _, p in ipairs({ attacker, simazhou, otherTarget, unpicked }) do clearCards(p) end
    -- 给 attacker 装麒麟弓(攻击范围5)确保所有其他角色都是【杀】的合法目标。
    equip(attacker, "ziqiao__kylin_bow", Card.Heart, 5)
    room.current = attacker
  end)

  -- 1. 〖避锋〗：多目标【杀】指司马伷、乙，另有未指定合法目标丙；司马伷发动无效，乙出【闪】响应 -> 司马伷摸 2 张。
  inRoom(function()
    local slash = give(attacker, "ziqiao__slash", Card.Spade, 7)
    local jink = give(otherTarget, "ziqiao__jink", Card.Heart, 2)
    local handBefore, hpBefore = simazhou:getHandcardNum(), simazhou.hp

    FkTest.setNextReplies(simazhou, { "1" })
    FkTest.setNextReplies(otherTarget, { { card = jink.id, targets = {} } })

    room:useCard { from = attacker, tos = { simazhou, otherTarget }, card = slash }
    lu.assertEquals(simazhou.hp, hpBefore)
    lu.assertEquals(simazhou:getHandcardNum(), handBefore + 2)
  end)

  -- 2. 〖避锋〗无人响应 -> 司马伷失去 1 点体力；但本回合未受伤，甲回合结束时〖宿望〗仍摸 1 张！
  inRoom(function()
    local slash = give(attacker, "ziqiao__slash", Card.Club, 8)
    local handBefore, hpBefore = simazhou:getHandcardNum(), simazhou.hp

    FkTest.setNextReplies(simazhou, { "1" })
    FkTest.setNextReplies(otherTarget, { "" })

    room:useCard { from = attacker, tos = { simazhou, otherTarget }, card = slash }
    lu.assertEquals(simazhou.hp, hpBefore - 1)
    lu.assertEquals(simazhou:getHandcardNum(), handBefore)

    -- 触发甲的回合结束 -> 司马伷因〖宿望〗摸 1 张。
    room.logic:trigger(fk.TurnEnd, attacker, TurnData:new(attacker, {}))
    lu.assertEquals(simazhou:getHandcardNum(), handBefore + 1)
  end)

  -- 3. 若本回合随后受到过伤害，回合结束时〖宿望〗不摸牌。
  inRoom(function()
    room:damage { from = attacker, to = simazhou, damage = 1, skillName = "test" }
    local handBefore = simazhou:getHandcardNum()
    room.logic:trigger(fk.TurnEnd, attacker, TurnData:new(attacker, {}))
    lu.assertEquals(simazhou:getHandcardNum(), handBefore)
  end)

  -- 4. 普通【南蛮入侵】已包含全部合法目标时，不能发动〖避锋〗。
  inRoom(function()
    local savage = give(attacker, "ziqiao__savage_assault", Card.Spade, 13)
    local hpBefore = simazhou.hp
    -- 如果错误弹出〖避锋〗询问，"1" 会令其无效不掉血；未触发则直接走【南蛮】出杀询问（"" 掉 1 血）。
    FkTest.setNextReplies(simazhou, { "" })
    FkTest.setNextReplies(otherTarget, { "" })
    FkTest.setNextReplies(unpicked, { "" })
    room:useCard { from = attacker, tos = { simazhou, otherTarget, unpicked }, card = savage }
    lu.assertEquals(simazhou.hp, hpBefore - 1)
  end)
end

function Testziqiao_sp_batch06:testQun174ZhangyanQingjie()
  local room = FkTest.room
  local zhangyan, target, other = table.unpack(room.players, 1, 3)

  inRoom(function()
    killSeatsFrom(room, 4)
    skill_test.installDualGenerals(room, zhangyan, { main = "ziqiao_heg__qun174", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, target, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, other, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    room.current = zhangyan
    zhangyan.phase = Player.Play
  end)

  -- 验证四种弃牌组合：1. 双方都弃  2. 仅甲弃  3. 仅张燕弃  4. 双方都不弃
  local cases = {
    { targetDiscards = true, selfDiscards = true },
    { targetDiscards = true, selfDiscards = false },
    { targetDiscards = false, selfDiscards = true },
    { targetDiscards = false, selfDiscards = false },
  }
  for idx, c in ipairs(cases) do
    inRoom(function()
      target.hp = 4
      zhangyan.hp = 4
      for _, p in ipairs({ zhangyan, target, other }) do clearCards(p) end
      room:setPlayerMark(zhangyan, SP.QINGJIE_TARGET, 0)
      local z1 = give(zhangyan, "ziqiao__slash", Card.Spade, 2)
      local z2 = give(zhangyan, "ziqiao__duel", Card.Club, 3)
      local t1 = give(target, "ziqiao__jink", Card.Heart, 4)
      local t2 = give(target, "ziqiao__jink", Card.Diamond, 5)
      local t3 = give(target, "ziqiao__jink", Card.Heart, 6)
      local t4 = equip(target, "ziqiao__eight_diagram", Card.Spade, 2)
      lu.assertNotNil(z2); lu.assertNotNil(t2); lu.assertNotNil(t3); lu.assertNotNil(t4)

      FkTest.setNextReplies(zhangyan, {
        pickPlayers({ target.id }),
        c.selfDiscards and { card = { skill = "discard_skill", subcards = { z1.id } }, targets = {} } or "",
      })
      FkTest.setNextReplies(target, {
        c.targetDiscards and { card = { skill = "discard_skill", subcards = { t1.id } }, targets = {} } or "",
      })
      room.logic:trigger(fk.EventPhaseStart, zhangyan, PhaseData:new { who = zhangyan, phase = Player.Play })
      lu.assertTrue(table.contains(zhangyan:getTableMark(SP.QINGJIE_TARGET), target.id), "case " .. idx)

      -- 单目标用牌指定 target（牌数张燕 < target）-> 获得 target 1 张牌。
      local beforeTotal = #target:getCardIds("he")
      local duel = give(zhangyan, "ziqiao__duel", Card.Spade, 9)
      local pickId = target:getCardIds("he")[1]
      FkTest.setNextReplies(zhangyan, { pickId })
      FkTest.setNextReplies(target, { "" })
      room:useCard { from = zhangyan, tos = { target }, card = duel }
      lu.assertEquals(#target:getCardIds("he"), beforeTotal - 1, "case " .. idx)
    end)
  end

  -- 同阶段再次单目标指定仍少则再取一张；牌数相等不取；多目标指定甲乙不取。
  inRoom(function()
    target.hp = 6
    zhangyan.hp = 6
    for _, p in ipairs({ zhangyan, target, other }) do clearCards(p) end
    room:setPlayerMark(zhangyan, SP.QINGJIE_TARGET, { target.id })
    give(target, "ziqiao__jink", Card.Heart, 2)
    give(target, "ziqiao__jink", Card.Heart, 3)
    give(target, "ziqiao__jink", Card.Heart, 4)
    give(target, "ziqiao__jink", Card.Heart, 5)
    local d1 = give(zhangyan, "ziqiao__duel", Card.Spade, 7)
    local d2 = give(zhangyan, "ziqiao__duel", Card.Club, 8)

    -- 第 1 次单目标（使用时张燕余 1 牌 < target 4 牌）-> 取 1 张（变 2 vs 3）。
    FkTest.setNextReplies(zhangyan, { target:getCardIds("h")[1] })
    FkTest.setNextReplies(target, { "" })
    room:useCard { from = zhangyan, tos = { target }, card = d1 }
    lu.assertEquals(#target:getCardIds("he"), 3)

    -- 第 2 次单目标（使用时张燕余 1 牌 < target 3 牌）-> 再取 1 张（变 2 vs 2）。
    FkTest.setNextReplies(zhangyan, { target:getCardIds("h")[1] })
    FkTest.setNextReplies(target, { "" })
    room:useCard { from = zhangyan, tos = { target }, card = d2 }
    lu.assertEquals(#target:getCardIds("he"), 2)

    -- 第 3 次单目标（张燕先拿 1 张再出 1 张，出牌后张燕余 2 牌 == target 2 牌）-> 不取牌！
    local d3 = give(zhangyan, "ziqiao__duel", Card.Diamond, 9)
    FkTest.setNextReplies(target, { "" })
    room:useCard { from = zhangyan, tos = { target }, card = d3 }
    lu.assertEquals(#target:getCardIds("he"), 2)

    -- 多目标同时指定 target 和 other（即便张燕牌数少于 target）-> 不取牌！
    clearCards(zhangyan)
    local slashMulti = give(zhangyan, "ziqiao__slash", Card.Spade, 10)
    FkTest.setNextReplies(target, { "" })
    FkTest.setNextReplies(other, { "" })
    room:useCard { from = zhangyan, tos = { target, other }, card = slashMulti }
    lu.assertEquals(#target:getCardIds("he"), 2)
  end)
end

function Testziqiao_sp_batch06:testWu054ZhangwenHeyiAndSongzhang()
  local room = FkTest.room
  local zhangwen, weiOther, unknownOther = table.unpack(room.players, 1, 3)

  inRoom(function()
    killSeatsFrom(room, 4)
    -- 张温 + 孙权（〖制衡〗：出牌阶段限一次）。
    skill_test.installDualGenerals(room, zhangwen, { main = "ziqiao_heg__wu054", deputy = "ziqiao_heg__wu001", kingdom = "wu" })
    skill_test.installDualGenerals(room, weiOther, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, unknownOther, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    unknownOther.kingdom = "unknown"
    unknownOther.general = "anjiang"
    unknownOther.deputyGeneral = "anjiang"
    for _, p in ipairs({ zhangwen, weiOther, unknownOther }) do clearCards(p) end
    room.current = zhangwen
    zhangwen.phase = Player.Play
  end)

  -- 1. 〖颂章〗：牌面「合纵」显示（红桃有、黑桃无；交给无技能的甲后不再显示）+ 异势力多摸一张 + 全暗不摸。
  local heartCard, spadeCard
  inRoom(function()
    heartCard = give(zhangwen, "ziqiao__slash", Card.Heart, 5)
    spadeCard = give(zhangwen, "ziqiao__slash", Card.Spade, 6)
  end)

  local function hasAllianceDisplay(viewerSeat, cardId)
    local found = false
    client_room.run(room, function(players)
      local client = ZiqiaoClient:new(ClientInstance.client)
      client.players = players
      local savedSelf = Self
      Self = players[viewerSeat]
      local ok, marks = pcall(function() return client:cardDisplayMarks(cardId) end)
      Self = savedSelf
      assert(ok, marks)
      for _, m in ipairs(marks) do
        if m.k == Cards.ALLIANCE_PUBLIC then found = true end
      end
    end)
    return found
  end

  lu.assertTrue(hasAllianceDisplay(zhangwen.seat, heartCard.id))
  lu.assertFalse(hasAllianceDisplay(zhangwen.seat, spadeCard.id))

  -- 向已确定异势力 weiOther 合纵该无原生合纵标记的红桃牌 -> 摸 1 + 1 = 2 张。
  inRoom(function()
    local handBefore = zhangwen:getHandcardNum()
    room:handleUseCardReply(zhangwen, FkTest.ReplyUseSkill("ziqiao__alliance", { weiOther }, { heartCard.id }), nil)
    lu.assertTrue(table.contains(weiOther:getCardIds("h"), heartCard.id))
    lu.assertEquals(zhangwen:getHandcardNum(), handBefore - 1 + 2)
  end)

  -- 交给没有〖颂章〗的 weiOther 后，weiOther 查看该红桃牌不再显示「合纵」。
  lu.assertFalse(hasAllianceDisplay(weiOther.seat, heartCard.id))

  -- 新阶段测试向全暗 unknownOther 合纵红桃牌 -> 乙收牌，张温不摸牌（0 张）。
  inRoom(function()
    zhangwen:setSkillUseHistory("ziqiao__alliance", 0, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("#ziqiao__alliance_main_skill", 0, Player.HistoryPhase)
    clearCards(zhangwen)
    local red2 = give(zhangwen, "ziqiao__jink", Card.Diamond, 9)
    room:handleUseCardReply(zhangwen, FkTest.ReplyUseSkill("ziqiao__alliance", { unknownOther }, { red2.id }), nil)
    lu.assertTrue(table.contains(unknownOther:getCardIds("h"), red2.id))
    lu.assertEquals(zhangwen:getHandcardNum(), 0)
  end)

  -- 2. 〖合异〗方向 A：本阶段已用〖制衡〗、合纵未用 -> 借合纵次数重用〖制衡〗（取消保留合纵；确认消耗合纵）。
  inRoom(function()
    zhangwen:setSkillUseHistory("ziqiao__alliance", 0, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("#ziqiao__alliance_main_skill", 0, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("ziqiao__skill_wu001_1", 0, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("#ziqiao__skill_wu001_1_main_skill", 0, Player.HistoryPhase)
    clearCards(zhangwen)
    local c1 = give(zhangwen, "ziqiao__slash", Card.Spade, 3)
    local c2 = give(zhangwen, "ziqiao__slash", Card.Club, 4)

    -- 先正常发动一次〖制衡〗弃 c1。
    room:handleUseCardReply(zhangwen, FkTest.ReplyUseSkill("ziqiao__skill_wu001_1", {}, { c1.id }), nil)
    lu.assertEquals(zhangwen:usedEffectTimes("ziqiao__skill_wu001_1", Player.HistoryPhase), 1)
    lu.assertEquals(zhangwen:usedSkillTimes("ziqiao__alliance", Player.HistoryPhase), 0)

    -- 借合纵次数重用〖制衡〗但在选牌阶段取消 -> 牌仍在原处，合纵仍未消耗！
    local handSnapshot = table.simpleClone(zhangwen:getCardIds("h"))
    FkTest.setNextReplies(zhangwen, { { "ziqiao__skill_wu001_1" }, "" })
    room:handleUseCardReply(zhangwen, FkTest.ReplyUseSkill("ziqiao__skill_wu054_1", {}, {}), nil)
    lu.assertEquals(zhangwen:getCardIds("h"), handSnapshot)
    lu.assertEquals(zhangwen:usedSkillTimes("ziqiao__alliance", Player.HistoryPhase), 0)

    -- 再次通过〖合异〗选〖制衡〗并确认弃 1 张牌 -> 成功制衡，且合纵次数被消耗！
    local toDiscard = zhangwen:getCardIds("h")[1]
    FkTest.setNextReplies(zhangwen, {
      { "ziqiao__skill_wu001_1" },
      replyActive("ziqiao__skill_wu001_1", { toDiscard }, {}),
    })
    room:handleUseCardReply(zhangwen, FkTest.ReplyUseSkill("ziqiao__skill_wu054_1", {}, {}), nil)
    lu.assertFalse(table.contains(zhangwen:getCardIds("h"), toDiscard))
    lu.assertEquals(zhangwen:usedSkillTimes("ziqiao__alliance", Player.HistoryPhase), 1)
    lu.assertFalse(Fk.skills["ziqiao__alliance"]:canUse(zhangwen))
    lu.assertFalse(Fk.skills["ziqiao__skill_wu054_1"]:canUse(zhangwen))
    lu.assertNotNil(c2)
  end)

  -- 3. 〖合异〗方向 B：本阶段已合纵、〖制衡〗未用 -> 借〖制衡〗次数再合纵（取消保留制衡；确认消耗制衡）。
  inRoom(function()
    zhangwen:setSkillUseHistory("ziqiao__alliance", 1, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("#ziqiao__alliance_main_skill", 1, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("ziqiao__skill_wu001_1", 0, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("#ziqiao__skill_wu001_1_main_skill", 0, Player.HistoryPhase)
    clearCards(zhangwen)
    local redA = give(zhangwen, "ziqiao__jink", Card.Heart, 10)

    -- 选合纵 -> 选消耗〖制衡〗 -> 在合纵选牌处取消 -> 牌仍在手，〖制衡〗仍未用！
    FkTest.setNextReplies(zhangwen, { { "ziqiao__alliance" }, { "ziqiao__skill_wu001_1" }, "" })
    room:handleUseCardReply(zhangwen, FkTest.ReplyUseSkill("ziqiao__skill_wu054_1", {}, {}), nil)
    lu.assertTrue(table.contains(zhangwen:getCardIds("h"), redA.id))
    lu.assertEquals(zhangwen:usedEffectTimes("ziqiao__skill_wu001_1", Player.HistoryPhase), 0)

    -- 再次确认借〖制衡〗合纵给 weiOther -> 合纵执行并摸 2 张，〖制衡〗次数被消耗！
    FkTest.setNextReplies(zhangwen, {
      { "ziqiao__alliance" },
      { "ziqiao__skill_wu001_1" },
      replyActive("ziqiao__alliance", { redA.id }, { weiOther.id }),
    })
    room:handleUseCardReply(zhangwen, FkTest.ReplyUseSkill("ziqiao__skill_wu054_1", {}, {}), nil)
    lu.assertTrue(table.contains(weiOther:getCardIds("h"), redA.id))
    lu.assertEquals(zhangwen:getHandcardNum(), 2)
    lu.assertEquals(zhangwen:usedEffectTimes("ziqiao__skill_wu001_1", Player.HistoryPhase), 1)
    lu.assertFalse(Fk.skills["ziqiao__skill_wu001_1"]:canUse(zhangwen))
  end)

  -- 4. 禁止跨非合纵技能直接互借 + 排除条件（悯泽改限两次、奋钺限X次且X恰为1）。
  inRoom(function()
    room:handleAddLoseSkills(zhangwen, "ziqiao__skill_han016b_1", nil, false, true)
    -- 合纵已用、制衡已用、悯泽未用，手里仅黑色牌（不能合纵） -> 无法直接借悯泽次数重用制衡！
    clearCards(zhangwen)
    give(zhangwen, "ziqiao__slash", Card.Spade, 2)
    zhangwen:setSkillUseHistory("ziqiao__alliance", 1, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("#ziqiao__alliance_main_skill", 1, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("ziqiao__skill_wu001_1", 1, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("#ziqiao__skill_wu001_1_main_skill", 1, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("ziqiao__skill_han016b_1", 0, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("#ziqiao__skill_han016b_1_main_skill", 0, Player.HistoryPhase)
    lu.assertFalse(Fk.skills["ziqiao__skill_wu054_1"]:canUse(zhangwen))

    -- 悯泽改成限两次后，即使手里有红牌也不能作为出限一技能被借给合纵。
    give(zhangwen, "ziqiao__jink", Card.Heart, 7)
    lu.assertTrue(Fk.skills["ziqiao__skill_wu054_1"]:canUse(zhangwen))
    room:setPlayerMark(zhangwen, SP.MINZE_TWICE, 1)
    lu.assertFalse(Fk.skills["ziqiao__skill_wu054_1"]:canUse(zhangwen))
    room:setPlayerMark(zhangwen, SP.MINZE_TWICE, 0)
    room:handleAddLoseSkills(zhangwen, "-ziqiao__skill_han016b_1", nil, false, true)

    -- 皇甫嵩〖奋钺〗（出牌阶段限X次）即使场上恰只有 1 个明置势力（X=1），也不计入〖合异〗！
    weiOther.kingdom = "unknown"
    room:handleAddLoseSkills(zhangwen, "ziqiao__skill_han013_1", nil, false, true)
    zhangwen:setSkillUseHistory("ziqiao__skill_han013_1", 0, Player.HistoryPhase)
    zhangwen:setSkillUseHistory("#ziqiao__skill_han013_1_main_skill", 0, Player.HistoryPhase)
    lu.assertFalse(Fk.skills["ziqiao__skill_wu054_1"]:canUse(zhangwen))
    room:handleAddLoseSkills(zhangwen, "-ziqiao__skill_han013_1", nil, false, true)
  end)
end

return { name = "ziqiao_sp_batch06" }

