-- SP 第 04 批定向回归：应变、助战与用牌限制（8 将，15 项牌面技能）。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
local LtkUI = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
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
  local ids = player:getCardIds("he")
  if #ids > 0 then
    FkTest.room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
  end
end

local function give(player, name, suit, number)
  local card = FkTest.room:printCard(name, suit or Card.Spade, number or 7)
  FkTest.room:obtainCard(player, card, false, fk.ReasonJustMove)
  return card
end

local function statusEntry(player, id)
  for _, item in ipairs(SkillStatus.forPlayer(player, true)) do
    if item.id == id then return item end
  end
  return nil
end

local function killSeatsFrom(room, firstDeadSeat)
  for i = firstDeadSeat, #room.players do
    room:killPlayer { who = room.players[i] }
  end
end

local function useActive(room, player, skillName, tos, cards, interaction, params)
  local targetIds = {}
  for _, t in ipairs(tos or {}) do table.insert(targetIds, t.id) end
  return room:handleUseCardReply(player, {
    card = { skill = skillName, subcards = cards or {} },
    targets = targetIds,
    interaction_data = interaction,
  }, params)
end

Testziqiao_sp_batch04 = {
  tearDown = function()
    Fk.currentResponsePattern = nil
    if FkTest.room then support.clearRoom() end
  end,
}

function Testziqiao_sp_batch04:testBatch04MetadataBadgesAndLinks()
  local codes = { "shu039", "shu042", "jin022a", "jin046", "wei163", "wu052", "wei042", "wei043" }
  for _, code in ipairs(codes) do
    local g = assert(Fk.generals["ziqiao_heg__" .. code], "missing " .. code)
    lu.assertEquals(g.package.name, "ziqiao_sp")
  end
  lu.assertEquals(Fk.generals.ziqiao_heg__shu039.gender, General.Female)
  lu.assertEquals(Fk.generals.ziqiao_heg__shu042.gender, General.Female)
  lu.assertTrue(Fk.generals.ziqiao_heg__shu039:isCompanionWith(Fk.generals.ziqiao_heg__shu042))
  lu.assertTrue(Fk.generals.ziqiao_heg__shu042:isCompanionWith(Fk.generals.ziqiao_heg__em_shu013))
  lu.assertTrue(Fk.generals.ziqiao_heg__shu042:isCompanionWith(Fk.generals.ziqiao_heg__shu013))
  lu.assertTrue(Fk.generals.ziqiao_heg__wei163:isCompanionWith(Fk.generals.ziqiao_heg__em_wei014))
  lu.assertTrue(Fk.generals.ziqiao_heg__wei163:isCompanionWith(Fk.generals.ziqiao_heg__wei014))
  lu.assertTrue(Fk.generals.ziqiao_heg__wei163:isCompanionWith(Fk.generals.ziqiao_heg__weishu079))
  lu.assertTrue(Fk.generals.ziqiao_heg__wu052:isCompanionWith(Fk.generals.ziqiao_heg__wu018))

  -- 尖括号应变标记须转义显示
  lu.assertStrContains(Fk:getDescription("ziqiao__skill_shu039_1"), "&lt;残躯→伤害+1&gt;")
  lu.assertStrContains(Fk:getDescription("ziqiao__skill_shu039_2"), "&lt;残躯&gt;")
  lu.assertStrContains(Fk:getDescription("ziqiao__skill_shu042_1"), "&lt;助战→需先弃置一张基本牌才能响应&gt;")
  lu.assertStrContains(Fk:getDescription("ziqiao__skill_shu042_2"), "&lt;助战&gt;")
  lu.assertStrContains(Fk:getDescription("ziqiao__skill_jin046_1"), "&lt;富甲&gt;")
  lu.assertStrContains(Fk:getDescription("ziqiao__skill_jin046_1"), "&lt;空巢&gt;")

  local room = support.initBlankZiqiaoRoom { "wei", "han", "shu", "jin", "wei", "han", "shu", "jin" }
  inRoom(function()
    -- 禁群留魏时，祢衡（客魏）与杨修动态客将珠联
    room:setBanner("all_kingdoms", { "wei", "han", "shu", "jin" })
    lu.assertTrue(Fk.generals.ziqiao_heg__qun060:isCompanionWith(Fk.generals.ziqiao_heg__wei042),
      "祢衡客将魏时应与杨修珠联")
    -- 禁魏吴留汉时，陈琳（客汉）与张纮（客汉）动态客将珠联
    room:setBanner("all_kingdoms", { "han", "shu", "jin", "qun" })
    lu.assertTrue(Fk.generals.ziqiao_heg__wei043:isCompanionWith(Fk.generals.ziqiao_heg__wu015b),
      "陈琳与张纮客将进入时应形成客将珠联")
  end)
end

