-- SP 第 07 批定向回归：阵法队列、势力和座次变化（7 将，14 项牌面技能）。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local H = require "packages.hegemony.util"
local ArraySummon = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.array_summon"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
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

local function statusEntry(player, id)
  for _, s in ipairs(SkillStatus.forPlayer(player, true)) do
    if s.id == id then return s end
  end
end

Testziqiao_sp_batch07 = {
  setup = function()
    support.initBlankZiqiaoRoom({ "wei", "wei", "wei", "shu", "shu", "han", "qun", "wu" })
  end,
  tearDown = support.clearRoom,
}

function Testziqiao_sp_batch07:testBatch07MetadataCompanionsGuestsAndArraySummon()
  local expected = {
    { id = "ziqiao_heg__wei085", kingdom = "wei", hp = 4, prefix = "ziqiao_prefix_sp_zongji", guests = { "han", "qun", "shu" } },
    { id = "ziqiao_heg__wei067", kingdom = "wei", hp = 4, prefix = "ziqiao_prefix_sp_zunjiu", guests = {} },
    { id = "ziqiao_heg__qun063", kingdom = "qun", hp = 3, prefix = "ziqiao_prefix_sp_zunjiu", guests = {} },
    { id = "ziqiao_heg__han070", kingdom = "han", hp = 4, prefix = "ziqiao_prefix_sp_zunjiu", guests = {} },
    { id = "ziqiao_heg__wei068", kingdom = "wei", hp = 4, prefix = "ziqiao_prefix_sp_biece", guests = { "wu" } },
    { id = "ziqiao_heg__qun094", kingdom = "qun", hp = 3, prefix = "ziqiao_prefix_sp_biece", guests = { "han", "shu", "wu" } },
    { id = "ziqiao_heg__han050", kingdom = "han", hp = 4, prefix = "ziqiao_prefix_sp_zunjiu", guests = {} },
  }
  for _, e in ipairs(expected) do
    local g = assert(Fk.generals[e.id], "missing general " .. e.id)
    lu.assertEquals(g.kingdom, e.kingdom)
    lu.assertEquals(g.hp, e.hp)
    lu.assertEquals(g.prefix, e.prefix)
    lu.assertEquals(Guest.guestKingdoms(e.id), e.guests)
    for _, skName in ipairs(g:getSkillNameList(true)) do
      lu.assertNotEquals(Fk:translate(":" .. skName), ":" .. skName)
    end
  end
  -- 珠联璧合校验（含不臣篇文钦对毌丘俭的既有双向珠联）。
  lu.assertTrue(Fk.generals.ziqiao_heg__wei067:isCompanionWith(Fk.generals.ziqiao_heg__wei034))
  lu.assertTrue(Fk.generals.ziqiao_heg__wei068:isCompanionWith(Fk.generals.ziqiao_heg__wei037))
  lu.assertTrue(Fk.generals.ziqiao_heg__wei068:isCompanionWith(Fk.generals.ziqiao_heg__weiwu080))
  lu.assertTrue(Fk.generals.ziqiao_heg__qun094:isCompanionWith(Fk.generals.ziqiao_heg__qun024))
  lu.assertTrue(Fk.generals.ziqiao_heg__han050:isCompanionWith(Fk.generals.ziqiao_heg__han013))

  -- 阵法召唤接入校验：田豫〖圆阵〗、郝昭〖冲轭〗、审配〖率然〗均授予阵法召唤技。
  local room = FkTest.room
  local p1, p2 = room.players[1], room.players[2]
  inRoom(function()
    skill_test.installDualGenerals(room, p1, { main = "ziqiao_heg__wei085", deputy = "ziqiao_heg__wei067", kingdom = "wei" })
    room:setPlayerProperty(p2, "kingdom", "unknown")
    ArraySummon.sync(room)
    room:setCurrent(p1)
    p1.phase = Player.Play
    lu.assertTrue(table.contains(ArraySummon.choices(room, p1), "formation"))
  end)
end

