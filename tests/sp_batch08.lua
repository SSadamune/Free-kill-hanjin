-- SP 第 08 批定向回归：夏侯岚、陆郁生、柏灵筠、刘夫人、傅佥、诸葛瞻、全琮（7 将，12 项牌面技能）。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local H = require "packages.hegemony.util"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local PairHp = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local SlashTiming = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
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

Testziqiao_sp_batch08 = {
  setup = function()
    support.initBlankZiqiaoRoom({ "shu", "shu", "wu", "wu", "jin", "qun", "wei", "han" })
  end,
  tearDown = support.clearRoom,
}

function Testziqiao_sp_batch08:testBatch08MetadataCompanionsGuestsAndBadges()
  local expected = {
    { id = "ziqiao_heg__shuxxx", kingdom = "shu", hp = 3, gender = General.Female, prefix = "ziqiao_prefix_sp_baishuo", guests = { "wei" } },
    { id = "ziqiao_heg__wu078", kingdom = "wu", hp = 3, gender = General.Female, prefix = "ziqiao_prefix_sp_zongji", guests = {} },
    { id = "ziqiao_heg__jin058", kingdom = "jin", hp = 3, gender = General.Female, prefix = "ziqiao_prefix_sp_zongji", guests = { "wei" } },
    { id = "ziqiao_heg__qun234", kingdom = "qun", hp = 3, gender = General.Female, prefix = "ziqiao_prefix_sp_zongji", guests = { "wei" } },
    { id = "ziqiao_heg__shu085b", kingdom = "shu", hp = 4, gender = General.Male, prefix = "ziqiao_prefix_sp_zunjiu", guests = {} },
    { id = "ziqiao_heg__shu068", kingdom = "shu", hp = 3, gender = General.Male, prefix = "ziqiao_prefix_sp_zongji", guests = {} },
    { id = "ziqiao_heg__wu035", kingdom = "wu", hp = 4, gender = General.Male, prefix = "ziqiao_prefix_sp_zunjiu", guests = {} },
  }
  for _, e in ipairs(expected) do
    local g = assert(Fk.generals[e.id], "missing general " .. e.id)
    lu.assertEquals(g.kingdom, e.kingdom)
    lu.assertEquals(g.hp, e.hp)
    lu.assertEquals(g.gender, e.gender)
    lu.assertEquals(g.prefix, e.prefix)
    lu.assertEquals(Guest.guestKingdoms(e.id), e.guests)
    for _, skName in ipairs(g:getSkillNameList(true)) do
      lu.assertNotNil(Fk.skills[skName], "missing skill " .. skName)
      lu.assertNotEquals(Fk:translate(skName), skName)
      lu.assertNotEquals(Fk:translate(":" .. skName), ":" .. skName)
    end
  end

  local shuxxx = Fk.generals.ziqiao_heg__shuxxx
  lu.assertTrue(shuxxx:isCompanionWith(Fk.generals.ziqiao_heg__shu039))
  lu.assertTrue(shuxxx:isCompanionWith(Fk.generals.ziqiao_heg__shu042))
  local bly = Fk.generals.ziqiao_heg__jin058
  lu.assertTrue(bly:isCompanionWith(Fk.generals.ziqiao_heg__wei002))
  lu.assertTrue(bly:isCompanionWith(Fk.generals.ziqiao_heg__jin009))
  lu.assertTrue(bly:isCompanionWith(Fk.generals.ziqiao_heg__em_am_wei002_jin009))
  local lf = Fk.generals.ziqiao_heg__qun234
  lu.assertTrue(lf:isCompanionWith(Fk.generals.ziqiao_heg__qun004))
  lu.assertTrue(lf:isCompanionWith(Fk.generals.ziqiao_heg__em_qun004))
  local fq = Fk.generals.ziqiao_heg__shu085b
  lu.assertTrue(fq:isCompanionWith(Fk.generals.ziqiao_heg__shu012))
  lu.assertEquals(Fk:translate("ziqiao_selection_can_jinqi"), "可金契")
end