function Testziqiao_sp_batch04:testShu039GuanyinpingXuejiAndGongfenRevealLifecycle()
  local room = support.initBlankZiqiaoRoom { "shu", "shu", "wei", "wu", "han", "qun", "jin", "wei" }
  local gyp, ally, enemy, p4 = table.unpack(room.players, 1, 4)
  local XUEJI = "ziqiao__skill_shu039_1"

  inRoom(function()
    killSeatsFrom(room, 5)
    -- 1. 关银屏暗置副将，主将已明置；蜀仅 2 人（关银屏与甲），已损体力总和 3（关 1 + 甲 2），甲当前体力 2
    skill_test.installDualGenerals(room, gyp, {
      main = "ziqiao_test__shu_2", deputy = "ziqiao_heg__shu039", kingdom = "shu", hp = 3,
    })
    gyp.maxHp = 4
    gyp.hp = 3
    gyp:hideGeneral(true)
    ally.maxHp = 4
    ally.hp = 2
    for _, pl in ipairs(room.players) do clearCards(pl) end

    lu.assertNil(statusEntry(gyp, SP.GONGFEN_MARK), "关银屏暗置时无共愤标记")
    lu.assertFalse(Adaptation.conditionSatisfied(room, ally, "canqu"),
      "关银屏暗置时不触发共愤，甲2血不满足残躯")

    -- 甲使用带<残躯→伤害+1>的杀：不因共愤询问关银屏亮将，不触发残躯加伤
    local canquSlash1 = room:printCard("ziqiao__slash", Card.Spade, 7)
    Adaptation.setCardEntries(canquSlash1, { { condition = "canqu", effect = "damage" } })
    room:obtainCard(ally, canquSlash1, false, fk.ReasonJustMove)
    local enemyHp = enemy.hp
    FkTest.setNextReplies(enemy, { "__cancel" })
    room:useCard { from = ally, tos = { enemy }, card = canquSlash1 }
    lu.assertEquals(gyp.deputyGeneral, "anjiang", "残躯检测不得借机明置暗置的关银屏")
    lu.assertEquals(enemy.hp, enemyHp - 1, "未触发残躯只造成1点伤害")

    -- 2. 关银屏于自己出牌阶段空闲点按通则主动明置（reveal_skill& 已挂载），随即显示「共愤」
    lu.assertTrue(gyp:isFakeSkill("reveal_skill&") or gyp:hasSkill("reveal_skill&", true),
      "暗置带锁定技共愤的关银屏应具备主动明置入口")
    gyp:revealGeneral(true)
    lu.assertNotNil(statusEntry(gyp, SP.GONGFEN_MARK), "主动明置后立即显示共愤标记")
    lu.assertEquals(statusEntry(gyp, SP.GONGFEN_MARK).title, "共愤")
    lu.assertTrue(Adaptation.conditionSatisfied(room, ally, "canqu"),
      "明置且已损和3>2时甲2血自动满足残躯")

    -- 甲再用带<残躯→伤害+1>的杀 -> 造成2点伤害；普通无残躯牌不加伤
    local canquSlash2 = room:printCard("ziqiao__slash", Card.Spade, 8)
    Adaptation.setCardEntries(canquSlash2, { { condition = "canqu", effect = "damage" } })
    room:obtainCard(ally, canquSlash2, false, fk.ReasonJustMove)
    enemyHp = enemy.hp
    FkTest.setNextReplies(enemy, { "__cancel" })
    room:useCard { from = ally, tos = { enemy }, card = canquSlash2 }
    lu.assertEquals(enemy.hp, enemyHp - 2, "共愤生效时甲2血触发残躯伤害+1")

    enemy.hp = 4
    local plainSlash = give(ally, "ziqiao__slash", Card.Club, 5)
    enemyHp = enemy.hp
    FkTest.setNextReplies(enemy, { "__cancel" })
    room:useCard { from = ally, tos = { enemy }, card = plainSlash }
    lu.assertEquals(enemy.hp, enemyHp - 1, "无残躯条目的牌不因共愤加伤")

    -- 3. 体力阈值：甲回复1血（已损和变为 2 == 人数 2）-> 清除标记；再失1血 -> 恢复；重新暗置 -> 清除
    room:recover { who = ally, num = 1 }
    lu.assertNil(statusEntry(gyp, SP.GONGFEN_MARK), "已损总和降为2等于人数时清除共愤标记")
    lu.assertFalse(Adaptation.conditionSatisfied(room, ally, "canqu"))

    room:loseHp(ally, 1, "test")
    lu.assertNotNil(statusEntry(gyp, SP.GONGFEN_MARK), "已损总和回到3时重新显示共愤标记")

    gyp:hideGeneral(true)
    lu.assertNil(statusEntry(gyp, SP.GONGFEN_MARK), "重新暗置后清除共愤标记")
    lu.assertFalse(Adaptation.conditionSatisfied(room, ally, "canqu"), "重新暗置后甲恢复按自身体力检测")

    -- 4. 血祭：重新明置关银屏；敌方用红色普通杀指定甲
    gyp:revealGeneral(true)
    local blackCard = give(gyp, "ziqiao__jink", Card.Spade, 2)
    local redSlash1 = give(enemy, "ziqiao__slash", Card.Heart, 6)
    local chainAsked = false
    local dmgType1
    local savedDmg = room.damage
    room.damage = function(self, d)
      dmgType1 = d.damageType
      return savedDmg(self, d)
    end
    local ok, err = pcall(function()
      skill_test.withSkillRequests(room, XUEJI, {
        askToCards = function() return { blackCard.id } end,
        askToChoosePlayers = function() chainAsked = true; return { ally } end,
      }, function()
        FkTest.setNextReplies(ally, { "__cancel" })
        room:useCard { from = enemy, tos = { ally }, card = redSlash1 }
      end)
    end)
    room.damage = savedDmg
    if not ok then error(err, 0) end
    lu.assertEquals(dmgType1, fk.FireDamage, "血祭将红杀改为火杀")
    lu.assertFalse(chainAsked, "重铸黑牌不询问横置")

    -- 重铸红牌且用杀者乙体力为1（残躯）：乙可选横置甲与丙，并对甲造成2点火焰伤害（同时经铁索传导至丙并解除横置）
    enemy.hp = 1
    local redCard = give(gyp, "ziqiao__peach", Card.Diamond, 3)
    local redSlash2 = give(enemy, "ziqiao__slash", Card.Diamond, 9)
    ally.hp = 4
    p4.hp = 4
    p4.chained = false
    ally.chained = false
    skill_test.withSkillRequests(room, XUEJI, {
      askToCards = function() return { redCard.id } end,
      askToChoosePlayers = function() return { ally, p4 } end,
    }, function()
      FkTest.setNextReplies(ally, { "__cancel" })
      room:useCard { from = enemy, tos = { ally }, card = redSlash2 }
    end)
    lu.assertEquals(ally.hp, 2, "乙残躯触发血祭火杀伤害+1，甲受2点直伤")
    lu.assertEquals(p4.hp, 2, "重铸红牌横置甲、丙后火杀传导2点火焰伤害至丙")
  end)
end

function Testziqiao_sp_batch04:testShu042ZhangxingcaiLuezhenAndYishan()
  local room = support.initBlankZiqiaoRoom { "shu", "shu", "wei", "wu", "han", "qun", "jin", "wei" }
  local zxc, ally, victim, p4 = table.unpack(room.players, 1, 4)
  local LUEZHEN, YISHAN = "ziqiao__skill_shu042_1", "ziqiao__skill_shu042_2"

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, zxc, {
      main = "ziqiao_heg__shu042", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 张星彩先用黑色杀 -> 常规出杀计数仍为 0，随后可再用一张通常的杀；
    --    非目标甲弃基本牌助战 -> 翊善各摸 1；目标乙仅有一张【闪】无法既弃基本又出【闪】，受伤
    room.current = zxc
    zxc.phase = Player.Play
    local blkSlash = give(zxc, "ziqiao__slash", Card.Spade, 7)
    local normSlash = give(zxc, "ziqiao__slash", Card.Heart, 8)
    local supBasic = give(ally, "ziqiao__peach", Card.Heart, 3)
    local victimJink = give(victim, "ziqiao__jink", Card.Diamond, 2)

    local zxcHandBefore = zxc:getHandcardNum()
    local allyHandBefore = ally:getHandcardNum()
    local victimHp = victim.hp
    skill_test.withSkillRequests(room, YISHAN, {
      askToSkillInvoke = function() return true end,
    }, function()
      -- 甲助战弃桃；乙拒绝先弃基本牌（或弃了唯一闪后也无闪可出）
      FkTest.setNextReplies(ally, { { card = { skill = "discard_skill", subcards = { supBasic.id } } } })
      FkTest.setNextReplies(p4, { "__cancel" })
      skill_test.withSkillRequests(room, LUEZHEN, {
        askToDiscard = function() return {} end,
      }, function()
        FkTest.setNextReplies(victim, { { card = victimJink.id } })
        room:useCard { from = zxc, tos = { victim }, card = blkSlash }
      end)
    end)
    lu.assertEquals(zxc:usedCardTimes("slash", Player.HistoryPhase), 0, "首张黑杀无视次数不占常规计数")
    lu.assertEquals(victim.hp, victimHp - 1, "助战成功后目标未弃基本牌不能用闪响应")
    lu.assertEquals(zxc:getHandcardNum(), zxcHandBefore - 1 + 1, "翊善触发张星彩摸1张")
    lu.assertEquals(ally:getHandcardNum(), allyHandBefore - 1 + 1, "翊善触发助战者甲摸1张")

    -- 首张黑杀不占次数，仍可再用第二张红杀（走正常出牌阶段回包计次）
    lu.assertTrue(zxc:canUse(normSlash), "首张黑杀不占次数，仍可再使用普通杀")
    FkTest.setNextReplies(victim, { { card = victimJink.id } })
    local normUse = room:handleUseCardReply(zxc, { card = normSlash.id, targets = { victim.id } }, nil)
    room:useCard(normUse)
    lu.assertEquals(zxc:usedCardTimes("slash", Player.HistoryPhase), 1)

    -- 无人助战的黑杀：乙可直接用闪抵消
    local blkSlash2 = give(zxc, "ziqiao__slash", Card.Club, 6)
    local victimJink2 = give(victim, "ziqiao__jink", Card.Heart, 4)
    local victimHp2 = victim.hp
    FkTest.setNextReplies(ally, { "__cancel" })
    FkTest.setNextReplies(p4, { "__cancel" })
    FkTest.setNextReplies(victim, { { card = victimJink2.id } })
    room:useCard { from = zxc, tos = { victim }, card = blkSlash2, extraUse = true }
    lu.assertEquals(victim.hp, victimHp2, "无人助战时目标可照常用闪")

    -- 2. 次数边界：下一回合张星彩先用红杀，再用黑杀照常受次数限制；
    --    队友甲用完次数后也不能先声明黑杀等张星彩助战
    room:clearHistory(Player.HistoryTurn)
    room:clearHistory(Player.HistoryPhase)
    room:setPlayerMark(zxc, SP.ZXC_SLASH_SPENT, 0)
    local redFirst = give(zxc, "ziqiao__slash", Card.Heart, 5)
    local blkSecond = give(zxc, "ziqiao__slash", Card.Spade, 9)
    FkTest.setNextReplies(victim, { "__cancel" })
    room:useCard(room:handleUseCardReply(zxc, { card = redFirst.id, targets = { victim.id } }, nil))
    lu.assertEquals(zxc:usedCardTimes("slash", Player.HistoryPhase), 1)
    lu.assertFalse(zxc:canUse(blkSecond), "先用红杀已占去首张位置，黑杀不能再无视次数")

    room:clearHistory(Player.HistoryTurn)
    room:clearHistory(Player.HistoryPhase)
    room:setPlayerMark(zxc, SP.ZXC_SLASH_SPENT, 0)
    room.current = ally
    ally.phase = Player.Play
    local allyRed = give(ally, "ziqiao__slash", Card.Heart, 10)
    local allyBlk = give(ally, "ziqiao__slash", Card.Spade, 10)
    FkTest.setNextReplies(victim, { "__cancel" })
    room:useCard(room:handleUseCardReply(ally, { card = allyRed.id, targets = { victim.id } }, nil))
    lu.assertFalse(ally:canUse(allyBlk), "队友次数已满即使张星彩未用杀也不能声明黑杀等待助战")

    -- 3. 翊善反向：张星彩为甲的黑杀成功助战 -> 双方各摸 1；退回甲的出杀次数；他人之间助战不触发翊善
    room:clearHistory(Player.HistoryTurn)
    room:clearHistory(Player.HistoryPhase)
    room:setPlayerMark(zxc, SP.ZXC_SLASH_SPENT, 0)
    victim.hp = 4
    local zxcSup = give(zxc, "ziqiao__peach", Card.Diamond, 5)
    local allyBlk2 = give(ally, "ziqiao__slash", Card.Club, 9)
    local zxcH = zxc:getHandcardNum()
    local allyH = ally:getHandcardNum()
    skill_test.withSkillRequests(room, YISHAN, {
      askToSkillInvoke = function() return true end,
    }, function()
      FkTest.setNextReplies(zxc, { { card = { skill = "discard_skill", subcards = { zxcSup.id } } } })
      FkTest.setNextReplies(p4, { "__cancel" })
      FkTest.setNextReplies(victim, { "__cancel" })
      room:useCard(room:handleUseCardReply(ally, { card = allyBlk2.id, targets = { victim.id } }, nil))
    end)
    lu.assertEquals(zxc:getHandcardNum(), zxcH - 1 + 1, "张星彩助战队友后摸1张")
    lu.assertEquals(ally:getHandcardNum(), allyH - 1 + 1, "队友获张星彩助战后摸1张")
    lu.assertEquals(ally:usedCardTimes("slash", Player.HistoryPhase), 0, "张星彩本回合首张助战黑杀退回次数")

    -- 他人（p4）为甲助战，不触发张星彩翊善
    local p4Sup = give(p4, "ziqiao__peach", Card.Heart, 6)
    local allyBlk3 = give(ally, "ziqiao__slash", Card.Spade, 4)
    local yishanAsked = false
    skill_test.withSkillRequests(room, YISHAN, {
      askToSkillInvoke = function() yishanAsked = true; return true end,
    }, function()
      FkTest.setNextReplies(zxc, { "__cancel" })
      FkTest.setNextReplies(p4, { { card = { skill = "discard_skill", subcards = { p4Sup.id } } } })
      FkTest.setNextReplies(victim, { "__cancel" })
      room:useCard { from = ally, tos = { victim }, card = allyBlk3 }
    end)
    lu.assertFalse(yishanAsked, "其他角色之间助战不触发张星彩翊善")
  end)