function Testziqiao_sp_batch07:testWei085TianyuSaodiAndYuanzhen()
  local room = FkTest.room
  local ty, a, b, c, d, e = room.players[1], room.players[2], room.players[3], room.players[4], room.players[5], room.players[6]
  inRoom(function()
    killSeatsFrom(room, 7)
    skill_test.installDualGenerals(room, ty, { main = "ziqiao_heg__wei085", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    for _, p in ipairs({ ty, a, b, c, d, e }) do clearCards(p) end
    equip(ty, "ziqiao__qinggang_sword")
    equip(ty, "ziqiao__chitu")
    local slash = give(ty, "ziqiao__slash", Card.Spade, 7)
    -- 实战发动扫狄：原本对丙用【杀】，选择顺时针路径上的甲、乙同时成为目标。
    FkTest.setNextReplies(a, { "__cancel" })
    FkTest.setNextReplies(b, { "__cancel" })
    FkTest.setNextReplies(c, { "__cancel" })
    local hpA, hpB, hpC, hpD = a.hp, b.hp, c.hp, d.hp
    skill_test.withSkillRequests(room, "#ziqiao__skill_wei085_1_select", {
      askToUseActiveSkill = function(self, who, params, ask)
        local reply = client_room.confirmSelection(self, who, params, {}, { a, b }, function(handler)
          lu.assertTrue(handler:targetValidity(d.id))
          handler:update("Photo", a.id, "click", { selected = true })
          lu.assertTrue(handler:targetValidity(b.id))
          lu.assertFalse(handler:targetValidity(d.id))
        end)
        FkTest.setNextReplies(who, { reply })
        return ask(self, who, params)
      end,
    }, function()
      room:useCard { from = ty, tos = { c }, card = slash }
    end)
    lu.assertEquals(a.hp, hpA - 1)
    lu.assertEquals(b.hp, hpB - 1)
    lu.assertEquals(c.hp, hpC - 1)
    lu.assertEquals(d.hp, hpD)

    -- 原牌一开始已有 2 个目标时不触发扫狄。
    ty:setSkillUseHistory("ziqiao__skill_wei085_1", 0, Player.HistoryTurn)
    local slash2 = give(ty, "ziqiao__slash", Card.Spade, 8)
    FkTest.setNextReplies(b, { "__cancel" })
    FkTest.setNextReplies(c, { "__cancel" })
    room:useCard { from = ty, tos = { b, c }, card = slash2 }
    lu.assertEquals(ty:usedSkillTimes("ziqiao__skill_wei085_1", Player.HistoryTurn), 0)
  end)

  -- 圆阵：队列甲(seat 1)、乙(seat 2)、田豫(seat 3)，队外丙(seat 4)回合。
  -- 田豫用【闪】后绕回队首甲，甲将装备牌当【杀】对丙使用。
  support.clearRoom()
  support.initBlankZiqiaoRoom({ "wei", "wei", "wei", "shu", "han", "qun", "wu", "jin" })
  room = FkTest.room
  local m1, m2, tianyu, enemy = room.players[1], room.players[2], room.players[3], room.players[4]
  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, m1, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, m2, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, tianyu, { main = "ziqiao_heg__wei085", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, enemy, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    for _, p in ipairs({ m1, m2, tianyu, enemy }) do clearCards(p) end
    room:setCurrent(enemy)
    local eq = give(m1, "ziqiao__spear", Card.Spade, 12)
    local jink = give(tianyu, "ziqiao__jink", Card.Diamond, 2)
    local slash = give(enemy, "ziqiao__slash", Card.Spade, 6)
    local hpEnemy = enemy.hp

    FkTest.setNextReplies(tianyu, { { card = jink.id, targets = {} } })
    FkTest.setNextReplies(m1, { pickHand({ eq.id }) })
    FkTest.setNextReplies(enemy, { "__cancel" })
    room:useCard { from = enemy, tos = { tianyu }, card = slash }
    lu.assertEquals(enemy.hp, hpEnemy - 1)
  end)
end

function Testziqiao_sp_batch07:testHiddenSaodiKeepsDuelSelectorPrivate()
  inRoom(function()
    local room = FkTest.room
    local ty, target = room.players[1], room.players[4]
    skill_test.installDualGenerals(room, ty, { main = "ziqiao_heg__wei085", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    for _, p in ipairs(room.players) do clearCards(p) end
    local duel = give(ty, "ziqiao__duel", Card.Spade, 1)
    local hp = target.hp
    skill_test.cancelHiddenSkill(room, ty, "ziqiao__skill_wei085_1", "#ziqiao__skill_wei085_1_select", function()
      ty.phase = Player.Play
      room:useCard { from = ty, tos = { target }, card = duel }
    end)
    lu.assertEquals(target.hp, hp - 1)
  end)
end

function Testziqiao_sp_batch07:testWei085SaodiClientAddsDuelTargetsOnShortestPath()
  local room = FkTest.room
  local players = room.players
  local ty, first, second, original = players[2], players[4], players[5], players[6]
  local selector = "#ziqiao__skill_wei085_1_select"
  inRoom(function()
    skill_test.installDualGenerals(room, ty, { main = "ziqiao_heg__wei085", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    room:killPlayer { who = players[3] }
    room:setCurrent(ty)
    ty.phase = Player.Play
    for _, p in ipairs(room.alive_players) do clearCards(p) end
    local duel = give(ty, "ziqiao__duel", Card.Spade, 1)
    local hpFirst, hpSecond, hpOriginal, hpLongerPath = first.hp, second.hp, original.hp, players[1].hp
    skill_test.withSkillRequests(room, selector, {
      askToUseActiveSkill = function(self, who, params, ask)
        local reply = client_room.confirmSelection(self, who, params, {}, { first, second }, function(handler)
          local photos = handler.scene:getAllItems("Photo")
          lu.assertTrue(photos[first.id].enabled, "4 号应可追加为【决斗】目标")
          lu.assertTrue(photos[second.id].enabled, "5 号应可追加为【决斗】目标")
          for _, seat in ipairs({ 1, 2, 3, 6, 7, 8 }) do
            lu.assertFalse(handler:targetValidity(players[seat].id))
          end
          lu.assertEquals(Fk.skills[selector]:getMaxTargetNum(handler.player), 2)
        end)
        FkTest.setNextReplies(who, { reply })
        return ask(self, who, params)
      end,
    }, function()
      room:useCard { from = ty, tos = { original }, card = duel }
    end)
    lu.assertEquals(first.hp, hpFirst - 1)
    lu.assertEquals(second.hp, hpSecond - 1)
    lu.assertEquals(original.hp, hpOriginal - 1)
    lu.assertEquals(players[1].hp, hpLongerPath)
  end)
end

function Testziqiao_sp_batch07:testWei067HaozhaoYizhuAndChonge()
  local room = FkTest.room
  local hz, a, b, c = room.players[1], room.players[2], room.players[3], room.players[4]
  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, hz, { main = "ziqiao_heg__wei067", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, a, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    skill_test.installDualGenerals(room, b, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    skill_test.installDualGenerals(room, c, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    for _, p in ipairs({ hz, a, b, c }) do clearCards(p) end
    room:setCurrent(hz)
    hz.phase = Player.Play

    -- 场景 1：甲 2 张、乙 1 张（同势力）。先选甲乙，再选甲 2 张、乙 1 张；选乙时甲的牌仍在原区；
    -- 弃置后只有甲摸 1 并回复 1 点体力。
    a.hp = a.maxHp - 1
    b.hp = b.maxHp - 1
    local a1 = give(a, "ziqiao__slash", Card.Spade, 3)
    local a2 = give(a, "ziqiao__jink", Card.Heart, 4)
    local b1 = give(b, "ziqiao__peach", Card.Diamond, 5)
    local midSeenAStillHasTwo = false
    local origAskChooseCards = room.askToChooseCards
    room.askToChooseCards = function(self, p, params)
      if params and params.target == b then
        midSeenAStillHasTwo = (#a:getCardIds("h") == 2)
      end
      return origAskChooseCards(self, p, params)
    end
    FkTest.setNextReplies(hz, { { a1.id, a2.id }, { b1.id } })
    room:handleUseCardReply(hz, FkTest.ReplyUseSkill("ziqiao__skill_wei067_1", { a, b }, {}), nil)
    room.askToChooseCards = origAskChooseCards

    lu.assertTrue(midSeenAStillHasTwo)
    lu.assertEquals(#a:getCardIds("h"), 1)
    lu.assertEquals(a.hp, a.maxHp)
    lu.assertEquals(#b:getCardIds("h"), 0)
    lu.assertEquals(b.hp, b.maxHp - 1)

    -- 场景 2：甲乙丙各弃 1 张，三人并列最多各摸 1、无人回血。
    hz:setSkillUseHistory("ziqiao__skill_wei067_1", 0, Player.HistoryPhase)
    hz:setSkillUseHistory("#ziqiao__skill_wei067_1_main_skill", 0, Player.HistoryPhase)
    clearCards(a); clearCards(b); clearCards(c)
    a.hp = a.maxHp - 1; b.hp = b.maxHp - 1; c.hp = c.maxHp - 1
    local ca = give(a, "ziqiao__slash", Card.Spade, 2)
    local cb = give(b, "ziqiao__slash", Card.Club, 2)
    local cc = give(c, "ziqiao__slash", Card.Heart, 2)
    FkTest.setNextReplies(hz, { { ca.id }, { cb.id }, { cc.id } })
    room:handleUseCardReply(hz, FkTest.ReplyUseSkill("ziqiao__skill_wei067_1", { a, b, c }, {}), nil)
    lu.assertEquals(#a:getCardIds("h"), 1)
    lu.assertEquals(#b:getCardIds("h"), 1)
    lu.assertEquals(#c:getCardIds("h"), 1)
    lu.assertEquals(a.hp, a.maxHp - 1)
    lu.assertEquals(b.hp, b.maxHp - 1)
    lu.assertEquals(c.hp, c.maxHp - 1)

    -- 场景 3：双暗角色校验（独选 3 牌可，双暗同选不可，合计不足 3 张不可）。
    hz:setSkillUseHistory("ziqiao__skill_wei067_1", 0, Player.HistoryPhase)
    clearCards(a); clearCards(b)
    room:setPlayerProperty(a, "kingdom", "unknown")
    room:setPlayerProperty(b, "kingdom", "unknown")
    give(a, "ziqiao__slash"); give(a, "ziqiao__jink"); give(a, "ziqiao__peach")
    give(b, "ziqiao__slash")
    local sk = Fk.skills["ziqiao__skill_wei067_1"]
    lu.assertTrue(sk:feasible(hz, { a }, {}))
    lu.assertFalse(sk:targetFilter(hz, b, { a }, {}))
    clearCards(a); give(a, "ziqiao__slash")
    room:setPlayerProperty(a, "kingdom", "shu")
    room:setPlayerProperty(b, "kingdom", "shu")
    lu.assertFalse(sk:feasible(hz, { a, b }, {}))
  end)

  -- 冲轭：3 人队列手牌 2/3/4 差值 < 3，全队显示「冲轭」并跳过弃牌阶段；
  -- 变为 2/3/5（差值=3）后标记消失且正常弃牌。
  support.clearRoom()
  support.initBlankZiqiaoRoom({ "wei", "wei", "wei", "shu", "han", "qun", "wu", "jin" })
  room = FkTest.room
  local h1, w2, w3, out = room.players[1], room.players[2], room.players[3], room.players[4]
  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, h1, { main = "ziqiao_heg__wei067", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, w2, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, w3, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, out, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    for _, p in ipairs({ h1, w2, w3, out }) do clearCards(p) end
    for _ = 1, 2 do give(h1, "ziqiao__slash") end
    for _ = 1, 3 do give(w2, "ziqiao__slash") end
    for _ = 1, 4 do give(w3, "ziqiao__slash") end
    local formation, calls = H.getFormationRelation, 0
    H.getFormationRelation = function(...)
      calls = calls + 1
      return formation(...)
    end
    local ok, err = pcall(SP.syncChonge, room)
    H.getFormationRelation = formation
    if not ok then error(err, 0) end
    lu.assertEquals(calls, 1, "全桌同步时每个〖冲轭〗来源只查一次队列")
    lu.assertNotNil(statusEntry(h1, SP.CHONGE_MARK))
    lu.assertNotNil(statusEntry(w2, SP.CHONGE_MARK))
    lu.assertNotNil(statusEntry(w3, SP.CHONGE_MARK))
    lu.assertNil(statusEntry(out, SP.CHONGE_MARK))

    w3.hp = 1
    room:setCurrent(w3)
    GameEvent.Turn:create(TurnData:new(w3, "game_rule", { Player.Discard })):exec()
    lu.assertEquals(#w3:getCardIds("h"), 4)

    give(w3, "ziqiao__slash")
    SP.syncChonge(room)
    lu.assertNil(statusEntry(h1, SP.CHONGE_MARK))
    lu.assertNil(statusEntry(w3, SP.CHONGE_MARK))
    local hIds = w3:getCardIds("h")
    FkTest.setNextReplies(w3, { pickHand({ hIds[1], hIds[2], hIds[3], hIds[4] }) })
    GameEvent.Turn:create(TurnData:new(w3, "game_rule", { Player.Discard })):exec()
    lu.assertEquals(#w3:getCardIds("h"), 1)
  end)
end

function Testziqiao_sp_batch07:testQun063ShenpeiDuceAndShuairan()
  local room = FkTest.room
  local sp, a, b, c = room.players[1], room.players[2], room.players[3], room.players[4]
  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, sp, { main = "ziqiao_heg__qun063", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, a, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, b, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    skill_test.installDualGenerals(room, c, { main = "ziqiao_test__wu_1", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    for _, p in ipairs({ sp, a, b, c }) do clearCards(p) end

    -- 度策：审配 9 赢甲 6 -> 甲先调虎离山移出乙（不能选审配），审配再万箭齐发命中甲和丙但不命中乙。
    local c9 = give(sp, "ziqiao__slash", Card.Spade, 9)
    local c6 = give(a, "ziqiao__slash", Card.Club, 6)
    local hpA, hpB, hpC = a.hp, b.hp, c.hp
    room:setCurrent(sp)
    FkTest.setNextReplies(sp, { pickPlayers({ a.id }), pickHand({ c9.id }) })
    FkTest.setNextReplies(a, { pickHand({ c6.id }), pickPlayers({ b.id }), "__cancel" })
    FkTest.setNextReplies(c, { "__cancel" })
    GameEvent.Turn:create(TurnData:new(sp, "game_rule", { Player.Start })):exec()
    lu.assertEquals(a.hp, hpA - 1)
    lu.assertEquals(b.hp, hpB)
    lu.assertEquals(c.hp, hpC - 1)

    -- 度策平点（7 vs 7）：双方均未赢，各自调虎离山且无人使用万箭齐发。
    clearCards(sp); clearCards(a)
    local s7 = give(sp, "ziqiao__slash", Card.Spade, 7)
    local a7 = give(a, "ziqiao__slash", Card.Heart, 7)
    local hpA2, hpC2 = a.hp, c.hp
    FkTest.setNextReplies(sp, { pickPlayers({ a.id }), pickHand({ s7.id }), pickPlayers({ c.id }) })
    FkTest.setNextReplies(a, { pickHand({ a7.id }), pickPlayers({ b.id }) })
    GameEvent.Turn:create(TurnData:new(sp, "game_rule", { Player.Start })):exec()
    lu.assertEquals(a.hp, hpA2)
    lu.assertEquals(c.hp, hpC2)
  end)

  -- 率然：无队列 -> 2 人（各摸 1）-> 3 人（各摸 1）-> 2 人（各回 1）-> 0 人（无人回复）。
  support.clearRoom()
  support.initBlankZiqiaoRoom({ "qun", "qun", "qun", "wei", "han", "shu", "wu", "jin" })
  room = FkTest.room
  local s1, q2, q3, w4 = room.players[1], room.players[2], room.players[3], room.players[4]
  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, s1, { main = "ziqiao_heg__qun063", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, q2, { main = "ziqiao_test__qun_1", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, q3, { main = "ziqiao_test__qun_1", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, w4, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    -- 率然：无队列 -> 2 人（各摸 1）-> 3 人（各摸 1）-> 2 人（各回 1）-> 0 人（无人回复）。
    room:setPlayerMark(q2, "__heg_general", "ziqiao_test__qun_1")
    room:setPlayerMark(q2, "__heg_deputy", "ziqiao_test__qun_2")
    room:setPlayerMark(q2, "__heg_kingdom", "qun")
    room:setPlayerProperty(q2, "general", "anjiang")
    room:setPlayerProperty(q2, "deputyGeneral", "anjiang")
    room:setPlayerProperty(q2, "kingdom", "unknown")
    room:setPlayerMark(q3, "__heg_general", "ziqiao_test__qun_1")
    room:setPlayerMark(q3, "__heg_deputy", "ziqiao_test__qun_2")
    room:setPlayerMark(q3, "__heg_kingdom", "qun")
    room:setPlayerProperty(q3, "general", "anjiang")
    room:setPlayerProperty(q3, "deputyGeneral", "anjiang")
    room:setPlayerProperty(q3, "kingdom", "unknown")
    for _, p in ipairs({ s1, q2, q3, w4 }) do clearCards(p) end
    room:setPlayerMark(s1, SP.SHUAIRAN_SIZE, 0)

    -- 0 -> 2：相邻暗将 q2 明置为群势力，s1 与 q2 各摸 1 张，队外 w4 不摸。
    q2:revealGeneral(false)
    lu.assertEquals(#s1:getCardIds("h"), 1)
    lu.assertEquals(#q2:getCardIds("h"), 1)
    lu.assertEquals(#w4:getCardIds("h"), 0)

    -- 2 -> 3：相邻暗将 q3 明置为群势力，三人各摸 1 张。
    q3:revealGeneral(false)
    lu.assertEquals(#s1:getCardIds("h"), 2)
    lu.assertEquals(#q2:getCardIds("h"), 2)
    lu.assertEquals(#q3:getCardIds("h"), 1)

    -- 3 -> 2：q3 移出游戏，余 s1 与 q2 仍为队列，各回复 1 点体力。
    s1.hp = s1.maxHp - 1
    q2.hp = q2.maxHp - 1
    room:setCurrent(w4)
    SP.removePlayerThisTurn(room, q3)
    lu.assertEquals(s1.hp, s1.maxHp)
    lu.assertEquals(q2.hp, q2.maxHp)

    -- 2 -> 0：q2 也移出游戏，队列完全消失，s1 受伤但无人回复。
    s1.hp = s1.maxHp - 1
    SP.removePlayerThisTurn(room, q2)
    lu.assertEquals(s1.hp, s1.maxHp - 1)
    lu.assertEquals(s1:getMark(SP.SHUAIRAN_SIZE), 0)
  end)
end

function Testziqiao_sp_batch07:testLiantunFiveSmallPlayersShareOneKingdomCount()
  local room = FkTest.room
  inRoom(function()
    skill_test.installBlankGenerals(room, { "han", "wei", "shu", "wu", "qun", "jin", "jin", "jin" })
    local qm, ally, yuan = room.players[1], room.players[2], room.players[5]
    skill_test.installDualGenerals(room, qm, { main = "ziqiao_heg__han070", deputy = "ziqiao_test__han_2" })
    for _, p in ipairs(room.players) do clearCards(p) end
    SP.syncLiantun(room)
    client_room.run(room, function(players)
      local original, calls = H.getKingdomPlayersNum, 0
      H.getKingdomPlayersNum = function(...)
        calls = calls + 1
        return original(...)
      end
      local ok, range = pcall(function()
        local value = players[2]:getAttackRange()
        lu.assertEquals(calls, 1, "一次攻击范围查询的队列和围攻应共用势力人数")
        calls = 0
        lu.assertStrContains(statusEntry(players[1], "attack_range").description, "连屯 +5")
        lu.assertEquals(calls, 1, "同一头像的手牌上限与攻击范围共用势力人数")
        calls = 0
        local card = Fk:cloneCard("ziqiao__fight_together")
        lu.assertEquals(card.skill:targetTip(players[1], players[2], {players[1]}, {}, card, false, {}), "chained")
        lu.assertEquals(calls, 1, "同一条【勠力同心】提示只统计一次势力人数")
        return value
      end)
      H.getKingdomPlayersNum = original
      if not ok then error(range, 0) end
      lu.assertEquals(range, 6)
      for i = 2, 5 do
        lu.assertStrContains(statusEntry(players[i], "attack_range").description, "连屯 +5")
      end
      lu.assertEquals(players[6]:getAttackRange(), 1)

      -- 客户端收到势力变化后，桥瑁与三号位围攻二号位，同时被八、二号位围攻。
      players[2].kingdom, players[6].kingdom = "jin", "wei"
      lu.assertFalse(H.inFormationRelation(players[1], players[3]))
      lu.assertTrue(H.inSiegeRelation(players[1], players[3], players[2]))
      lu.assertTrue(H.inSiegeRelation(players[8], players[2], players[1]))
      lu.assertEquals(players[3]:getAttackRange(), 5, "两组围攻取并集且不沿用原五人队列")
    end)

    -- 〖伪帝〗使群独大，另外七人跨首尾成队列。实体【玉玺】再令汉独大。
    skill_test.installDualGenerals(room, yuan, { main = "ziqiao_heg__qun021", deputy = "ziqiao_test__qun_2" })
    lu.assertTrue(H.isBigKingdomPlayer(yuan))
    lu.assertEquals(ally:getAttackRange(), 8)
    lu.assertEquals(yuan:getAttackRange(), 1)
    equip(qm, "ziqiao__jade_seal")
    lu.assertTrue(H.isBigKingdomPlayer(qm))
    lu.assertEquals(ally:getAttackRange(), 1)
    lu.assertFalse(H.inFormationRelation(qm, ally))
  end)
end

function Testziqiao_sp_batch07:testHan070QiaomaoPanyiAndLiantun()
  local room = FkTest.room
  local qm, a, c, d, b, e, f = room.players[1], room.players[2], room.players[3], room.players[4], room.players[5], room.players[6], room.players[7]
  inRoom(function()
    killSeatsFrom(room, 8)
    -- 7 人座次：1=桥瑁(汉小), 2=甲(魏小) 成纯 2 人队列；3=丙(群大), 4=丁(群大), 5=乙(蜀小,队列外), 6=戊(晋大), 7=己(晋大)。
    skill_test.installDualGenerals(room, qm, { main = "ziqiao_heg__han070", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, a, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, c, { main = "ziqiao_test__qun_1", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, d, { main = "ziqiao_test__qun_1", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, b, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    skill_test.installDualGenerals(room, e, { main = "ziqiao_test__jin_1", deputy = "ziqiao_test__jin_2", kingdom = "jin" })
    skill_test.installDualGenerals(room, f, { main = "ziqiao_test__jin_1", deputy = "ziqiao_test__jin_2", kingdom = "jin" })
    for _, p in ipairs({ qm, a, c, d, b, e, f }) do clearCards(p) end
    SP.syncLiantun(room)

    -- 跨国小势力阵法队列成立，但普通 H.compareKingdomWith 仍为 false。
    lu.assertTrue(H.inFormationRelation(qm, a))
    lu.assertFalse(H.compareKingdomWith(qm, a))
    lu.assertEquals(qm:getMaxCards(), qm.hp + 2)
    lu.assertEquals(b:getAttackRange(), 1 + 2)
    for _, who in ipairs({qm, a, b}) do
      lu.assertEquals(statusEntry(who, SP.LIANTUN_MARK).description, "小势力角色在阵法中视为同势力。")
      lu.assertStrContains(statusEntry(who, "attack_range").description, "连屯 +2")
    end
    lu.assertNil(statusEntry(c, SP.LIANTUN_MARK))

    -- 甲被移出后，桥瑁左右分别为己(晋大)与丙(群大)，彻底脱离阵法，标记更新为 +1。
    room:setCurrent(c)
    SP.removePlayerThisTurn(room, a)
    SP.syncLiantun(room)
    lu.assertStrContains(statusEntry(qm, "attack_range").description, "连屯 +1")
    lu.assertStrContains(statusEntry(b, "attack_range").description, "连屯 +1")
    lu.assertEquals(b:getAttackRange(), 1 + 1)

    -- 桥瑁变为大势力（群）后，乙失去加成和标记，桥瑁自身仍保留手牌上限加成。
    room:setPlayerProperty(qm, "kingdom", "qun")
    SP.syncLiantun(room)
    lu.assertNil(statusEntry(b, SP.LIANTUN_MARK))
    lu.assertEquals(b:getAttackRange(), 1)
    lu.assertNil(statusEntry(qm, SP.LIANTUN_MARK))
    lu.assertStrContains(statusEntry(qm, "hand_limit").description, "连屯")
  end)

  -- 盼义：依次决定使用【敕令】【勠力同心】【联军盛宴】，被指定 >= 2 次者可各视为用 1 张【杀】。
  support.clearRoom()
  support.initBlankZiqiaoRoom({ "han", "wei", "wei", "shu", "qun", "qun", "wu", "jin" })
  room = FkTest.room
  local q2, w1, w2, s1 = room.players[1], room.players[2], room.players[3], room.players[4]
  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, q2, { main = "ziqiao_heg__han070", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, w1, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, w2, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, s1, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    for _, p in ipairs({ q2, w1, w2, s1 }) do clearCards(p) end
    room:setCurrent(q2)
    q2.phase = Player.Play

    -- 盛宴让使用者摸两张，两个魏势力目标各摸一张。固定摸牌，避免摸到【无懈可击】后提前消费出【杀】的预填回复。
    local feastDraws = {}
    for number = 1, 4 do
      table.insert(feastDraws, room:printCard("ziqiao__slash", Card.Heart, number).id)
    end
    room:moveCards { ids = feastDraws, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }

    local hpQ2 = q2.hp
    FkTest.setNextReplies(q2, {
      pickPlayers({ w1.id }),
      pickPlayers({ w1.id }),
      { "alliance_feast_draw:::1" },
      { "alliance_feast_draw:::1" },
      "__cancel",
    })
    FkTest.setNextReplies(w1, { pickPlayers({ q2.id }) })
    FkTest.setNextReplies(w2, { "__cancel" })
    room:handleUseCardReply(q2, FkTest.ReplyUseSkill("ziqiao__skill_han070_1", {}, {}), nil)
    lu.assertEquals(q2.hp, hpQ2 - 1)
    lu.assertEquals(q2:usedSkillTimes("ziqiao__skill_han070_1", Player.HistoryGame), 1)
  end)
end

function Testziqiao_sp_batch07:testWei068GuanqiujianZhengrongAndHongju()
  local room = FkTest.room
  local gqj, ally, shu1, shu2 = room.players[1], room.players[2], room.players[3], room.players[4]
  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, gqj, { main = "ziqiao_heg__wei068", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, ally, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, shu1, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    skill_test.installDualGenerals(room, shu2, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    for _, p in ipairs({ gqj, ally, shu1, shu2 }) do clearCards(p) end
    room:setCurrent(gqj)

    -- 毌丘俭初始对距离 1 的 shu2 用【杀】，发动鸿举无距离追加 shu1(距离 2)，并自选顺序先 shu1 后 shu2；
    -- shu1 抵消后被移出游戏 -> 轮到 shu2 结算时 shu2 已成蜀方孤军 -> 征荣触发令伤害 +1（受 2 点伤）。
    local slash = give(gqj, "ziqiao__slash", Card.Spade, 7)
    local jink = give(shu1, "ziqiao__jink", Card.Diamond, 3)
    local hpShu2 = shu2.hp

    FkTest.setNextReplies(gqj, {
      "1",
      pickPlayers({ shu1.id }),
      pickPlayers({ shu1.id }),
      "1",
    })
    FkTest.setNextReplies(shu1, { { card = jink.id, targets = {} } })
    FkTest.setNextReplies(shu2, { "__cancel" })
    room:useCard { from = gqj, tos = { shu2 }, card = slash }

    lu.assertTrue(shu1:isRemoved())
    lu.assertEquals(shu2.hp, hpShu2 - 2)

    -- 全场存在未确定势力角色时，征荣不加伤。
    room:setPlayerProperty(ally, "kingdom", "unknown")
    local hpShu2Before = shu2.hp
    room:damage { from = gqj, to = shu2, damage = 1 }
    lu.assertEquals(shu2.hp, hpShu2Before - 1)

    -- 移出当前回合角色或濒死角色时按 FAQ 防止。
    lu.assertFalse(SP.removePlayerThisTurn(room, gqj))
    shu2.hp = 0
    lu.assertFalse(SP.removePlayerThisTurn(room, shu2))
  end)
end

function Testziqiao_sp_batch07:testQun094LiuzhangPiananAndXunren()
  local room = FkTest.room
  local lz, a, b, big1, big2 = room.players[1], room.players[2], room.players[3], room.players[4], room.players[5]
  inRoom(function()
    killSeatsFrom(room, 6)
    skill_test.installDualGenerals(room, lz, { main = "ziqiao_heg__qun094", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    skill_test.installDualGenerals(room, a, { main = "ziqiao_test__han_1", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, b, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    skill_test.installDualGenerals(room, big1, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, big2, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    for _, p in ipairs({ lz, a, b, big1, big2 }) do clearCards(p) end

    -- 偏黯：选甲乙开五谷丰登，甲拿牌、big1 对乙打无懈可击抵消 -> 乙与未选的 big1/big2 移出，甲和刘璋留场。
    local nullif = give(big1, "ziqiao__nullification", Card.Spade, 11)
    room:setCurrent(lz)
    FkTest.setNextReplies(lz, { "1", pickPlayers({ a.id, b.id }), "" })
    FkTest.setNextReplies(big1, { "__cancel", { card = nullif.id, targets = {} } })
    local phaseEvt = GameEvent.Phase:create(PhaseData:new { who = lz, phase = Player.Play, reason = "game_rule" })
    local notices, original = {}, room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      if timing == H.PlayerRemoved then
        table.insert(notices, { target.id, b:isRemoved(), big1:isRemoved(), big2:isRemoved() })
      end
      return original(self, timing, target, data, ...)
    end
    phaseEvt:exec()
    room.logic.trigger = original
    lu.assertEquals(notices, {
      { b.id, true, true, true }, { big1.id, true, true, true }, { big2.id, true, true, true },
    })
    lu.assertFalse(lz:isRemoved())
    lu.assertFalse(a:isRemoved())
    lu.assertTrue(b:isRemoved())
    lu.assertTrue(big1:isRemoved())
    lu.assertTrue(big2:isRemoved())

    -- 清除移出标记，先测徇仁（未进入鏖战，避免桃当杀干扰），再测鏖战模式下的偏黯候选仅含刘璋本人。
    for _, p in ipairs({ b, big1, big2 }) do
      room:setPlayerMark(p, MarkEnum.PlayerRemoved .. "-turn", 0)
      room:setPlayerMark(p, "@@lure_tiger-turn", 0)
    end

    -- 徇仁：回合外（big1 回合）被决斗，刘璋交 2 张牌给甲视为打出【杀】；同回合再被杀不能再发动。
    clearCards(lz); clearCards(a)
    local c1 = give(lz, "ziqiao__peach", Card.Heart, 3)
    local c2 = give(lz, "ziqiao__jink", Card.Diamond, 4)
    give(lz, "ziqiao__peach", Card.Heart, 5)
    give(lz, "ziqiao__peach", Card.Heart, 6)
    local duel = give(big1, "ziqiao__duel", Card.Spade, 1)
    local sl = give(big1, "ziqiao__slash", Card.Club, 7)
    room:setCurrent(big1)
    lz.phase = Player.NotActive

    local hpBig1 = big1.hp
    local hpLz = lz.hp
    FkTest.setNextReplies(lz, {
      FkTest.ReplyUseSkill("ex__choose_skill", { a }, { c1.id, c2.id }),
    })
    FkTest.setNextReplies(big1, { "__cancel" })
    room:useCard { from = big1, tos = { lz }, card = duel }
    lu.assertEquals(#a:getCardIds("h"), 2)
    lu.assertEquals(big1.hp, hpBig1 - 1)
    lu.assertEquals(lz:usedSkillTimes("ziqiao__skill_qun094_2", Player.HistoryTurn), 1)

    -- 同回合再被杀指定，徇仁已限次不再询问，刘璋取消闪受 1 伤。
    FkTest.setNextReplies(lz, { "__cancel" })
    room:useCard { from = big1, tos = { lz }, card = sl }
    lu.assertEquals(lz.hp, hpLz - 1)

    -- 鏖战模式下，偏黯候选列表仅包含刘璋本人。
    BattleRoyal.enter(room)
    local pianan = Fk.skill_skels["ziqiao__skill_qun094_1"]
    local brCandidates = pianan.piananCandidates(room, lz)
    lu.assertEquals(#brCandidates, 1)
    lu.assertEquals(brCandidates[1].id, lz.id)
  end)
end

function Testziqiao_sp_batch07:testHan050FuxieZhuozhiAndZhuangjie()
  local room = FkTest.room
  local fx, a, b, c = room.players[1], room.players[2], room.players[3], room.players[4]
  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, fx, { main = "ziqiao_heg__han050", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, a, { main = "ziqiao_test__wei_1", deputy = "ziqiao_test__wei_2", kingdom = "wei" })
    skill_test.installDualGenerals(room, b, { main = "ziqiao_test__han_1", deputy = "ziqiao_test__han_2", kingdom = "han" })
    skill_test.installDualGenerals(room, c, { main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2", kingdom = "shu" })
    for _, p in ipairs({ fx, a, b, c }) do clearCards(p) end

    -- 灼峙：傅燮与甲各 3 手牌，傅燮弃 1 手后剩 2 手仍对甲造成 1 点伤害；
    -- 甲选结束此阶段和本回合，验证跳过弃牌阶段且回合结束时机正常令移出角色回场。
    local f1 = give(fx, "ziqiao__slash"); give(fx, "ziqiao__jink"); give(fx, "ziqiao__peach")
    give(a, "ziqiao__slash"); give(a, "ziqiao__jink"); give(a, "ziqiao__peach")
    SP.removePlayerThisTurn(room, c)
    lu.assertTrue(c:isRemoved())

    fx.hp = 1
    room:setCurrent(fx)
    local hpA = a.hp
    FkTest.setNextReplies(fx, {
      replyActive("ziqiao__skill_han050_1", { f1.id }, { a.id }),
      "",
    })
    FkTest.setNextReplies(a, { { "ziqiao__skill_han050_1_end" } })
    GameEvent.Turn:create(TurnData:new(fx, "game_rule", { Player.Play, Player.Discard, Player.Finish })):exec()
    lu.assertEquals(a.hp, hpA - 1)
    lu.assertEquals(#fx:getCardIds("h"), 2)
    lu.assertFalse(c:isRemoved())

    -- 壮节：魏甲杀死傅燮同势力汉乙 -> 甲不摸奖励牌，改为弃置 1 张手牌。
    clearCards(a)
    local ah1 = give(a, "ziqiao__slash"); local ah2 = give(a, "ziqiao__jink")
    FkTest.setNextReplies(a, { pickHand({ ah1.id }) })
    room:killPlayer { who = b, killer = a }
    lu.assertEquals(#a:getCardIds("h"), 1)
    lu.assertEquals(a:getCardIds("h")[1], ah2.id)

    -- 壮节：甲零手牌但装备武器时，杀死傅燮本人（同势力），武器保留且不摸奖励牌。
    clearCards(a)
    local w = equip(a, "ziqiao__spear")
    room:killPlayer { who = fx, killer = a }
    lu.assertEquals(#a:getCardIds("h"), 0)
    lu.assertEquals(#a:getCardIds("e"), 1)
    lu.assertEquals(a:getCardIds("e")[1], w.id)
  end)
end

return { name = "ziqiao_sp_batch07" }