function Testziqiao_sp_batch08:testShuxxxXiahoulanJinqiAndLanqie()
  inRoom(function()
    local room = FkTest.room
    -- 1. 〖金契〗：开局选将阶段配 3 鱼女性（关银屏）得 8 半格 = 4 上限、0 额外阴阳鱼；配 3 鱼男性（诸葛瞻）得 6 半格 = 3 上限。
    room:setTag("ziqiao_opening_single_fish", nil)
    lu.assertEquals(PairHp.half_hp("ziqiao_heg__shuxxx", "ziqiao_heg__shu039", room), 8)
    lu.assertEquals(PairHp.max_hp("ziqiao_heg__shuxxx", "ziqiao_heg__shu039", room), 4)
    lu.assertEquals(PairHp.half_left("ziqiao_heg__shuxxx", "ziqiao_heg__shu039", room), 0)

    lu.assertEquals(PairHp.half_hp("ziqiao_heg__shuxxx", "ziqiao_heg__shu068", room), 6)
    lu.assertEquals(PairHp.max_hp("ziqiao_heg__shuxxx", "ziqiao_heg__shu068", room), 3)
    lu.assertEquals(PairHp.half_left("ziqiao_heg__shuxxx", "ziqiao_heg__shu068", room), 0)

    -- 选将预览提示：合法女性组合 -> "jinqi" 且 +2 半格（5 鱼）；改配男性 -> nil；无法合法配将的吴女性 -> nil。
    local pairsMap, bonuses = Selection.yingqiPairs(room, {
      "ziqiao_heg__shuxxx",
      "ziqiao_heg__shu039",
      "ziqiao_heg__shu068",
      "ziqiao_heg__wu078",
    })
    lu.assertEquals(pairsMap["ziqiao_heg__shuxxx"]["ziqiao_heg__shu039"], "jinqi")
    lu.assertEquals(bonuses["ziqiao_heg__shuxxx"]["ziqiao_heg__shu039"], 2)
    lu.assertNil(bonuses["ziqiao_heg__shu039"])
    lu.assertNil(pairsMap["ziqiao_heg__shuxxx"]["ziqiao_heg__shu068"])
    lu.assertNil(pairsMap["ziqiao_heg__shuxxx"]["ziqiao_heg__wu078"])

    -- 2. 〖岚切〗：弃置他人牌收牌；他人自行弃牌不收；回合结束合为至多等量目标【杀】；未全中不失效；全中失效并可分牌。
    local xhl, a, b, c = room.players[1], room.players[2], room.players[3], room.players[4]
    skill_test.installDualGenerals(room, xhl, { main = "ziqiao_heg__shuxxx", deputy = "ziqiao_heg__shu039", kingdom = "shu" })
    clearCards(xhl); clearCards(a); clearCards(b); clearCards(c)
    room:setPlayerProperty(a, "hp", 3); room:setPlayerProperty(b, "hp", 3)

    -- 给夏侯岚装武器以便攻击范围覆盖 b（距离 2）
    equip(xhl, "ziqiao__spear", Card.Spade, 12)
    local aCard = give(a, "ziqiao__slash", Card.Spade, 5)
    local bCard = give(b, "ziqiao__slash", Card.Club, 6)
    local d1 = give(xhl, "ziqiao__dismantlement", Card.Spade, 3)

    -- 夏侯岚以过河拆桥弃置甲的牌并收起
    FkTest.setNextReplies(xhl, { aCard.id, "1" })
    room:useCard { from = xhl, tos = { a }, card = d1 }
    lu.assertEquals(#xhl:getPile(SP.LANQIE_PILE), 1)

    -- 乙自行弃牌，夏侯岚不能收
    room:throwCard({ bCard.id }, "test_self_discard", b, b)
    lu.assertEquals(#xhl:getPile(SP.LANQIE_PILE), 1)

    -- 再弃置自己两张牌收齐 3 张“岚切”
    local own1 = give(xhl, "ziqiao__slash", Card.Heart, 7)
    local own2 = give(xhl, "ziqiao__slash", Card.Diamond, 8)
    FkTest.setNextReplies(xhl, { "1" })
    room:throwCard({ own1.id, own2.id }, "test_discard", xhl, xhl)
    lu.assertEquals(#xhl:getPile(SP.LANQIE_PILE), 3)

    -- 回合结束：对甲、乙出 2 目标【杀】，乙出【闪】避开 -> 未全中，不失效、不可分牌
    local bJink = give(b, "ziqiao__jink", Card.Diamond, 2)
    FkTest.setNextReplies(xhl, { pickPlayers({ a.id, b.id }) })
    FkTest.setNextReplies(b, { FkTest.ReplyCard(bJink, {}) })
    room.logic:trigger(fk.TurnEnd, xhl, {})
    lu.assertEquals(#xhl:getPile(SP.LANQIE_PILE), 0)
    lu.assertEquals(a.hp, 2)
    lu.assertEquals(b.hp, 3)
    lu.assertEquals(xhl:getMark(SP.LANQIE_INVALID), 0)

    -- 仍在本轮：继续收一张牌并在下一次回合结束单杀甲命中 -> 全中 -> 失效并把牌交给丙
    local own3 = give(xhl, "ziqiao__slash", Card.Club, 9)
    FkTest.setNextReplies(xhl, { "1" })
    room:throwCard({ own3.id }, "test_discard2", xhl, xhl)
    lu.assertEquals(#xhl:getPile(SP.LANQIE_PILE), 1)

    local cBefore = c:getHandcardNum()
    FkTest.setNextReplies(xhl, {
      pickPlayers({ a.id }),
      replyActive("distribution_select_skill", { own3.id }, { c.id }),
    })
    room.logic:trigger(fk.TurnEnd, xhl, {})
    lu.assertEquals(a.hp, 1)
    lu.assertEquals(xhl:getMark(SP.LANQIE_INVALID), 1)
    lu.assertEquals(c:getHandcardNum(), cBefore + 1)

    -- 本轮已失效：再弃自己手牌不再触发收牌
    local own4 = give(xhl, "ziqiao__slash", Card.Spade, 10)
    room:throwCard({ own4.id }, "test_discard3", xhl, xhl)
    lu.assertEquals(#xhl:getPile(SP.LANQIE_PILE), 0)
  end)
end

function Testziqiao_sp_batch08:testWu078LuyushengRunweiAndShuanghuai()
  inRoom(function()
    local room = FkTest.room
    local lys, ally, enemy = room.players[3], room.players[4], room.players[1]
    skill_test.installDualGenerals(room, lys, { main = "ziqiao_heg__wu078", deputy = "ziqiao_heg__wu035", kingdom = "wu" })
    clearCards(lys); clearCards(ally); clearCards(enemy)

    -- 1. 〖霜怀〗：已有一枚阴阳鱼+一枚珠联璧合且有牌可弃时，按 2026-12-02 裁定须弃 1 牌再得第 2 枚阴阳鱼
    H.addHegMark(lys, "yinyangfish", 1)
    H.addHegMark(lys, "companion", 1)
    local disc1 = give(lys, "ziqiao__slash", Card.Spade, 4)
    FkTest.setNextReplies(lys, { pickHand({ disc1.id }) })
    lys.phase = Player.Finish
    room.logic:trigger(fk.EventPhaseStart, lys, { phase = Player.Finish })
    lu.assertEquals(lys:getMark("@!!yinyangfish"), 2)
    lu.assertEquals(lys:getMark("@!!companion"), 1)

    -- 2. 〖润微〗：准备阶段授权给 ally，ally 显示「润微」徽章，未选中的 enemy 无此标记
    H.removeHegMark(room, lys, "companion", 1) -- 剩 2 枚阴阳鱼
    FkTest.setNextReplies(lys, { pickPlayers({ ally.id }) })
    lys.phase = Player.Start
    room.logic:trigger(fk.EventPhaseStart, lys, { phase = Player.Start })
    lu.assertNotNil(statusEntry(ally, "ziqiao_sp_runwei_owners"))
    lu.assertNil(statusEntry(enemy, "ziqiao_sp_runwei_owners"))
    lu.assertTrue(ally:hasSkill(SP.RUNWEI_SLASH_ATTACHED, true, true))
    lu.assertTrue(ally:hasSkill(SP.RUNWEI_MARK_ATTACHED, true, true))

    -- ally 用陆郁生 1 枚阴阳鱼当【闪】抵消【杀】，陆郁生余 1 枚，ally 不摸阴阳鱼的牌，徽章仍在
    local allyHand0 = ally:getHandcardNum()
    local slash1 = give(enemy, "ziqiao__slash", Card.Spade, 7)
    FkTest.setNextReplies(ally, { replyActive(SP.RUNWEI_SLASH_ATTACHED, {}, {}, "ziqiao__jink") })
    room:useCard { from = enemy, tos = { ally }, card = slash1 }
    lu.assertEquals(lys:getMark("@!!yinyangfish"), 1)
    lu.assertEquals(ally:getHandcardNum(), allyHand0)
    lu.assertNotNil(statusEntry(ally, "ziqiao_sp_runwei_owners"))

    -- 给陆郁生 1 枚先驱测试“仍有其他标记时不摸牌”；随后再花掉最后一枚先驱时陆郁生摸 1 张
    H.addHegMark(lys, "vanguard", 1)
    local lysHand0 = lys:getHandcardNum()
    local duel1 = give(enemy, "ziqiao__duel", Card.Club, 1)
    -- ally 在【决斗】中用润微选消耗阴阳鱼打出【杀】，陆郁生还有先驱 -> 不摸牌
    FkTest.setNextReplies(ally, {
      replyActive(SP.RUNWEI_SLASH_ATTACHED, {}, {}, "ziqiao__slash"),
      { "@!!yinyangfish" },
    })
    room:useCard { from = enemy, tos = { ally }, card = duel1 }
    lu.assertEquals(lys:getMark("@!!yinyangfish"), 0)
    lu.assertEquals(lys:getMark("@!!vanguard"), 1)
    lu.assertEquals(lys:getHandcardNum(), lysHand0)

    -- 再来一张【杀】，ally 花掉陆郁生最后一枚先驱当【闪】 -> 陆郁生失去最后一枚国战标记，陆郁生摸 1 张！
    local slash2 = give(enemy, "ziqiao__slash", Card.Heart, 9)
    FkTest.setNextReplies(ally, { replyActive(SP.RUNWEI_SLASH_ATTACHED, {}, {}, "ziqiao__jink") })
    room:useCard { from = enemy, tos = { ally }, card = slash2 }
    lu.assertEquals(lys:getMark("@!!vanguard"), 0)
    lu.assertEquals(lys:getHandcardNum(), lysHand0 + 1)

    -- 陆郁生下回合开始时，授权与「润微」标记一并结束
    room.logic:trigger(fk.TurnStart, lys, {})
    lu.assertNil(statusEntry(ally, "ziqiao_sp_runwei_owners"))
    lu.assertFalse(ally:hasSkill(SP.RUNWEI_SLASH_ATTACHED, true, true))

    -- 3. 〖霜怀〗无两种标记且无牌可弃时，失去 1 点体力补充珠联璧合
    clearCards(lys)
    local hpBefore = lys.hp
    lys.phase = Player.Finish
    room.logic:trigger(fk.EventPhaseStart, lys, { phase = Player.Finish })
    lu.assertEquals(lys.hp, hpBefore - 1)
    lu.assertEquals(lys:getMark("@!!companion"), 1)
  end)
end

function Testziqiao_sp_batch08:testJin058BailingyunXiaceAndLimeng()
  inRoom(function()
    local room = FkTest.room
    local bly, cur, p1, p2, p3 = room.players[5], room.players[1], room.players[2], room.players[3], room.players[6]
    skill_test.installDualGenerals(room, bly, { main = "ziqiao_heg__jin058", deputy = "ziqiao_heg__jin025", kingdom = "jin" })
    clearCards(bly); clearCards(cur)

    -- 1. 〖黠策〗：当前回合角色还有 1 次出【杀】额度，柏灵筠转 1 张牌为【无懈可击】并扣 1 次额度，之后选保留副将
    room:setCurrent(cur)
    cur.phase = Player.Play
    lu.assertEquals(SlashTiming.remainingUses(cur, Player.HistoryPhase), 1)
    local c1 = give(bly, "ziqiao__slash", Card.Spade, 6)
    local c2 = give(bly, "ziqiao__jink", Card.Diamond, 4)
    local trick1 = give(cur, "ziqiao__foresight", Card.Heart, 7)

    FkTest.setNextReplies(bly, {
      replyActive("ziqiao__skill_jin058_1", { c1.id }, {}),
      "", -- 放弃变更副将
    })
    local curHandBefore = cur:getHandcardNum() - 1
    room:useCard { from = cur, tos = { cur }, card = trick1 }
    lu.assertEquals(cur:getHandcardNum(), curHandBefore) -- 被无懈抵消
    lu.assertEquals(SlashTiming.remainingUses(cur, Player.HistoryPhase), 0)
    local status = table.find(SkillStatus.forPlayer(cur), function(entry) return entry.id == "slash_count" end)
    lu.assertEquals(status.value, "0/0")
    lu.assertEquals(status.valueParts[3].tone, "loss")
    lu.assertEquals(status.tooltipLines, {
      { label = "用杀次数 ", value = "0", tone = "base" },
      { label = "黠策 上限", value = "−1", tone = "loss" },
    })
    room:clearHistory(Player.HistoryPhase)
    lu.assertEquals({ SlashTiming.remainingUses(cur, Player.HistoryPhase) }, { 0, 0, 0 })
    lu.assertEquals(table.find(SkillStatus.forPlayer(cur), function(entry) return entry.id == "slash_count" end), status)

    -- 同回合再出锦囊时，因 cur 已无剩余【杀】次数，〖黠策〗不可再发动
    local trick2 = give(cur, "ziqiao__foresight", Card.Heart, 8)
    local before2 = cur:getHandcardNum() - 1
    room:useCard { from = cur, tos = { cur }, card = trick2 }
    lu.assertEquals(cur:getHandcardNum(), before2 + 2) -- 正常结算摸 2 张
    lu.assertTrue(table.contains(bly:getCardIds("h"), c2.id))

    -- 2. 〖离梦〗选人边界与互伤结算
    -- (a) 君刘备 + 同势力任意蜀将（非点名珠联的诸葛瞻）合法；君刘备 + 魏将不合法
    skill_test.installDualGenerals(room, cur, { main = "ziqiao_heg__em_shu001", deputy = "ziqiao_heg__shu039", kingdom = "shu" })
    skill_test.installDualGenerals(room, p1, { main = "ziqiao_heg__shu068", deputy = "ziqiao_heg__shu085b", kingdom = "shu" })
    skill_test.installDualGenerals(room, p2, { main = "ziqiao_heg__wei067", deputy = "ziqiao_heg__wei085", kingdom = "wei" })
    lu.assertTrue(SP.areLimengPair(room, cur, p1))
    lu.assertFalse(SP.areLimengPair(room, cur, p2))

    -- (b) 客将跨势力上场（夏侯岚客魏 vs 蜀关银屏）虽然将牌珠联但实际异势力 -> 不合法；仅持有珠联标记 -> 不合法
    skill_test.installDualGenerals(room, p2, { main = "ziqiao_heg__shuxxx", deputy = "ziqiao_heg__wei067", kingdom = "wei" })
    skill_test.installDualGenerals(room, p3, { main = "ziqiao_heg__shu039", deputy = "ziqiao_heg__shu068", kingdom = "shu" })
    lu.assertFalse(SP.areLimengPair(room, p2, p3))

    skill_test.installDualGenerals(room, p2, { main = "ziqiao_heg__shu085b", deputy = "ziqiao_heg__shu068", kingdom = "shu" })
    H.addHegMark(p2, "companion", 1)
    H.addHegMark(p3, "companion", 1)
    lu.assertFalse(SP.areLimengPair(room, p2, p3)) -- 傅佥/诸葛瞻 与 关银屏/诸葛瞻 无互珠联

    -- 仅有基本牌也应询问，但不能用它支付或登记发动。
    bly:throwAllCards("he")
    local only = give(bly, "ziqiao__jink", Card.Heart, 2)
    local asked = 0
    bly.phase = Player.Finish
    skill_test.withSkillRequests(room, "#ziqiao__skill_jin058_2_select", {
      askToUseActiveSkill = function()
        asked = asked + 1
        return true, {cards = {only.id}, targets = {cur, p1}}
      end,
    }, function() room.logic:trigger(fk.EventPhaseStart, bly, {phase = Player.Finish}) end)
    lu.assertEquals(asked, 1)
    lu.assertEquals(bly:usedSkillTimes("ziqiao__skill_jin058_2", Player.HistoryGame), 0)
    lu.assertEquals(room:getCardArea(only.id), Card.PlayerHand)

    local limeng = "ziqiao__skill_jin058_2"
    skill_test.cancelHiddenSkill(room, bly, limeng, "#ziqiao__skill_jin058_2_select")
    lu.assertEquals(room:getCardArea(only.id), Card.PlayerHand)

    -- (c) 实际发动〖离梦〗：弃置 1 张装备牌，选君刘备与 p1 依次互造 1 点伤害
    room:setPlayerProperty(cur, "hp", 3)
    room:setPlayerProperty(p1, "hp", 3)
    local eq = give(bly, "ziqiao__blade", Card.Spade, 5)
    FkTest.setNextReplies(bly, {
      replyActive("#ziqiao__skill_jin058_2_select", { eq.id }, { cur.id, p1.id }),
    })
    bly.phase = Player.Finish
    room.logic:trigger(fk.EventPhaseStart, bly, { phase = Player.Finish })
    lu.assertEquals(bly.general, "ziqiao_heg__jin058")
    lu.assertEquals(bly:usedSkillTimes(limeng, Player.HistoryGame), 1)
    lu.assertEquals(room:getCardArea(eq.id), Card.DiscardPile)
    lu.assertEquals(cur.hp, 2)
    lu.assertEquals(p1.hp, 2)
  end)
end

function Testziqiao_sp_batch08:testSlashStatusCombinesCountCapAndUnlimitedSources()
  inRoom(function()
    local room, actor, target = FkTest.room, FkTest.room.players[1], FkTest.room.players[2]
    clearCards(actor)
    clearCards(target)
    room:setCurrent(actor)
    actor.phase = Player.Play
    room:setPlayerMark(actor, SP.XIACE_MINUS_MARK, 2)
    room:setPlayerMark(actor, "ziqiao_wu012_tianyi_win-turn", 1)
    room:setPlayerMark(actor, "ziqiao_wu004_zhaxiang_times-turn", 1)
    local bow = equip(actor, "ziqiao__crossbow")
    local slash = give(actor, "ziqiao__slash")
    FkTest.setNextReplies(target, { "__cancel" })
    room:useCard(room:handleUseCardReply(actor, { card = slash.id, targets = { target.id } }))

    local function status()
      return table.find(SkillStatus.forPlayer(actor), function(entry) return entry.id == "slash_count" end)
    end
    local combined = status()
    lu.assertEquals(combined.value, "1/1")
    lu.assertEquals(combined.valueParts[1].tone, "loss")
    lu.assertNil(combined.valueParts[3].tone)
    lu.assertEquals(combined.tooltipLines, {
      { label = "用杀次数 ", value = "1", tone = "base" },
      { label = "黠策 上限", value = "−2", tone = "loss" },
      { label = "天义 上限", value = "+1", tone = "gain" },
      { label = "诈降 上限", value = "+1", tone = "gain" },
      { label = "诸葛连弩 ", value = "无视次数", tone = "gain" },
    })

    room:moveCardTo(bow.id, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
    local exhausted = status()
    lu.assertEquals(exhausted.value, "1/1")
    lu.assertNotStrContains(exhausted.description, "诸葛连弩")
    lu.assertEquals(SlashTiming.remainingUses(actor, Player.HistoryPhase), 0)
    local hp = target.hp
    FkTest.setNextReplies(target, { "__cancel" })
    room:useCard {
      from = actor, tos = { target }, card = Fk:cloneCard("ziqiao__slash"),
      extra_data = SlashTiming.effectTargetData(),
    }
    lu.assertEquals(target.hp, hp - 1)
    lu.assertEquals(status(), exhausted)
    room:clearHistory(Player.HistoryTurn)
    lu.assertNil(status())
  end)
end

function Testziqiao_sp_batch08:testQun234LiufurenZhuiduAndShigong()
  inRoom(function()
    local room = FkTest.room
    local lf, male, female = room.players[6], room.players[1], room.players[2]
    skill_test.installDualGenerals(room, lf, { main = "ziqiao_heg__qun234", deputy = "ziqiao_heg__qun094", kingdom = "qun" })
    skill_test.installDualGenerals(room, male, { main = "ziqiao_heg__shu068", deputy = "ziqiao_heg__shu085b", kingdom = "shu" })
    skill_test.installDualGenerals(room, female, { main = "ziqiao_heg__shu039", deputy = "ziqiao_heg__shu042", kingdom = "shu" })
    clearCards(lf); clearCards(male); clearCards(female)
    room:setPlayerProperty(male, "hp", 4)
    room:setPlayerProperty(female, "hp", 4)

    -- 1. 〖追妒〗对男性：装备区 2 件 + 手牌 1 坐骑，选弃装备则全弃装备区且保留手牌坐骑、伤害仍为 1
    equip(male, "ziqiao__blade", Card.Spade, 5)
    equip(male, "ziqiao__vine", Card.Club, 2)
    local handHorse = give(male, "ziqiao__chitu", Card.Heart, 5)
    FkTest.setNextReplies(lf, { "1" })
    FkTest.setNextReplies(male, { { "ziqiao_zhuidu_discard" } })
    room:damage { from = lf, to = male, damage = 1, skillName = "test" }
    lu.assertEquals(#male:getCardIds("e"), 0)
    lu.assertTrue(table.contains(male:getCardIds("h"), handHorse.id))
    lu.assertEquals(male.hp, 3)

    -- 2. 新回合对女性：刘夫人额外弃 1 张牌，两项均执行（全弃装备且伤害 1 -> 2）
    lf:setSkillUseHistory("ziqiao__skill_qun234_1", 0, Player.HistoryTurn)
    equip(female, "ziqiao__blade", Card.Spade, 5)
    equip(female, "ziqiao__vine", Card.Club, 2)
    local costCard = give(lf, "ziqiao__slash", Card.Heart, 7)
    FkTest.setNextReplies(lf, { "1", pickHand({ costCard.id }) })
    room:damage { from = lf, to = female, damage = 1, skillName = "test" }
    lu.assertEquals(#female:getCardIds("e"), 0)
    lu.assertEquals(female.hp, 2)

    -- 3. 〖示恭〗：他人回合刘夫人进入濒死，移除副将（刘璋，无标签技为偏黯/徇仁）先回至 1 点，回合人取技能并令刘夫人回满
    room:setCurrent(male)
    room:setPlayerProperty(lf, "maxHp", 3)
    room:setPlayerProperty(lf, "hp", 1)
    FkTest.setNextReplies(lf, { "1" })
    FkTest.setNextReplies(male, { { "ziqiao__skill_qun094_1" } })
    room:damage { from = male, to = lf, damage = 2, skillName = "test" }
    lu.assertTrue(Exchange.isSoldier(Exchange.actualGeneral(lf, true)))
    lu.assertTrue(male:hasSkill("ziqiao__skill_qun094_1", true))
    lu.assertEquals(lf.hp, 3)
  end)
end

function Testziqiao_sp_batch08:testShu085bFuqianJuetu()
  inRoom(function()
    local room = FkTest.room
    local fq, enemy = room.players[1], room.players[3]
    skill_test.installDualGenerals(room, fq, { main = "ziqiao_heg__shu085b", deputy = "ziqiao_heg__shu068", kingdom = "shu" })
    clearCards(fq); clearCards(enemy)
    room:setPlayerProperty(fq, "maxHp", 4)
    room:setPlayerProperty(fq, "hp", 4)
    room:setPlayerProperty(enemy, "hp", 3)
    give(fq, "ziqiao__slash", Card.Spade, 4)

    -- 第 1 次结束阶段：摸至 4 张 + 进入个人鏖战（副将仍在位，不跳档）
    fq.phase = Player.Finish
    room.logic:trigger(fk.EventPhaseStart, fq, { phase = Player.Finish })
    lu.assertEquals(fq:getHandcardNum(), 4)
    lu.assertTrue(BattleRoyal.inBattleRoyal(room, fq))
    lu.assertFalse(Exchange.isSoldier(Exchange.actualGeneral(fq, true)))

    -- 第 2 次结束阶段：已鏖战 -> 摸至 4 张 + 移除副将（不决斗）
    clearCards(fq)
    room.logic:trigger(fk.EventPhaseStart, fq, { phase = Player.Finish })
    lu.assertEquals(fq:getHandcardNum(), 4)
    lu.assertTrue(Exchange.isSoldier(Exchange.actualGeneral(fq, true)))
    lu.assertEquals(enemy.hp, 3)

    -- 第 3 次结束阶段：已移除副将 -> 摸至 4 张 + 视为对 enemy 使用【决斗】
    clearCards(fq); clearCards(enemy)
    FkTest.setNextReplies(fq, { pickPlayers({ enemy.id }) })
    room.logic:trigger(fk.EventPhaseStart, fq, { phase = Player.Finish })
    lu.assertEquals(fq:getHandcardNum(), 4)
    lu.assertEquals(enemy.hp, 2)
  end)
end

function Testziqiao_sp_batch08:testShu068ZhugezhanMengyinAndZuilun()
  inRoom(function()
    local room = FkTest.room
    local zgz, ally, enemy, other = room.players[1], room.players[2], room.players[3], room.players[4]
    skill_test.installDualGenerals(room, zgz, { main = "ziqiao_heg__shu068", deputy = "ziqiao_heg__shu085b", kingdom = "shu" })
    skill_test.installDualGenerals(room, ally, { main = "ziqiao_heg__shu039", deputy = "ziqiao_heg__shu042", kingdom = "shu" })
    clearCards(zgz); clearCards(ally); clearCards(enemy)

    -- 1. 〖蒙荫〗：队友有 7 张手牌，诸葛瞻有 2 张 -> 摸 3 张至 5 张；敌方/自己结束阶段不触发
    for _ = 1, 7 do give(ally, "ziqiao__slash", Card.Spade, 5) end
    give(zgz, "ziqiao__slash", Card.Club, 2)
    give(zgz, "ziqiao__slash", Card.Club, 3)
    FkTest.setNextReplies(zgz, { "1" })
    ally.phase = Player.Finish
    room.logic:trigger(fk.EventPhaseStart, ally, { phase = Player.Finish })
    lu.assertEquals(zgz:getHandcardNum(), 5)

    -- 2. 〖罪论〗：两张牌均只指定同一名目标 enemy -> 去重目标数 = 1 -> 须弃 2 张
    clearCards(zgz); clearCards(enemy)
    local h1 = give(zgz, "ziqiao__jink", Card.Diamond, 2)
    local h2 = give(zgz, "ziqiao__jink", Card.Diamond, 3)
    local h3 = give(zgz, "ziqiao__jink", Card.Diamond, 4)
    local eEq1 = equip(enemy, "ziqiao__blade", Card.Spade, 8)
    local eEq2 = equip(enemy, "ziqiao__vine", Card.Club, 2)
    give(enemy, "ziqiao__slash", Card.Spade, 9)
    local top1 = room:printCard("ziqiao__dismantlement", Card.Spade, 3)
    local top2 = room:printCard("ziqiao__dismantlement", Card.Spade, 4)
    local top3 = room:printCard("ziqiao__jink", Card.Heart, 2) -- 不可主动使用
    room:moveCards({ ids = { top3.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    room:moveCards({ ids = { top2.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    room:moveCards({ ids = { top1.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })

    local viewed
    FkTest.setNextReplies(zgz, {
      "1",                                                        -- 发动罪论
      replyActive("userealcard_skill", { top1.id }, { enemy.id }), -- 使用第 1 张过拆指定 enemy
      eEq1.id,                                                    -- 选拆装备 1
      replyActive("userealcard_skill", { top2.id }, { enemy.id }), -- 使用第 2 张过拆仍指定 enemy
      eEq2.id,                                                    -- 选拆装备 2
      pickHand({ h1.id, h2.id }),                                 -- 去重目标仅 1 名，弃 2 张
    })
    zgz.phase = Player.Draw
    local phaseData = { phase = Player.Draw, phase_end = false }
    skill_test.withSkillRequests(room, "ziqiao__skill_shu068_2", {
      viewCards = function(_, viewer, params)
        viewed = params.cards
      end,
    }, function()
      room.logic:trigger(fk.EventPhaseStart, zgz, phaseData)
    end)
    lu.assertEquals(#(viewed or {}), 3)
    lu.assertFalse(phaseData.phase_end) -- 正常摸牌阶段保留
    lu.assertEquals(zgz:getHandcardNum(), 1)
    lu.assertTrue(table.contains(zgz:getCardIds("h"), h3.id))

    -- 3. 〖罪论〗：使用群体锦囊指定 3+ 名不同目标 -> X <= 0 免弃
    clearCards(zgz); clearCards(ally); clearCards(enemy); clearCards(other)
    local keep = give(zgz, "ziqiao__jink", Card.Club, 7)
    local aoe = room:printCard("ziqiao__archery_attack", Card.Heart, 1)
    local j1 = room:printCard("ziqiao__jink", Card.Diamond, 5)
    local j2 = room:printCard("ziqiao__jink", Card.Diamond, 6)
    room:moveCards({ ids = { j2.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    room:moveCards({ ids = { j1.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    room:moveCards({ ids = { aoe.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })

    FkTest.setNextReplies(zgz, {
      "1",
      replyActive("userealcard_skill", { aoe.id }, {}),
    })
    skill_test.withSkillRequests(room, "ziqiao__skill_shu068_2", {
      viewCards = function() end,
    }, function()
      room.logic:trigger(fk.EventPhaseStart, zgz, { phase = Player.Draw, phase_end = false })
    end)
    lu.assertEquals(zgz:getHandcardNum(), 1)
    lu.assertTrue(table.contains(zgz:getCardIds("h"), keep.id))
  end)
end

function Testziqiao_sp_batch08:testZuilunDrawsBeyondTheThreeViewedCards()
  inRoom(function()
    local room, owner = FkTest.room, FkTest.room.players[1]
    local name = "ziqiao__skill_shu068_2"
    skill_test.installDualGenerals(room, owner, { main = "ziqiao_heg__shu068", deputy = "ziqiao_test__shu_2" })
    clearCards(owner)
    local top = {}
    for _, cardName in ipairs({"ex_nihilo", "ziqiao__jink", "ziqiao__blade", "ziqiao__peach", "ziqiao__slash"}) do
      table.insert(top, room:printCard(cardName, Card.Club, 5).id)
    end
    for i = #top, 1, -1 do
      room:moveCards { ids = {top[i]}, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
    end
    local offered = {}
    local observer, privateMoves = room.players[2], 0
    local notify = observer.doNotify
    function observer:doNotify(command, data)
      if command == "MoveCards" then
        for _, move in ipairs(data[1]) do
          if move.skillName == name and (move.toArea == Card.Processing or move.toArea == Card.DrawPile) then
            privateMoves = privateMoves + 1
            for _, info in ipairs(move.moveInfo) do
              lu.assertFalse(self:cardVisible(info.cardId, move), "旁观席看不到暂存或放回的牌面")
              lu.assertTrue(owner:cardVisible(info.cardId, move))
            end
          end
        end
      end
      return notify(self, command, data)
    end
    FkTest.setNextReplies(owner, {"1"})
    skill_test.withSkillRequests(room, name, {
      viewCards = function(_, who, params)
        lu.assertEquals(who.id, owner.id)
        lu.assertEquals(params.cards, {top[1], top[2], top[3]})
      end,
      askToUseRealCard = function(r, who, params, original)
        local id = params.expand_pile[1]
        table.insert(offered, id)
        if id == top[1] then
          FkTest.setNextReplies(who, {replyActive("userealcard_skill", {id}, {who.id})})
          return original(r, who, params)
        end
        lu.assertItemsEquals(who:getCardIds("h"), {top[4], top[5]})
      end,
    }, function()
      owner.phase = Player.Draw
      room.logic:trigger(fk.EventPhaseStart, owner, {phase=Player.Draw})
    end)
    lu.assertEquals(offered, {top[1], top[3]}, "跳过闪后仍能选择最初的第三张")
    observer.doNotify = notify
    lu.assertEquals(privateMoves, 2)
    lu.assertEquals(room:getNCards(2), {top[2], top[3]}, "未用牌按原序返回牌堆顶")
    lu.assertEquals(room:getCardArea(top[1]), Card.DiscardPile)
  end)
end

function Testziqiao_sp_batch08:testWu035QuancongYangming()
  inRoom(function()
    local room = FkTest.room
    local qc, ally = room.players[3], room.players[4]
    skill_test.installDualGenerals(room, qc, { main = "ziqiao_heg__wu035", deputy = "ziqiao_heg__wu078", kingdom = "wu" })
    skill_test.installDualGenerals(room, ally, { main = "ziqiao_heg__wu037", deputy = "ziqiao_heg__wu054", kingdom = "wu" })
    clearCards(qc); clearCards(ally)
    room:setPlayerProperty(qc, "maxHp", 4); room:setPlayerProperty(qc, "hp", 4)
    room:setPlayerProperty(ally, "maxHp", 4); room:setPlayerProperty(ally, "hp", 4)

    -- 1. 弃牌阶段：全琮摸前 4 张（5 张里转化 1 张后剩 4 张 == 上限 4），摸至 6 张跨过上限 ->
    --    立即结束【以逸待劳】（全琮不弃 2 张，ally 也不再结算）且跳过弃牌阶段！
    local sub = give(qc, "ziqiao__slash", Card.Spade, 2)
    for _ = 1, 4 do give(qc, "ziqiao__slash", Card.Club, 3) end
    local allyBefore = ally:getHandcardNum()
    FkTest.setNextReplies(qc, { pickHand({ sub.id }) })
    room:setCurrent(qc)
    GameEvent.Phase:create(PhaseData:new { who = qc, reason = "game_rule", phase = Player.Discard }):exec()
    lu.assertEquals(qc:getHandcardNum(), 6) -- 摸了 2 张保留，跳过了以逸待劳弃牌与弃牌阶段！
    lu.assertEquals(ally:getHandcardNum(), allyBefore) -- 后一位目标被跳过

    -- 2. 对照：全琮转化后剩 5 张（已超过上限 4），摸至 7 张不算“因此超过” -> 不中断，正常弃 2 张并继续给 ally 结算、且进入通常弃牌！
    clearCards(qc); clearCards(ally)
    local sub2 = give(qc, "ziqiao__slash", Card.Heart, 2)
    for _ = 1, 5 do give(qc, "ziqiao__slash", Card.Heart, 4) end
    -- ally 给 1 张（上限 4），摸至 3 张仍未超上限，正常弃 2 张剩 1 张
    give(ally, "ziqiao__slash", Card.Diamond, 5)
    FkTest.setNextReplies(qc, { pickHand({ sub2.id }) })
    GameEvent.Phase:create(PhaseData:new { who = qc, reason = "game_rule", phase = Player.Discard }):exec()
    lu.assertEquals(qc:getHandcardNum(), 4) -- 7 - 2（以逸待劳）= 5，随后弃牌阶段再弃至上限 4！
    lu.assertEquals(ally:getHandcardNum(), 1) -- ally 正常完成了摸 2 弃 2
  end)
end

return { name = "ziqiao_sp_batch08" }