end

function Testziqiao_sp_batch04:testJin022aHulieMiluanAndHuihua()
  local room = support.initBlankZiqiaoRoom { "jin", "wu", "wu", "jin", "shu", "han", "qun", "wei" }
  local hl, wu1, wu2, jin2, shu1 = table.unpack(room.players, 1, 5)
  local MILUAN, HUIHUA = "ziqiao__skill_jin022a_1", "ziqiao__skill_jin022a_2"

  inRoom(function()
    killSeatsFrom(room, 6)
    skill_test.installDualGenerals(room, hl, {
      main = "ziqiao_heg__jin022a", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 弭乱去重：胡烈与甲并列富甲（各3手，其余1手），均非孤军/空巢/残躯，即便牌带助战也至多追加 1 人
    for i = 1, 3 do give(hl, "ziqiao__jink", Card.Spade, i) end
    for i = 1, 3 do give(wu1, "ziqiao__jink", Card.Club, i) end
    give(wu2, "ziqiao__jink", Card.Heart, 1)
    give(jin2, "ziqiao__jink", Card.Diamond, 1)
    give(shu1, "ziqiao__jink", Card.Spade, 9)

    local duel1 = room:printCard("ziqiao__duel", Card.Spade, 1)
    Adaptation.setCardEntries(duel1, { { condition = "zhuzhan", effect = "damage" } })
    room:obtainCard(hl, duel1, false, fk.ReasonJustMove)
    local offeredMax1
    skill_test.withSkillRequests(room, MILUAN, {
      askToChoosePlayers = function(_, _, params)
        offeredMax1 = params.max_num
        return { wu2 }
      end,
    }, function()
      FkTest.setNextReplies(wu1, { "__cancel" })
      FkTest.setNextReplies(wu2, { "__cancel" })
      FkTest.setNextReplies(jin2, { "__cancel" })
      FkTest.setNextReplies(shu1, { "__cancel" })
      room:useCard { from = hl, tos = { wu1 }, card = duel1 }
    end)
    lu.assertEquals(offeredMax1, 1, "并列富甲只计1种条件，助战不计入X")

    -- 2. 下一回合：胡烈富甲 + 甲残躯（1血）-> 2 种条件，可追加至多 2 人；原牌 2 目标不触发
    room:clearHistory(Player.HistoryTurn)
    wu1.hp = 1
    give(hl, "ziqiao__jink", Card.Heart, 10)
    local wu1Nullif = give(wu1, "ziqiao__nullification", Card.Heart, 11)
    local duel2 = give(hl, "ziqiao__duel", Card.Club, 1)
    local offeredMax2
    skill_test.withSkillRequests(room, MILUAN, {
      askToChoosePlayers = function(_, _, params)
        offeredMax2 = params.max_num
        return { wu2, jin2 }
      end,
    }, function()
      FkTest.setNextReplies(wu1, { { card = wu1Nullif.id } })
      FkTest.setNextReplies(wu2, { "__cancel" })
      FkTest.setNextReplies(jin2, { "__cancel" })
      room:useCard { from = hl, tos = { wu1 }, card = duel2 }
    end)
    lu.assertEquals(offeredMax2, 2, "胡烈富甲与甲残躯合计2种条件，可多选2人")
    wu1.hp = 4
    wu2.hp = 4

    room:clearHistory(Player.HistoryTurn)
    local duelMulti = give(hl, "ziqiao__duel", Card.Diamond, 1)
    local miluanOnMulti = false
    skill_test.withSkillRequests(room, MILUAN, {
      askToChoosePlayers = function() miluanOnMulti = true; return { jin2 } end,
    }, function()
      FkTest.setNextReplies(wu1, { "__cancel" })
      FkTest.setNextReplies(wu2, { "__cancel" })
      room:useCard { from = hl, tos = { wu1, wu2 }, card = duelMulti }
    end)
    lu.assertFalse(miluanOnMulti, "原牌已有两名目标不触发弭乱")

    -- 3. 惠化：在真实回合内仅指定过吴1（未指定吴2）-> 结束阶段不含 wu；
    --    再同时指定吴1和吴2（即使吴2用无懈抵消无效）-> 结束阶段可选 wu 并令二人各摸 1 张
    room:setPlayerMark(hl, SP.TARGETED_IDS, {})
    local s1 = give(hl, "ziqiao__duel", Card.Spade, 2)
    FkTest.setNextReplies(wu1, { "__cancel" })
    room:useCard { from = hl, tos = { wu1 }, card = s1 }
    local choicesPartial
    skill_test.withSkillRequests(room, HUIHUA, {
      askToChoice = function(_, _, params)
        choicesPartial = params.choices
        return "Cancel"
      end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = hl, reason = "game_rule", phase = Player.Finish }):exec()
    end)
    lu.assertNil(choicesPartial, "仅指定过吴1未覆盖吴2时，不能借惠化令吴势力摸牌")

    -- 用五谷丰登或南蛮同时指定吴1、吴2，其中吴2被无懈抵消仍已覆盖二人
    local s2 = give(hl, "ziqiao__duel", Card.Club, 2)
    local nullif = give(wu2, "ziqiao__nullification", Card.Spade, 11)
    FkTest.setNextReplies(wu1, { "__cancel" })
    FkTest.setNextReplies(wu2, { { card = nullif.id } })
    room:useCard { from = hl, tos = { wu1, wu2 }, card = s2 }

    local wu1H, wu2H = wu1:getHandcardNum(), wu2:getHandcardNum()
    local callIdx = 0
    skill_test.withSkillRequests(room, HUIHUA, {
      askToChoice = function(_, _, params)
        callIdx = callIdx + 1
        if callIdx == 1 then
          lu.assertTrue(table.contains(params.choices, "wu"))
          return "wu"
        end
        return "ziqiao_sp_huihua_draw"
      end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = hl, reason = "game_rule", phase = Player.Finish }):exec()
    end)
    lu.assertEquals(wu1:getHandcardNum(), wu1H + 1, "惠化令吴1摸1张")
    lu.assertEquals(wu2:getHandcardNum(), wu2H + 1, "惠化令被抵消但已覆盖的吴2也摸1张")
  end)
end

function Testziqiao_sp_batch04:testHuihuaCountsWuTargetAddedByMiluan()
  local room = support.initBlankZiqiaoRoom { "jin", "wu", "wu", "jin", "shu", "han", "qun", "wei" }
  local hulie, firstWu, secondWu = table.unpack(room.players, 1, 3)
  local miluan, huihua = "ziqiao__skill_jin022a_1", "ziqiao__skill_jin022a_2"
  inRoom(function()
    skill_test.installDualGenerals(room, hulie, {
      main = "ziqiao_heg__jin022a", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    for _, player in ipairs(room.players) do clearCards(player) end
    room:setCurrent(hulie)

    -- 每回合只出一张实体【决斗】，出牌回包只含吴甲。第二回合才同意追加吴乙。
    for _, addSecond in ipairs({ false, true }) do
      local duel = give(hulie, "ziqiao__duel", Card.Spade, 1)
      local firstHand, secondHand = firstWu:getHandcardNum(), secondWu:getHandcardNum()
      local firstHp, secondHp = firstWu.hp, secondWu.hp
      local miluanOffers, huihuaChoices = 0, {}
      skill_test.withSkillRequests(room, miluan, {
        askToChoosePlayers = function(_, who, params)
          lu.assertIs(who, hulie)
          lu.assertTrue(table.contains(params.targets, secondWu))
          miluanOffers = miluanOffers + 1
          return addSecond and { secondWu } or {}
        end,
      }, function()
        skill_test.withSkillRequests(room, huihua, {
          askToChoice = function(_, who, params)
            lu.assertIs(who, hulie)
            local choice = #huihuaChoices == 0 and "wu" or "ziqiao_sp_huihua_draw"
            lu.assertTrue(table.contains(params.choices, choice))
            table.insert(huihuaChoices, choice)
            return choice
          end,
        }, function()
          FkTest.setNextReplies(hulie, { FkTest.ReplyCard(duel, { firstWu }), "" })
          GameEvent.Turn:create(TurnData:new(hulie, "game_rule", { Player.Play, Player.Finish })):exec()
        end)
      end)
      lu.assertEquals(miluanOffers, 1)
      lu.assertEquals(firstWu.hp, firstHp - 1)
      if addSecond then
        lu.assertEquals(secondWu.hp, secondHp - 1)
        lu.assertEquals(huihuaChoices, { "wu", "ziqiao_sp_huihua_draw" })
        lu.assertEquals({ firstWu:getHandcardNum(), secondWu:getHandcardNum() }, { firstHand + 1, secondHand + 1 })
      else
        lu.assertEquals(secondWu.hp, secondHp)
        lu.assertEquals(huihuaChoices, {})
        lu.assertEquals({ firstWu:getHandcardNum(), secondWu:getHandcardNum() }, { firstHand, secondHand })
      end
    end
  end)
end

function Testziqiao_sp_batch04:testJin046TangbinQuezuAndXiangbei()
  local room = support.initBlankZiqiaoRoom { "jin", "jin", "wei", "wu", "han", "qun", "shu", "wei" }
  local tb, ally, foe1, foe2 = table.unpack(room.players, 1, 4)
  local QUEZU, XIANGBEI = "ziqiao__skill_jin046_1", "ziqiao__skill_jin046_2"

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, tb, {
      main = "ziqiao_heg__jin046", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 阙足：唐彬满血富甲（3手，其余0手），使用带<残躯→伤害+1>的杀 -> 发动阙足加伤；
    --    用无应变条目的普通杀不询问阙足也不加伤
    for i = 1, 3 do give(tb, "ziqiao__jink", Card.Spade, i) end
    local adaptSlash = room:printCard("ziqiao__slash", Card.Heart, 7)
    Adaptation.setCardEntries(adaptSlash, { { condition = "canqu", effect = "damage" } })
    room:obtainCard(tb, adaptSlash, false, fk.ReasonJustMove)
    local foeHp = foe1.hp
    local quezuAsked = 0
    skill_test.withSkillRequests(room, QUEZU, {
      askToSkillInvoke = function() quezuAsked = quezuAsked + 1; return true end,
    }, function()
      FkTest.setNextReplies(foe1, { "__cancel" })
      room:useCard { from = tb, tos = { foe1 }, card = adaptSlash }
    end)
    lu.assertEquals(quezuAsked, 1, "阙足应询问是否以富甲触发牌载残躯条目")
    lu.assertEquals(foe1.hp, foeHp - 2, "阙足触发残躯伤害+1")

    local plainSlash = give(tb, "ziqiao__slash", Card.Club, 7)
    foeHp = foe1.hp
    local quezuOnPlain = false
    skill_test.withSkillRequests(room, QUEZU, {
      askToSkillInvoke = function() quezuOnPlain = true; return true end,
    }, function()
      FkTest.setNextReplies(foe1, { "__cancel" })
      room:useCard { from = tb, tos = { foe1 }, card = plainSlash }
    end)
    lu.assertFalse(quezuOnPlain, "普通无应变牌不触发阙足")
    lu.assertEquals(foe1.hp, foeHp - 1)

    -- 2. 襄北：结束阶段选同势力甲 -> 甲立摸 2 张；甲下个摸牌阶段亮出 2 张杀依次打向不同目标；
    --    唐彬下个摸牌阶段亮出 2 张仅用 1 张，未用的进入弃牌堆而非手牌
    clearCards(ally)
    skill_test.withSkillRequests(room, XIANGBEI, {
      askToChoosePlayers = function() return { ally } end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = tb, reason = "game_rule", phase = Player.Finish }):exec()
    end)
    lu.assertEquals(ally:getHandcardNum(), 2, "襄北令队友甲立摸2张")
    local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
    local function xiangbeiState(player)
      return table.find(Status.forPlayer(player), function(entry) return entry.id == SP.XIANGBEI_MARK end)
    end
    lu.assertEquals(xiangbeiState(ally).value, "")
    lu.assertEquals(xiangbeiState(tb).value, "")

    -- 放 2 张杀在牌堆顶供甲摸牌阶段亮出并依次使用
    local topS1 = room:printCard("ziqiao__slash", Card.Spade, 5)
    local topS2 = room:printCard("ziqiao__slash", Card.Club, 6)
    room:moveCards({ ids = { topS2.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    room:moveCards({ ids = { topS1.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    -- 令甲到 foe1/foe2 均在攻击范围内，并重置 foe1 满血避免触发击杀奖惩摸牌
    foe1.hp = 4
    foe2.hp = 4
    local bow = room:printCard("ziqiao__kylin_bow", Card.Heart, 5)
    room:moveCardTo(bow, Card.PlayerEquip, ally, fk.ReasonPut, "test")

    local f1Hp, f2Hp = foe1.hp, foe2.hp
    local allyH = ally:getHandcardNum()
    local step = 0
    skill_test.withSkillRequests(room, XIANGBEI, {
      askToUseRealCard = function(self, who, params)
        step = step + 1
        if step == 1 then
          FkTest.setNextReplies(foe1, { "__cancel" })
          local u = { from = who, tos = { foe1 }, card = topS1, extraUse = true }
          self:useCard(u)
          return u
        elseif step == 2 then
          FkTest.setNextReplies(foe2, { "__cancel" })
          local u = { from = who, tos = { foe2 }, card = topS2, extraUse = true }
          self:useCard(u)
          return u
        end
        return nil
      end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = ally, reason = "game_rule", phase = Player.Draw }):exec()
    end)
    lu.assertEquals(ally:getHandcardNum(), allyH, "襄北替换摸牌阶段，不正常摸牌")
    lu.assertNil(xiangbeiState(ally))
    lu.assertNotNil(xiangbeiState(tb))
    lu.assertEquals(foe1.hp, f1Hp - 1, "甲使用亮出的第一张杀")
    lu.assertEquals(foe2.hp, f2Hp - 1, "甲依次使用亮出的第二张杀")

    -- 唐彬自己的下个摸牌阶段：亮出 2 张牌且放弃使用 -> 全部置入弃牌堆，不入唐彬手牌
    local tbTop1 = room:printCard("ziqiao__jink", Card.Heart, 2)
    local tbTop2 = room:printCard("ziqiao__jink", Card.Diamond, 2)
    room:moveCards({ ids = { tbTop2.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    room:moveCards({ ids = { tbTop1.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    local tbH = tb:getHandcardNum()
    skill_test.withSkillRequests(room, XIANGBEI, {
      askToUseRealCard = function() return nil end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = tb, reason = "game_rule", phase = Player.Draw }):exec()
    end)
    lu.assertEquals(tb:getHandcardNum(), tbH, "未使用的亮牌不计作正常摸到的手牌")
    lu.assertEquals(room:getCardArea(tbTop1.id), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(tbTop2.id), Card.DiscardPile)
  end)
end

function Testziqiao_sp_batch04:testWei163XiahoushangTanfengHitMissAndNullified()
  local room = support.initBlankZiqiaoRoom { "wei", "shu", "wu", "han", "qun", "jin", "shu", "wu" }
  local xhs, a, b = table.unpack(room.players, 1, 3)
  local TANFENG = "ziqiao__skill_wei163_1"

  inRoom(function()
    killSeatsFrom(room, 4)
    skill_test.installDualGenerals(room, xhs, {
      main = "ziqiao_heg__wei163", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = xhs
    xhs.phase = Player.Play

    -- 1. 命中复原：甲展示红桃【闪】并额外展示方块【桃】，夏侯尚弃方块手牌造成火伤 -> 复原探锋，不能再选甲，可选乙
    local blk1 = give(xhs, "ziqiao__jink", Card.Spade, 2)
    local diamCost = give(xhs, "ziqiao__jink", Card.Diamond, 4)
    local aHeartJink = give(a, "ziqiao__jink", Card.Heart, 5)
    local aDiamPeach = give(a, "ziqiao__peach", Card.Diamond, 6)
    local aHp = a.hp

    local use1 = useActive(room, xhs, TANFENG, { a }, { blk1.id }, nil, {})
    lu.assertNotNil(use1)
    skill_test.withSkillRequests(room, "fire_attack_skill", {
      askToCards = function() return { aHeartJink.id } end,
      askToDiscard = function(self, who, params)
        lu.assertStrContains(params.pattern, "diamond")
        if not params.skip then self:throwCard({ diamCost.id }, params.skill_name, who, who) end
        return { diamCost.id }
      end,
    }, function()
      skill_test.withSkillRequests(room, TANFENG, {
        askToCards = function() return { aDiamPeach.id } end,
      }, function()
        room:useCard(use1)
      end)
    end)
    lu.assertEquals(a.hp, aHp - 1, "弃与额外展示牌同花色的方块造成1点火焰伤害")
    lu.assertEquals(xhs:usedSkillTimes(TANFENG, Player.HistoryTurn), 0, "造成伤害后复原探锋")
    local tfCard = Fk:cloneCard("ziqiao__fire_attack")
    tfCard.skillName = TANFENG
    lu.assertTrue(xhs:isProhibited(a, tfCard), "同回合不能再对甲发动探锋")
    lu.assertFalse(xhs:isProhibited(b, tfCard), "复原后可另选乙")

    -- 2. 未造伤（放弃弃牌）：乙展示两张牌，夏侯尚放弃弃牌 -> 乙本回合能用已展示的闪，不能用后来新摸的闪
    local blk2 = give(xhs, "ziqiao__jink", Card.Club, 3)
    local bShownJink = give(b, "ziqiao__jink", Card.Heart, 7)
    local bShownPeach = give(b, "ziqiao__peach", Card.Diamond, 8)
    local use2 = useActive(room, xhs, TANFENG, { b }, { blk2.id }, nil, {})
    lu.assertNotNil(use2)
    skill_test.withSkillRequests(room, "fire_attack_skill", {
      askToCards = function() return { bShownJink.id } end,
      askToDiscard = function() return {} end,
    }, function()
      skill_test.withSkillRequests(room, TANFENG, {
        askToCards = function() return { bShownPeach.id } end,
      }, function()
        room:useCard(use2)
      end)
    end)
    local bNewJink = give(b, "ziqiao__jink", Card.Club, 9)
    lu.assertFalse(b:prohibitUse(bShownJink), "乙仍可使用本次展示过的闪")
    lu.assertTrue(b:prohibitUse(bNewJink), "乙本回合不能使用未展示（新摸）的闪")
    local limited = statusEntry(b, SP.TANFENG_LIMIT_MARK)
    lu.assertEquals(limited.title, "探锋")
    lu.assertEquals(limited.value, "2")
    lu.assertEquals(limited.description, "只能使用或打出♥7【闪】、♦8【桃】。")
    room:throwCard(bShownJink.id, "test", b, b)
    lu.assertEquals(statusEntry(b, SP.TANFENG_LIMIT_MARK).value, "2")

    -- 3. 被【无懈可击】抵消（0张展示）：新回合对甲用探锋被乙无懈抵消，甲本回合连新摸的闪/杀也不能使用或打出
    room:clearHistory(Player.HistoryTurn)
    room:setPlayerMark(xhs, SP.TANFENG_HIT_MARK, 0)
    room:setPlayerMark(a, SP.TANFENG_LIMIT_MARK, 0)
    local blk3 = give(xhs, "ziqiao__jink", Card.Spade, 10)
    local bNullif = give(b, "ziqiao__nullification", Card.Spade, 12)
    local use3 = useActive(room, xhs, TANFENG, { a }, { blk3.id }, nil, {})
    lu.assertNotNil(use3)
    FkTest.setNextReplies(b, { { card = bNullif.id } })
    room:useCard(use3)

    local aLateJink = give(a, "ziqiao__jink", Card.Heart, 2)
    local aLateSlash = give(a, "ziqiao__slash", Card.Spade, 3)
    lu.assertTrue(a:prohibitUse(aHeartJink), "无展示牌时原手牌亦禁使用")
    lu.assertTrue(a:prohibitUse(aLateJink), "无展示牌时新摸的闪亦禁使用")
    lu.assertTrue(a:prohibitResponse(aLateSlash), "无展示牌时新摸的杀亦禁打出")

    -- 真实杀与南蛮入侵询问：不喂非法回包，由真实请求校验可出牌性 -> 均被禁无法响应
    local aHp2 = a.hp
    local testSlash = give(xhs, "ziqiao__slash", Card.Heart, 9)
    room:useCard { from = xhs, tos = { a }, card = testSlash, extraUse = true }
    lu.assertEquals(a.hp, aHp2 - 1, "受到杀时无法使用闪")

    local aHp3 = a.hp
    local savage = give(xhs, "ziqiao__savage_assault", Card.Spade, 7)
    FkTest.setNextReplies(b, { "__cancel" })
    room:useCard { from = xhs, tos = { a, b }, card = savage }
    lu.assertEquals(a.hp, aHp3 - 1, "响应南蛮入侵时无法打出杀")

    -- 客户端真实用牌/打出请求校验（含“探锋禁使用”/“探锋禁打出”手牌水印）
    client_room.run(room, function(players, cRoom)
      local client = ZiqiaoClient:new(ClientInstance.client)
      client.players = players
      function client:notifyUI() end
      local cA = players[2]
      cA:setMark(SP.TANFENG_LIMIT_MARK, a:getMark(SP.TANFENG_LIMIT_MARK))
      local savedSelf, savedClient, savedRoom = Self, ClientInstance, RoomInstance
      Self, ClientInstance, RoomInstance = cA, client, nil
      local ok, err = pcall(function()
        local banned = statusEntry(cA, SP.TANFENG_LIMIT_MARK)
        lu.assertEquals(banned.title, limited.title)
        lu.assertEquals(banned.value, "0")
        lu.assertEquals(banned.description, "不能使用或打出牌。")
        client:setupRequestHandler(cA, "AskForUseCard", { "", "jink", "", true, {} })
        client.current_request_handler = cRoom.current_request_handler
        lu.assertFalse(client.current_request_handler:cardValidity(aLateJink.id), "客户端闪询问应禁用新摸闪")
        lu.assertEquals(LtkUI:getCardProhibitReason(aLateJink.id), "探锋禁使用")

        client:setupRequestHandler(cA, "AskForResponseCard", { "", "slash", "", true, {} })
        client.current_request_handler = cRoom.current_request_handler
        lu.assertFalse(client.current_request_handler:cardValidity(aLateSlash.id), "客户端杀打出询问应禁用新摸杀")
        lu.assertEquals(LtkUI:getCardProhibitReason(aLateSlash.id), "探锋禁打出")
      end)
      Self, ClientInstance, RoomInstance = savedSelf, savedClient, savedRoom
      if not ok then error(err, 0) end
    end)

    -- 进入下一回合限制解除：真实响应可正常出闪与出杀
    room:setPlayerMark(a, SP.TANFENG_LIMIT_MARK, 0)
    lu.assertNil(statusEntry(a, SP.TANFENG_LIMIT_MARK))
    lu.assertFalse(a:prohibitUse(aLateJink), "下回合限制解除")
    lu.assertFalse(a:prohibitResponse(aLateSlash), "下回合打出限制解除")
    local aHp4 = a.hp
    local testSlash2 = give(xhs, "ziqiao__slash", Card.Diamond, 9)
    FkTest.setNextReplies(a, { { card = aLateJink.id } })
    room:useCard { from = xhs, tos = { a }, card = testSlash2, extraUse = true }
    lu.assertEquals(a.hp, aHp4, "下回合解除限制后可正常使用闪抵消杀")
  end)
end

function Testziqiao_sp_batch04:testSPRoomTriggerLabels()
  local rules = Fk.skills.ziqiao__sp_rules:getSkeleton()
  for index, effect in ipairs(rules.effect_spec_list) do
    if effect[3].can_trigger then
      local id = rules.effects[index].name
      local label = Fk:translate(id)
      lu.assertNotEquals(label, id)
      lu.assertNotEquals(label, rules.name, id)
    end
  end
end

function Testziqiao_sp_batch04:testGuanchaoAndPaoxiaoTriggerChoices()
  local room = support.initBlankZiqiaoRoom { "shu", "wei", "wu", "jin", "han", "qun", "wei", "wu" }
  local user, target = room.players[1], room.players[2]
  inRoom(function()
    room.current = user
    user.phase = Player.Play
    room:handleAddLoseSkills(user, "ziqiao__skill_shu003_1")
    room:setPlayerMark(user, SP.GUANCHAO_MARK, { dir = "inc", locked = false })
    local first = give(user, "ziqiao__slash", Card.Club, 3)
    local second = give(user, "ziqiao__thunder__slash", Card.Club, 6)
    local labels
    FkTest.setRoomBreakpoint(user, "AskForChoices", function(data)
      if data[6] == "#choose-trigger" then
        labels = table.map(data[1], function(id) return Fk:translate(id) end)
        local choice = table.find(data[1], function(id) return Fk:translate(id) == "观潮" end)
        FkTest.setNextReplies(user, { { choice or data[1][1] } })
      end
      return false
    end)
    local before = user:getHandcardNum()
    for _, card in ipairs({ first, second }) do
      room:useCard { from = user, tos = { target }, card = card, nullifiedTargets = { target } }
    end
    lu.assertItemsEquals(labels, { "咆哮", "观潮" })
    lu.assertEquals(user:getHandcardNum(), before + 1, "两次观潮和一次咆哮各摸一张牌")
  end)
end

function Testziqiao_sp_batch04:testWu052YanjunGuanchaoAndXunxian()
  local room = support.initBlankZiqiaoRoom { "wu", "wei", "shu", "han", "qun", "jin", "wei", "shu" }
  local yj, a, b, c = table.unpack(room.players, 1, 4)
  local GUANCHAO, XUNXIAN = "ziqiao__skill_wu052_1", "ziqiao__skill_wu052_2"

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, yj, {
      main = "ziqiao_heg__wu052", deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 观潮递增：选递增显示「观潮 递增」；用 3、7 各摸 1 且更新「大于3」「大于7」；7/6 禁使用，8 可用
    local c3 = give(yj, "ziqiao__slash", Card.Spade, 3)
    local c7a = give(yj, "ziqiao__duel", Card.Club, 7)
    local c7b = give(yj, "ziqiao__jink", Card.Heart, 7)
    local c6 = give(yj, "ziqiao__peach", Card.Diamond, 6)
    local c8 = give(yj, "ziqiao__duel", Card.Spade, 8)
    local badgeInit, badge3, badge7, badge8, prohib7, prohib6, prohib8
    local handAfter3, handBefore3

    local savedTrigger = room.logic.trigger
    room.logic.trigger = function(self, event, target, data, refreshOnly)
      local r1, r2 = savedTrigger(self, event, target, data, refreshOnly)
      if event == fk.EventPhaseStart and not refreshOnly and target == yj and yj.phase == Player.Play then
        badgeInit = statusEntry(yj, SP.GUANCHAO_MARK) and statusEntry(yj, SP.GUANCHAO_MARK).value
        handBefore3 = yj:getHandcardNum()
      elseif event == fk.CardUseFinished and not refreshOnly and target == yj and data and data.card then
        if data.card.id == c3.id then
          badge3 = statusEntry(yj, SP.GUANCHAO_MARK) and statusEntry(yj, SP.GUANCHAO_MARK).value
          handAfter3 = yj:getHandcardNum()
        elseif data.card.id == c7a.id then
          badge7 = statusEntry(yj, SP.GUANCHAO_MARK) and statusEntry(yj, SP.GUANCHAO_MARK).value
          prohib7 = yj:prohibitUse(c7b)
          prohib6 = yj:prohibitUse(c6)
          prohib8 = yj:prohibitUse(c8)
        elseif data.card.id == c8.id then
          badge8 = statusEntry(yj, SP.GUANCHAO_MARK) and statusEntry(yj, SP.GUANCHAO_MARK).value
        end
      end
      return r1, r2
    end
    local ok, err = pcall(function()
      skill_test.withSkillRequests(room, GUANCHAO, {
        askToChoice = function() return "ziqiao_sp_guanchao_inc" end,
      }, function()
        FkTest.setNextReplies(yj, {
          { card = c3.id, targets = { a.id } },
          { card = c7a.id, targets = { a.id } },
          { card = c8.id, targets = { a.id } },
          "",
        })
        FkTest.setNextReplies(a, { "__cancel", "__cancel", "__cancel" })
        GameEvent.Turn:create(TurnData:new(yj, "game_rule", { Player.Play })):exec()
      end)
    end)
    room.logic.trigger = savedTrigger
    if not ok then error(err, 0) end

    lu.assertEquals(badgeInit, "递增")
    lu.assertEquals(badge3, "大于3")
    lu.assertEquals(handAfter3, handBefore3, "用3并摸1手牌净变化0")
    lu.assertEquals(badge7, "大于7")
    lu.assertTrue(prohib7, "相等点数7不满足严格递增")
    lu.assertTrue(prohib6, "较小点数6不满足严格递增")
    lu.assertFalse(prohib8, "较大点数8满足严格递增")
    lu.assertEquals(badge8, "大于8")
    lu.assertNil(statusEntry(yj, SP.GUANCHAO_MARK), "出牌阶段结束清除观潮标记")

    -- 2. 观潮无点数虚拟牌起手：选递减，用无点数虚拟杀后摸 1，显示「观潮 递减-」，随后连点数2亦禁用
    clearCards(yj)
    a.hp = 4
    local card2 = give(yj, "ziqiao__peach", Card.Heart, 2)
    yj.hp = 2
    local badgeDecInit, badgeDash, prohib2AfterDash, handBeforeVirt, handAfterVirt
    room.current = yj
    yj.phase = Player.Play
    skill_test.withSkillRequests(room, GUANCHAO, {
      askToChoice = function() return "ziqiao_sp_guanchao_dec" end,
    }, function()
      room.logic:trigger(fk.EventPhaseStart, yj, PhaseData:new { who = yj, phase = Player.Play, reason = "test" })
    end)
    badgeDecInit = statusEntry(yj, SP.GUANCHAO_MARK) and statusEntry(yj, SP.GUANCHAO_MARK).value
    handBeforeVirt = yj:getHandcardNum()
    FkTest.setNextReplies(a, { "__cancel" })
    room:useVirtualCard("ziqiao__slash", nil, yj, a, "test", true)
    handAfterVirt = yj:getHandcardNum()
    badgeDash = statusEntry(yj, SP.GUANCHAO_MARK) and statusEntry(yj, SP.GUANCHAO_MARK).value
    prohib2AfterDash = yj:prohibitUse(card2)
    lu.assertEquals(badgeDecInit, "递减")
    lu.assertEquals(handAfterVirt, handBeforeVirt + 1, "无点数虚拟杀起手正常使用并摸1张")
    lu.assertEquals(badgeDash, "递减-", "无点数起手后显示观潮 递减-")
    lu.assertTrue(prohib2AfterDash, "无点数起手后本出牌阶段不能再使用任何牌")
    room:setPlayerMark(yj, SP.GUANCHAO_MARK, { dir = "dec", lastStr = "7" })
    lu.assertEquals(statusEntry(yj, SP.GUANCHAO_MARK).value, "小于7")
    room:setPlayerMark(yj, SP.GUANCHAO_MARK, 0)

    -- 3. 逊贤：甲的回合，严畯（2手、3血）打出/使用闪入弃牌堆 -> 乙（1手、4血）可选，丙（2手、3血）不可选；
    --    同回合再次打出与费用弃置均不触发
    clearCards(yj); clearCards(a); clearCards(b); clearCards(c)
    room.current = a
    yj.phase = Player.NotActive
    yj.maxHp, yj.hp = 3, 3
    a.maxHp, a.hp = 3, 3
    b.maxHp, b.hp = 4, 4
    c.maxHp, c.hp = 3, 3
    local yjJink1 = give(yj, "ziqiao__jink", Card.Heart, 5)
    local yjJink2 = give(yj, "ziqiao__jink", Card.Diamond, 5)
    local yjDrop = give(yj, "ziqiao__slash", Card.Spade, 2)
    give(b, "ziqiao__peach", Card.Club, 1)
    give(c, "ziqiao__peach", Card.Club, 2)
    give(c, "ziqiao__peach", Card.Club, 3)

    local offeredTargets
    skill_test.withSkillRequests(room, XUNXIAN, {
      askToChoosePlayers = function(_, _, params)
        offeredTargets = params.targets
        return { b }
      end,
    }, function()
      local s = give(a, "ziqiao__slash", Card.Spade, 8)
      FkTest.setNextReplies(yj, { { card = yjJink1.id } })
      room:useCard { from = a, tos = { yj }, card = s, extraUse = true }
    end)
    lu.assertNotNil(offeredTargets)
    lu.assertTrue(table.contains(offeredTargets, b), "乙体力4>严畯3应可选")
    lu.assertFalse(table.contains(offeredTargets, c), "丙2手3血与严畯均相等不可选")
    lu.assertTrue(table.contains(b:getCardIds("h"), yjJink1.id), "乙获得严畯的闪")

    -- 同回合第二次打出闪不触发逊贤
    local secondAsked = false
    skill_test.withSkillRequests(room, XUNXIAN, {
      askToChoosePlayers = function() secondAsked = true; return { b } end,
    }, function()
      local s2 = give(a, "ziqiao__slash", Card.Club, 8)
      FkTest.setNextReplies(yj, { { card = yjJink2.id } })
      room:useCard { from = a, tos = { yj }, card = s2, extraUse = true }
    end)
    lu.assertFalse(secondAsked, "逊贤每回合限一次")

    -- 新回合因弃置入弃牌堆不触发逊贤
    room:clearHistory(Player.HistoryTurn)
    local discardAsked = false
    skill_test.withSkillRequests(room, XUNXIAN, {
      askToChoosePlayers = function() discardAsked = true; return { b } end,
    }, function()
      room:throwCard({ yjDrop.id }, "test", yj, yj)
    end)
    lu.assertFalse(discardAsked, "弃置入弃牌堆不触发逊贤")

    local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
    Dianhou.grant(room, yj)
    skill_test.withSkillRequests(room, XUNXIAN, {
      askToChoosePlayers = function() return { b } end,
    }, function()
      local slash = give(a, "ziqiao__slash", Card.Spade, 9)
      FkTest.setNextReplies(yj, { {
        card = { skill = Dianhou.skill, subcards = {} }, targets = {}, interaction_data = "ziqiao__jink",
      } })
      room:useCard { from = a, tos = { yj }, card = slash, extraUse = true }
    end)
    lu.assertEquals(yj:getMark(Dianhou.mark), 0)
    lu.assertEquals(b:getMark(Dianhou.mark), 1)
  end)
end

function Testziqiao_sp_batch04:testWei042YangxiuChuaiheAndJilei()
  local room = support.initBlankZiqiaoRoom { "wei", "shu", "wu", "han", "qun", "jin", "shu", "wu" }
  local yx, a, b, c = table.unpack(room.players, 1, 4)
  local CHUAIHE, JILEI = "ziqiao__skill_wei042_1", "ziqiao__skill_wei042_2"

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, yx, {
      main = "ziqiao_heg__wei042", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 揣合：将甲的武器置于牌堆顶，选甲、乙为五谷丰登目标 -> 武器进入五谷展示；
    --    甲、乙不获反杀机会，未被指定的丙（4人局座次4与杨修座次1距离1）用黑色手牌当杀打杨修
    room.current = yx
    yx.phase = Player.Play
    local aWeapon = room:printCard("ziqiao__crossbow", Card.Club, 1)
    room:moveCardTo(aWeapon, Card.PlayerEquip, a, fk.ReasonPut, "test")
    local cBlack = give(c, "ziqiao__jink", Card.Spade, 6)
    local aBlack = give(a, "ziqiao__jink", Card.Spade, 7)
    local askedSlashPlayers = {}
    local yxHp = yx.hp

    local oldAG = room.askToAG
    room.askToAG = function(self, who, params) return params.id_list[1] end
    local ok, err = pcall(function()
      skill_test.withSkillRequests(room, CHUAIHE, {
        askToChooseCard = function() return aWeapon.id end,
        askToChoosePlayers = function() return { a, b } end,
        askToCards = function(_, who)
          table.insert(askedSlashPlayers, who)
          if who == c then return { cBlack.id } end
          return {}
        end,
      }, function()
        FkTest.setNextReplies(yx, { "__cancel" })
        useActive(room, yx, CHUAIHE, { a }, {})
      end)
    end)
    room.askToAG = oldAG
    if not ok then error(err, 0) end
    lu.assertEquals(#askedSlashPlayers, 1, "仅不为此五谷目标的其他角色丙可反杀")
    lu.assertIs(askedSlashPlayers[1], c, "反杀角色应为丙")
    lu.assertEquals(yx.hp, yxHp - 1, "丙将黑色手牌当杀对杨修造成1点伤害")
    lu.assertTrue(table.contains(a:getCardIds("h"), aWeapon.id) or table.contains(b:getCardIds("h"), aWeapon.id),
      "置于牌堆顶的武器应进入本次五谷丰登展示并被取走")
    lu.assertNotNil(aBlack)

    -- 2. 鸡肋：甲两次伤害杨修分别声明基本、锦囊（重复基本不重复列出）-> 甲显示「鸡肋 基本 锦囊」；
    --    乙伤害杨修声明装备 -> 乙显示「鸡肋 装备」；甲禁使用/打出基本手牌但仍可用装备、可弃基本牌；回合结束清除
    yx.maxHp, yx.hp = 6, 6
    local seq = { "basic", "trick", "basic" }
    local idx = 0
    skill_test.withSkillRequests(room, JILEI, {
      askToChoice = function()
        idx = idx + 1
        return seq[idx]
      end,
    }, function()
      room:damage { from = a, to = yx, damage = 1 }
      room:damage { from = a, to = yx, damage = 1 }
      room:damage { from = a, to = yx, damage = 1 }
    end)
    skill_test.withSkillRequests(room, JILEI, {
      askToChoice = function() return "equip" end,
    }, function()
      room:damage { from = b, to = yx, damage = 1 }
    end)

    lu.assertEquals(statusEntry(a, SP.JILEI_MARK).title, "鸡肋")
    lu.assertEquals(statusEntry(a, SP.JILEI_MARK).value, "基本 锦囊")
    lu.assertEquals(statusEntry(b, SP.JILEI_MARK).title, "鸡肋")
    lu.assertEquals(statusEntry(b, SP.JILEI_MARK).value, "装备")

    local aPeach = give(a, "ziqiao__peach", Card.Heart, 3)
    local aSlash = give(a, "ziqiao__slash", Card.Spade, 5)
    local aEquip = give(a, "ziqiao__crossbow", Card.Diamond, 1)
    lu.assertTrue(a:prohibitUse(aPeach), "甲不能使用手中基本牌【桃】")
    lu.assertTrue(a:prohibitResponse(aSlash), "甲不能打出手中基本牌【杀】")
    lu.assertFalse(a:prohibitUse(aEquip), "甲仍可使用手中装备牌")
    lu.assertFalse(a:prohibitDiscard(aPeach), "鸡肋不限制基本牌作为弃牌消耗")

    -- 回合结束清除两人标记
    GameEvent.Turn:create(TurnData:new(yx, "game_rule", { Player.Finish })):exec()
    lu.assertNil(statusEntry(a, SP.JILEI_MARK), "回合结束清除甲鸡肋标记")
    lu.assertNil(statusEntry(b, SP.JILEI_MARK), "回合结束清除乙鸡肋标记")
  end)
end

function Testziqiao_sp_batch04:testWei043ChenlinZangpiAndDaobi()
  local room = support.initBlankZiqiaoRoom { "wei", "shu", "wu", "han", "qun", "jin", "shu", "wu" }
  local cl, a, b = table.unpack(room.players, 1, 3)
  local ZANGPI, DAOBI = "ziqiao__skill_wei043_1", "ziqiao__skill_wei043_2"

  inRoom(function()
    killSeatsFrom(room, 4)
    skill_test.installDualGenerals(room, cl, {
      main = "ziqiao_heg__wei043", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 刀笔 + 臧否：甲用普通杀指定乙和陈琳 -> 刀笔仅问一次，陈琳弃唯一手牌改为冰杀；
    --    乙受冰杀、陈琳出闪或防具抵消未受伤，但结算中失去过手牌 -> 臧否令零手牌的自己摸 2 张
    local clLastHand = give(cl, "ziqiao__jink", Card.Spade, 2)
    local bCard = give(b, "ziqiao__jink", Card.Heart, 4)
    local normSlash = give(a, "ziqiao__slash", Card.Club, 7)
    local daobiAsks, zangpiAsks = 0, 0
    local iceTypes = {}
    local savedDmg = room.damage
    room.damage = function(self, d)
      table.insert(iceTypes, d.damageType)
      return savedDmg(self, d)
    end
    local ok, err = pcall(function()
      skill_test.withSkillRequests(room, DAOBI, {
        askToDiscard = function(self, who, params)
          daobiAsks = daobiAsks + 1
          if not params.skip then self:throwCard({ clLastHand.id }, params.skill_name, who, who) end
          return { clLastHand.id }
        end,
      }, function()
        skill_test.withSkillRequests(room, ZANGPI, {
          askToChoosePlayers = function() zangpiAsks = zangpiAsks + 1; return { cl } end,
          askToChoice = function() return "ziqiao_sp_zangpi_draw" end,
        }, function()
          -- 乙与陈琳均不出闪，但冰杀防止伤害不触发（默认 cancel）-> 两人均按冰杀结算
          FkTest.setNextReplies(a, { "__cancel", "__cancel" })
          FkTest.setNextReplies(b, { "__cancel" })
          FkTest.setNextReplies(cl, { "__cancel" })
          room:useCard { from = a, tos = { b, cl }, card = normSlash }
        end)
      end)
    end)
    room.damage = savedDmg
    if not ok then error(err, 0) end

    lu.assertEquals(daobiAsks, 1, "多目标普通杀刀笔只询问一次")
    lu.assertEquals(iceTypes, { fk.IceDamage, fk.IceDamage }, "乙和陈琳均按冰杀结算")
    lu.assertEquals(zangpiAsks, 1, "失去手牌后触发臧否")
    lu.assertEquals(cl:getHandcardNum(), 2, "臧否令零手牌陈琳摸两张")
    lu.assertNotNil(bCard)

    -- 2. 陈琳零手牌、仅用刀笔弃装备区牌，且此杀被闪抵消未受伤 -> 不能触发臧否
    clearCards(cl)
    local clEquip = room:printCard("ziqiao__crossbow", Card.Diamond, 1)
    room:moveCardTo(clEquip, Card.PlayerEquip, cl, fk.ReasonPut, "test")
    local clNull = give(b, "ziqiao__jink", Card.Spade, 8)
    local normSlash2 = give(a, "ziqiao__slash", Card.Heart, 7)
    local zangpiOnEquipOnly = false
    skill_test.withSkillRequests(room, DAOBI, {
      askToDiscard = function(self, who, params)
        if not params.skip then self:throwCard({ clEquip.id }, params.skill_name, who, who) end
        return { clEquip.id }
      end,
    }, function()
      skill_test.withSkillRequests(room, ZANGPI, {
        askToChoosePlayers = function() zangpiOnEquipOnly = true; return { cl } end,
      }, function()
        FkTest.setNextReplies(b, { { card = clNull.id } })
        room:useCard { from = a, tos = { b }, card = normSlash2 }
      end)
    end)
    lu.assertFalse(zangpiOnEquipOnly, "仅弃装备区牌且未受伤不能发动臧否")

    -- 3. 原牌是雷杀（属性杀），即便指定两人也不触发刀笔
    give(cl, "ziqiao__jink", Card.Club, 5)
    local thunderSlash = give(a, "ziqiao__thunder__slash", Card.Spade, 9)
    local daobiOnThunder = false
    skill_test.withSkillRequests(room, DAOBI, {
      askToDiscard = function() daobiOnThunder = true; return {} end,
    }, function()
      FkTest.setNextReplies(b, { "__cancel" })
      FkTest.setNextReplies(cl, { "__cancel" })
      room:useCard { from = a, tos = { b, cl }, card = thunderSlash }
    end)
    lu.assertFalse(daobiOnThunder, "雷杀不能触发刀笔")
  end)
end

return { name = "ziqiao_sp_batch04" }
