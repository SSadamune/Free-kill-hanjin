-- SP 第 03 批定向回归：武将牌上的牌、受益角色和持续标记（8 将，17 项牌面技能）。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local PairHp = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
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

Testziqiao_sp_batch03 = {
  tearDown = function()
    Fk.currentResponsePattern = nil
    if FkTest.room then support.clearRoom() end
  end,
}

function Testziqiao_sp_batch03:testBatch03MetadataBadgesAndLinks()
  local codes = { "han088", "wei070", "jin088", "jin035", "wu088", "jin044", "wei094", "jin043" }
  for _, code in ipairs(codes) do
    local g = assert(Fk.generals["ziqiao_heg__" .. code], "missing " .. code)
    lu.assertEquals(g.package.name, "ziqiao_sp")
  end
  lu.assertEquals(Fk.generals.ziqiao_heg__han088.gender, General.Female)
  lu.assertEquals(Fk.generals.ziqiao_heg__wei070.gender, General.Female)
  lu.assertEquals(Fk.generals.ziqiao_heg__jin088.gender, General.Female)
  lu.assertEquals(Fk.generals.ziqiao_heg__wu088.gender, General.Female)
  lu.assertTrue(Fk.generals.ziqiao_heg__jin088:isCompanionWith(Fk.generals.ziqiao_heg__jin006))
  lu.assertEquals(Fk.generals.ziqiao_heg__jin043.mainMaxHpAdjustedValue, -1)
  lu.assertStrContains(Fk:getDescription("ziqiao__skill_jin043_2"), "&lt;助战→执行两项&gt;")

  local room = support.initBlankZiqiaoRoom { "shu", "wei", "han", "qun", "jin", "shu", "wei", "han" }
  inRoom(function()
    room:setBanner("all_kingdoms", { "shu", "wei", "han", "qun" })
    lu.assertTrue(Fk.generals.ziqiao_heg__wu088:isCompanionWith(Fk.generals.ziqiao_heg__shu005),
      "禁吴留蜀时周夷客将应与赵云珠联")
  end)
end

function Testziqiao_sp_batch03:testHan088LiuxiDaidanSuxingMarksAndAllyUse()
  local room = support.initBlankZiqiaoRoom { "han", "han", "han", "wei", "shu", "wu", "qun", "jin" }
  local lx, a, b, enemy = table.unpack(room.players, 1, 4)
  local DAIDAN_SELECT = "#ziqiao__skill_han088_1_select"

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, lx, {
      main = "ziqiao_heg__han088", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 一次收红桃与方块【杀】作“戈” -> 刘曦摸 1 张，显示「戈 2 ♥♦」，三名汉势力均显示「夙兴 +2」，丙无标记
    local shHeart = give(a, "ziqiao__slash", Card.Heart, 5)
    local shDiam = give(a, "ziqiao__slash", Card.Diamond, 6)
    skill_test.withSkillRequests(room, DAIDAN_SELECT, {
      askToUseActiveSkill = function(_, _, params)
        lu.assertEquals(params.extra_data.candidates, { shHeart.id, shDiam.id })
        return true, { cards = { shHeart.id, shDiam.id }, targets = {} }
      end,
    }, function()
      room:throwCard({ shHeart.id, shDiam.id }, "test", a, a)
    end)
    lu.assertEquals(lx:getHandcardNum(), 1, "同批收多张戈也只摸1张")
    lu.assertEquals(#lx:getPile(SP.GE_PILE), 2)

    local geStatus = statusEntry(lx, SP.GE_SUITS_MARK)
    lu.assertNotNil(geStatus)
    lu.assertEquals(geStatus.title, "戈")
    lu.assertEquals(geStatus.value, "2 ♥♦")
    for _, who in ipairs({lx, a, b}) do
      lu.assertNil(statusEntry(who, SP.SUXING_BONUS_MARK))
      lu.assertStrContains(statusEntry(who, "attack_range").description, "夙兴 +2")
    end
    lu.assertNil(statusEntry(enemy, "attack_range"), "异势力丙不显示夙兴加成")

    -- 2. 同势力甲已有红桃/方块戈，弃黑桃杀与红桃杀时只能收黑桃（不能重复红桃）；正常使用杀不触发待旦
    local shSpade = give(a, "ziqiao__slash", Card.Spade, 7)
    local shHeart2 = give(a, "ziqiao__slash", Card.Heart, 8)
    local offeredIds
    skill_test.withSkillRequests(room, DAIDAN_SELECT, {
      askToUseActiveSkill = function(_, _, params)
        offeredIds = params.extra_data.candidates
        return true, { cards = { shSpade.id }, targets = {} }
      end,
    }, function()
      room:throwCard({ shSpade.id, shHeart2.id }, "test", a, a)
    end)
    lu.assertEquals(offeredIds, { shSpade.id }, "已有红桃戈时只能收不同花色的黑桃杀")
    lu.assertEquals(#lx:getPile(SP.GE_PILE), 3)
    lu.assertStrContains(statusEntry(a, "attack_range").description, "夙兴 +3")

    -- 3. 甲覆盖所有其他势力角色（4人局中仅 enemy 为异势力，甲攻击范围 1+3=4 覆之），用两张“戈”当【决斗】使用
    room.current = a
    a.phase = Player.Play
    lu.assertTrue(a:hasSkill(SP.SUXING_ATTACHED), "同势力队友应获得夙兴附着转化技")
    lu.assertTrue(SP.coversAllOtherFactions(room, a))
    local useData = useActive(room, a, SP.SUXING_ATTACHED, { enemy }, { shDiam.id, shSpade.id }, "ziqiao__duel", {})
    lu.assertNotNil(useData, "甲应能用两张戈当决斗使用")
    local enemyHp = enemy.hp
    FkTest.setNextReplies(enemy, { "__cancel" })
    room:useCard(useData)
    lu.assertEquals(enemy.hp, enemyHp - 1, "决斗生效对丙造成1点伤害")
    lu.assertEquals(#lx:getPile(SP.GE_PILE), 1, "剩余 1 张红桃戈")
    lu.assertEquals(statusEntry(lx, SP.GE_SUITS_MARK).value, "1 ♥")
    for _, who in ipairs({lx, a, b}) do
      lu.assertStrContains(statusEntry(who, "attack_range").description, "夙兴 +1")
    end

    -- 4. 移去最后一张红桃戈后标记全部清除
    room:moveCardTo({ shHeart.id }, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, "test")
    lu.assertNil(statusEntry(lx, SP.GE_SUITS_MARK))
    lu.assertNil(statusEntry(lx, "attack_range"))
    lu.assertNil(statusEntry(a, "attack_range"))
  end)
end

function Testziqiao_sp_batch03:testHan088LiuxiDaidanForbidsSameSuitSelectionInClientAndAI()
  local room = support.initBlankZiqiaoRoom { "han", "han", "wei", "shu", "wu", "qun", "jin", "wei" }
  local lx, ally = table.unpack(room.players, 1, 2)
  local DAIDAN_SELECT = "#ziqiao__skill_han088_1_select"

  inRoom(function()
    skill_test.installDualGenerals(room, lx, {
      main = "ziqiao_heg__han088", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    local ownHand = give(lx, "ziqiao__jink", Card.Spade, 2)
    local shHeart1 = give(ally, "ziqiao__slash", Card.Heart, 5)
    local shHeart2 = give(ally, "ziqiao__slash", Card.Heart, 8)
    local shClub = give(ally, "ziqiao__slash", Card.Club, 9)

    -- 1. 真实客户端选牌：点选第一张红桃杀后，同花色第二张红桃杀立刻不可选，取消后恢复可选
    local inspected = false
    skill_test.withSkillRequests(room, DAIDAN_SELECT, {
      askToUseActiveSkill = function(_, who, params)
        local reply = client_room.confirmSelection(room, who, params, { shHeart2.id, shClub.id }, {}, function(handler)
          inspected = true
          lu.assertFalse(handler:cardValidity(ownHand.id), "手牌不应可选")
          lu.assertTrue(handler:cardValidity(shHeart1.id))
          lu.assertTrue(handler:cardValidity(shHeart2.id))
          lu.assertTrue(handler:cardValidity(shClub.id))
          lu.assertFalse(handler:feasible())

          handler:update("CardItem", shHeart1.id, "click", { selected = true })
          lu.assertFalse(handler:cardValidity(shHeart2.id), "已选红桃杀时同花色另一张红桃杀必须禁选")
          lu.assertFalse(handler.scene:getAllItems("CardItem")[shHeart2.id].enabled)
          lu.assertTrue(handler:cardValidity(shClub.id), "不同花色的梅花杀仍应可选")
          lu.assertTrue(handler:feasible())

          handler:update("CardItem", shHeart1.id, "click", { selected = false })
          lu.assertTrue(handler:cardValidity(shHeart1.id), "取消选中后红桃杀应恢复可选")
          lu.assertTrue(handler:cardValidity(shHeart2.id), "取消选中后另一张红桃杀应恢复可选")
        end)
        return true, { cards = reply.card.subcards, targets = {} }
      end,
    }, function()
      room:throwCard({ shHeart1.id, shHeart2.id, shClub.id }, "test", ally, ally)
    end)
    lu.assertTrue(inspected)
    lu.assertItemsEquals(lx:getPile(SP.GE_PILE), { shHeart2.id, shClub.id })
    lu.assertEquals(room:getCardArea(shHeart1.id), Card.DiscardPile)
    lu.assertEquals(lx:getHandcardNum(), 2, "原 1 张手牌 + 发动待旦摸 1 张")

    -- 2. 真实机器人响应：同势力弃置两张黑桃杀和一张方块杀，机器人每花色各贴一张且无报错
    lx.serverplayer:setState(fk.Player_Robot)
    local shSpade1 = give(ally, "ziqiao__slash", Card.Spade, 3)
    local shSpade2 = give(ally, "ziqiao__slash", Card.Spade, 10)
    local shDiam = give(ally, "ziqiao__slash", Card.Diamond, 4)
    room:throwCard({ shSpade1.id, shSpade2.id, shDiam.id }, "test", ally, ally)
    lu.assertEquals(#lx:getPile(SP.GE_PILE), 4, "机器人应再贴入1张黑桃杀和1张方块杀，共4张戈")
    lu.assertEquals(lx:getHandcardNum(), 3, "机器人发动待旦后再摸 1 张")
  end)
end

function Testziqiao_sp_batch03:testHan088LiuxiDaidanSingleSuitCandidatesReplaceSelection()
  local room = support.initBlankZiqiaoRoom { "han", "han", "wei", "shu", "wu", "qun", "jin", "wei" }
  local lx, ally = table.unpack(room.players, 1, 2)
  local DAIDAN_SELECT = "#ziqiao__skill_han088_1_select"

  inRoom(function()
    skill_test.installDualGenerals(room, lx, {
      main = "ziqiao_heg__han088", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    local ownHand = give(lx, "ziqiao__jink", Card.Spade, 2)
    local shHeart1 = give(ally, "ziqiao__slash", Card.Heart, 5)
    local shHeart2 = give(ally, "ziqiao__slash", Card.Heart, 8)

    -- 仅有一种候选花色时（max_card_num == 1），沿用项目单选替换约定：
    -- 选中第一张红桃杀后，第二张红桃杀仍可点击并直接替换，确认时仅提交替换后的那张。
    local inspected = false
    skill_test.withSkillRequests(room, DAIDAN_SELECT, {
      askToUseActiveSkill = function(_, who, params)
        local reply = client_room.confirmSelection(room, who, params, { shHeart2.id }, {}, function(handler)
          inspected = true
          lu.assertFalse(handler:cardValidity(ownHand.id), "手牌不应可选")
          lu.assertTrue(handler:cardValidity(shHeart1.id))
          lu.assertTrue(handler:cardValidity(shHeart2.id))
          lu.assertFalse(handler:feasible())

          handler:update("CardItem", shHeart1.id, "click", { selected = true })
          lu.assertEquals(handler.pendings, { shHeart1.id })
          lu.assertTrue(handler:feasible())
          lu.assertTrue(handler:cardValidity(shHeart2.id), "仅有一种候选花色时另一张红桃杀应允许单选替换")
          lu.assertTrue(handler.scene:getAllItems("CardItem")[shHeart2.id].enabled)

          handler:update("CardItem", shHeart2.id, "click", { selected = true })
          lu.assertEquals(handler.pendings, { shHeart2.id }, "点击第二张红桃杀应直接替换第一张")
          lu.assertTrue(handler:feasible())
        end)
        return true, { cards = reply.card.subcards, targets = {} }
      end,
    }, function()
      room:throwCard({ shHeart1.id, shHeart2.id }, "test", ally, ally)
    end)
    lu.assertTrue(inspected)
    lu.assertEquals(lx:getPile(SP.GE_PILE), { shHeart2.id }, "最终只应将替换后的第二张红桃杀置为戈")
    lu.assertEquals(room:getCardArea(shHeart1.id), Card.DiscardPile)
    lu.assertEquals(lx:getHandcardNum(), 2, "原 1 张手牌 + 发动待旦摸 1 张")
  end)
end

function Testziqiao_sp_batch03:testWei070CaoyingFujianPrivateAndLingren()
  local room = support.initBlankZiqiaoRoom { "wei", "shu", "wu", "han", "qun", "jin", "shu", "wu" }
  local cy, a, b = table.unpack(room.players, 1, 3)
  local FUJIAN, LINGREN = "ziqiao__skill_wei070_1", "ziqiao__skill_wei070_2"

  inRoom(function()
    skill_test.installDualGenerals(room, cy, {
      main = "ziqiao_heg__wei070", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 一次受 2 点伤害只触发一次伏间，扣置红桃【闪】为“谍”并摸 1 张
    local dieHeartJink = give(cy, "ziqiao__jink", Card.Heart, 4)
    local fujianCount = 0
    skill_test.withSkillRequests(room, FUJIAN, {
      askToCards = function()
        fujianCount = fujianCount + 1
        return { dieHeartJink.id }
      end,
    }, function()
      room:damage { from = a, to = cy, damage = 2 }
    end)
    lu.assertEquals(fujianCount, 1, "一次受2点伤害只获一次伏间机会")
    lu.assertEquals(#cy:getPile(SP.DIE_PILE), 1)
    lu.assertEquals(cy:getHandcardNum(), 1)
    local dieMoveViewers
    room.logic:getEventsByRule(GameEvent.MoveCards, 1, function(event)
      for _, move in ipairs(event.data) do
        if move.toArea == Card.PlayerSpecial and table.find(move.moveInfo, function(info)
          return info.cardId == dieHeartJink.id and info.fromArea == Card.PlayerHand
        end) then
          dieMoveViewers = table.filter(room.players, function(p) return p:cardVisible(dieHeartJink.id, move) end)
          return true
        end
      end
    end, 0)
    lu.assertNotNil(dieMoveViewers, "应记录伏间扣置移动事件")
    lu.assertTrue(table.contains(dieMoveViewers, cy), "扣置的谍对曹婴本人可见")
    lu.assertFalse(table.contains(dieMoveViewers, a), "扣置的谍对其他角色不可见牌面")

    -- 2. 凌人：对甲和乙用【万箭齐发】，只选甲展示红桃【杀】和方块【闪】，移去红桃【闪】谍 ->
    -- 对甲伤害+1 且获得方块【闪】，不再对乙另展示
    local aHeartSlash = give(a, "ziqiao__slash", Card.Heart, 9)
    local aDiamJink = give(a, "ziqiao__jink", Card.Diamond, 3)
    local bCard = give(b, "ziqiao__slash", Card.Club, 5)
    local aa = give(cy, "ziqiao__archery_attack", Card.Spade, 1)
    local aHp, bHp = a.hp, b.hp
    local lingrenTriggers = 0
    skill_test.withSkillRequests(room, LINGREN, {
      askToChoosePlayers = function()
        lingrenTriggers = lingrenTriggers + 1
        return { a }
      end,
      askToChooseCards = function() return { aHeartSlash.id, aDiamJink.id } end,
      askToCards = function() return { dieHeartJink.id } end,
    }, function()
      FkTest.setNextReplies(a, { "__cancel" })
      FkTest.setNextReplies(b, { "__cancel" })
      room:useCard { from = cy, tos = { a, b }, card = aa }
    end)
    lu.assertEquals(lingrenTriggers, 1, "多目标伤害牌只于首次指定目标后发动一次凌人")
    lu.assertEquals(a.hp, aHp - 2, "同花色令万箭齐发对甲伤害+1")
    lu.assertEquals(b.hp, bHp - 1, "乙不受凌人加伤")
    lu.assertTrue(table.contains(cy:getCardIds("h"), aDiamJink.id), "同牌名获得甲的方块闪")
    lu.assertNotNil(bCard)
  end)
end

function Testziqiao_sp_batch03:testJin088SimaxuanQimeiAndKuaijian()
  local room = support.initBlankZiqiaoRoom { "jin", "wei", "shu", "wu", "han", "qun", "wei", "shu" }
  local smx, a, b = table.unpack(room.players, 1, 3)
  local QIMEI, KUAIJIAN = "ziqiao__skill_jin088_1", "ziqiao__skill_jin088_2"

  inRoom(function()
    skill_test.installDualGenerals(room, smx, {
      main = "ziqiao_heg__jin088", deputy = "ziqiao_test__jin_2", kingdom = "jin", hp = 3,
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 准备阶段选甲齐眉 -> 双方显示「齐眉」，乙无标记
    for i = 1, 2 do give(smx, "ziqiao__jink", Card.Spade, i) end
    for i = 1, 3 do give(a, "ziqiao__jink", Card.Club, i) end
    a.hp = 2
    smx.hp = 3
    skill_test.withSkillRequests(room, QIMEI, {
      askToChoosePlayers = function() return { a } end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = smx, reason = "game_rule", phase = Player.Start }):exec()
    end)
    local partnerSeat, ownerSeat = Fk:translate("seat#" .. a.seat), Fk:translate("seat#" .. smx.seat)
    local function assertQimei(player, mark, pairedSeat, handDone, hpDone)
      local status = statusEntry(player, mark)
      lu.assertEquals(status.value, pairedSeat)
      lu.assertEquals(status.tooltipLines[2], { label = "本回合手牌：", value = handDone and "已触发" or "可触发", tone = handDone and "loss" or "gain" })
      lu.assertEquals(status.tooltipLines[3], { label = "体力：", value = hpDone and "已触发" or "可触发", tone = hpDone and "loss" or "gain" })
    end
    assertQimei(smx, SP.QIMEI_PARTNER, partnerSeat, false, false)
    assertQimei(a, SP.QIMEI_OWNER, ownerSeat, false, false)
    lu.assertStrContains(statusEntry(smx, SP.QIMEI_PARTNER).description, partnerSeat)
    lu.assertEquals(statusEntry(a, SP.QIMEI_OWNER).description, statusEntry(smx, SP.QIMEI_PARTNER).description)
    lu.assertStrContains(statusEntry(a, SP.QIMEI_OWNER).description, "直到" .. ownerSeat .. "下回合开始")
    lu.assertNil(statusEntry(b, SP.QIMEI_OWNER))

    -- 司马萱摸至 3 张追平甲 -> 甲摸 1 至 4；同回合甲再弃 1 回 3 -> 手牌项共用已用完，司马萱不摸
    smx:drawCards(1, "test")
    lu.assertEquals(a:getHandcardNum(), 4, "司马萱手牌追平甲，甲摸1张至4")
    assertQimei(smx, SP.QIMEI_PARTNER, partnerSeat, true, false)
    assertQimei(a, SP.QIMEI_OWNER, ownerSeat, true, false)
    room:throwCard({ a:getCardIds("h")[1] }, "test", a, a)
    lu.assertEquals(smx:getHandcardNum(), 3, "本回合手牌项共用次数已用完，司马萱不再摸")

    -- 甲从 2 血回至 3 血追平司马萱 -> 体力项仍可触发，司马萱摸 1 张至 4
    room:recover { who = a, num = 1, recoverBy = a, skillName = "test" }
    lu.assertEquals(smx:getHandcardNum(), 4, "甲体力追平司马萱，司马萱摸1张")
    assertQimei(smx, SP.QIMEI_PARTNER, partnerSeat, true, true)
    lu.assertTrue(SkillStatus.watches(SP.QIMEI_HAND_DONE))
    lu.assertTrue(SkillStatus.watches(SP.QIMEI_HP_DONE))
    client_room.run(room, function(clients)
      local target = table.find(clients, function(who) return who.id == a.id end)
      assertQimei(target, SP.QIMEI_OWNER, ownerSeat, true, true)
    end)

    -- 2. 快剑选项 1（摸2、阶段末失1血）：阶段中显示「快剑 失去体力」，阶段末失血并清除
    local seenDrawStatus, seenRecoverStatus
    local hpBefore = smx.hp
    local handBefore = smx:getHandcardNum()
    skill_test.withSkillRequests(room, KUAIJIAN, {
      askToChoice = function() return "ziqiao__skill_jin088_2_draw" end,
    }, function()
      local spy = fk.CreateSkill { name = "#test_sp_kuaijian_spy1" }
      spy:addEffect(fk.EventPhaseProceeding, {
        global = true,
        can_refresh = function(self, event, target, player, data)
          return target == smx and player == smx and data.phase == Player.Play
        end,
        on_refresh = function()
          local st = statusEntry(smx, SP.KUAIJIAN_MARK)
          seenDrawStatus = st and st.value
        end,
      })
      local inst = spy:createSkill()
      Fk.skills[inst.name] = inst
      room:addSkill(inst)
      GameEvent.Phase:create(PhaseData:new { who = smx, reason = "game_rule", phase = Player.Play }):exec()
    end)
    lu.assertEquals(seenDrawStatus, "失去体力")
    lu.assertEquals(smx:getHandcardNum(), handBefore + 2)
    lu.assertEquals(smx.hp, hpBefore - 1, "阶段结束失去1点体力")
    lu.assertNil(statusEntry(smx, SP.KUAIJIAN_MARK))

    -- 快剑选项 2（回1、阶段末弃2）：显示「快剑 弃置两张」，阶段末弃2并清除
    local handBefore2 = smx:getHandcardNum()
    skill_test.withSkillRequests(room, KUAIJIAN, {
      askToChoice = function() return "ziqiao__skill_jin088_2_recover" end,
      askToDiscard = function(self, who, params)
        local ids = table.slice(who:getCardIds("h"), 1, 3)
        if not params.skip then self:throwCard(ids, params.skill_name, who, who) end
        return ids
      end,
    }, function()
      local spy2 = fk.CreateSkill { name = "#test_sp_kuaijian_spy2" }
      spy2:addEffect(fk.EventPhaseProceeding, {
        global = true,
        can_refresh = function(self, event, target, player, data)
          return target == smx and player == smx and data.phase == Player.Play
        end,
        on_refresh = function()
          local st = statusEntry(smx, SP.KUAIJIAN_MARK)
          seenRecoverStatus = st and st.value
        end,
      })
      local inst2 = spy2:createSkill()
      Fk.skills[inst2.name] = inst2
      room:addSkill(inst2)
      GameEvent.Phase:create(PhaseData:new { who = smx, reason = "game_rule", phase = Player.Play }):exec()
    end)
    lu.assertEquals(seenRecoverStatus, "弃牌")
    lu.assertEquals(smx.hp, hpBefore, "回复1点体力")
    lu.assertEquals(smx:getHandcardNum(), handBefore2 - 2, "阶段末弃置2张")
    lu.assertNil(statusEntry(smx, SP.KUAIJIAN_MARK))

    -- 3. 司马萱下回合开始清除旧齐眉配对，改选乙后转移至乙
    skill_test.withSkillRequests(room, QIMEI, {
      askToChoosePlayers = function() return { b } end,
    }, function()
      GameEvent.Turn:create(TurnData:new(smx, "game_rule", { Player.Start })):exec()
    end)
    lu.assertNil(statusEntry(a, SP.QIMEI_OWNER), "旧配对甲标记清除")
    assertQimei(b, SP.QIMEI_OWNER, ownerSeat, false, false)
  end)
end

function Testziqiao_sp_batch03:testJin035RenkaiQinkeAndPengzheng()
  local room = support.initBlankZiqiaoRoom { "jin", "jin", "wei", "shu", "wu", "han", "qun", "wei" }
  local rk, ally, enemy = table.unpack(room.players, 1, 3)
  local QINKE, PENGZHENG = "ziqiao__skill_jin035_1", "ziqiao__skill_jin035_2"

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, rk, {
      main = "ziqiao_heg__jin035", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 勤恪：在甲（enemy）回合，任恺首次打出红桃【闪】并重铸一张基本牌，选令甲手牌上限 +1 ->
    -- 甲显示「勤恪 +1」，任恺无标记；同回合再用红桃牌不触发
    room.current = enemy
    local rkJink = give(rk, "ziqiao__jink", Card.Heart, 2)
    local rkRecast = give(rk, "ziqiao__slash", Card.Club, 3)
    local slash = give(enemy, "ziqiao__slash", Card.Spade, 7)
    skill_test.withSkillRequests(room, QINKE, {
      askToCards = function() return { rkRecast.id } end,
      askToSkillInvoke = function() return true end,
    }, function()
      FkTest.setNextReplies(rk, { FkTest.ReplyCard(rkJink, {}) })
      room:useCard { from = enemy, tos = { rk }, card = slash }
    end)
    lu.assertEquals(enemy:getMark(SP.QINKE_MARK), 1)
    lu.assertEquals(enemy:getMaxCards(), enemy.hp + 1)
    lu.assertNil(statusEntry(enemy, SP.QINKE_MARK))
    lu.assertStrContains(statusEntry(enemy, "hand_limit").description, "勤恪 +1")
    lu.assertNil(statusEntry(rk, "hand_limit"))
    lu.assertEquals(statusEntry(rk, "card_count").value, "♥")
    lu.assertStrContains(statusEntry(rk, "card_count").description, "〖勤恪〗")

    -- 同回合再用红桃牌不再触发勤恪
    local qinkeAsked = false
    local rkHeart2 = give(rk, "ziqiao__peach", Card.Heart, 6)
    rk.hp = 2
    skill_test.withSkillRequests(room, QINKE, {
      askToCards = function() qinkeAsked = true; return {} end,
    }, function()
      room:useCard { from = rk, tos = { rk }, card = rkHeart2 }
    end)
    lu.assertFalse(qinkeAsked, "同回合已用过红桃后不再触发勤恪")
    lu.assertEquals(statusEntry(rk, "card_count").value, "♥")

    -- 2. 朋争：任恺属于大势力晋（2人）且未横置，用锦囊当【勠力同心】使自己横置 -> 可对小势力未横置的 enemy 造成 1 点伤害
    room.current = rk
    rk.phase = Player.Play
    clearCards(rk)
    local trick = give(rk, "ziqiao__duel", Card.Club, 1)
    local enemyHp = enemy.hp
    lu.assertFalse(rk.chained)
    skill_test.withSkillRequests(room, PENGZHENG, {
      askToChoosePlayers = function(_, _, params)
        lu.assertFalse(table.contains(params.targets, rk), "已横置的任恺不在未横置目标中")
        lu.assertTrue(table.contains(params.targets, enemy))
        return { enemy }
      end,
    }, function()
      useActive(room, rk, PENGZHENG, { rk, ally }, { trick.id })
    end)
    lu.assertTrue(rk.chained, "勠力同心应令未横置的大势力任恺横置")
    lu.assertEquals(enemy.hp, enemyHp - 1, "因朋争横置后对未横置的甲造成1点伤害")

    -- 若任恺原本已横置，再发动朋争摸牌但不触发后续伤害
    rk:setSkillUseHistory(PENGZHENG, 0, Player.HistoryPhase)
    local trick2 = give(rk, "ziqiao__duel", Card.Diamond, 1)
    local secondDamageAsked = false
    skill_test.withSkillRequests(room, PENGZHENG, {
      askToChoosePlayers = function() secondDamageAsked = true; return { enemy } end,
    }, function()
      useActive(room, rk, PENGZHENG, { rk, ally }, { trick2.id })
    end)
    lu.assertFalse(secondDamageAsked, "原本已横置发动朋争不触发后续伤害")
  end)
end

function Testziqiao_sp_batch03:testWu088ZhouyiZhukouDuannianAndXinghuo()
  local room = support.initBlankZiqiaoRoom { "wu", "wei", "shu", "han", "qun", "jin", "wei", "shu" }
  local zy, a, b = table.unpack(room.players, 1, 3)
  local ZHUKOU, DUANNIAN, XINGHUO = "ziqiao__skill_wu088_1", "ziqiao__skill_wu088_2", "ziqiao__skill_wu088_3"

  inRoom(function()
    skill_test.installDualGenerals(room, zy, {
      main = "ziqiao_heg__wu088", deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = zy
    zy.phase = Player.Play

    -- 1. 逐寇：在真实回合内先用 1 装备 + 1 杀首次造成伤害 -> 计数 1 -> 2，摸 2 张后计数隐藏；同回合再造伤不再触发
    local bow = give(zy, "ziqiao__crossbow", Card.Club, 1)
    local slash1 = give(zy, "ziqiao__slash", Card.Spade, 7)
    local slash2 = give(zy, "ziqiao__slash", Card.Spade, 8)
    local handBefore, handAfterFirst, zhukouAgain, countAfterBow, statusAfterFirst = nil, nil, false, nil, nil
    local zhukouCalls = 0
    local savedTrigger = room.logic.trigger
    room.logic.trigger = function(self, event, target, data, refreshOnly)
      local r1, r2 = savedTrigger(self, event, target, data, refreshOnly)
      if event == fk.CardUseFinished and not refreshOnly and target == zy and data and data.card then
        if data.card.id == bow.id then
          countAfterBow = statusEntry(zy, "card_count") and statusEntry(zy, "card_count").value or nil
        elseif data.card.id == slash1.id then
          handAfterFirst = zy:getHandcardNum()
          statusAfterFirst = statusEntry(zy, "card_count")
          lu.assertEquals(zy:getMark(SP.ZHUKOU_DRAW), 2)
        end
      end
      return r1, r2
    end
    local ok, err = pcall(function()
      skill_test.withSkillRequests(room, ZHUKOU, {
        askToSkillInvoke = function()
          zhukouCalls = zhukouCalls + 1
          if zhukouCalls == 1 then
            handBefore = zy:getHandcardNum()
            return true
          end
          zhukouAgain = true
          return true
        end,
      }, function()
        FkTest.setNextReplies(zy, {
          { card = bow.id, targets = {} },
          { card = slash1.id, targets = { a.id } },
          { card = slash2.id, targets = { a.id } },
          "",
        })
        FkTest.setNextReplies(a, { "__cancel", "__cancel" })
        GameEvent.Turn:create(TurnData:new(zy, "game_rule", { Player.Play })):exec()
      end)
    end)
    room.logic.trigger = savedTrigger
    if not ok then error(err, 0) end
    lu.assertEquals(countAfterBow, "1", "回合内使用1张装备后逐寇计数应显示1")
    lu.assertEquals(zhukouCalls, 1, "同回合首次造成伤害只触发一次逐寇")
    lu.assertEquals(handAfterFirst, handBefore + 2, "使用2张牌首次造成伤害摸2张")
    lu.assertEquals(zy:getHandcardNum(), handAfterFirst - 1, "第二张杀不再触发逐寇摸牌")
    lu.assertNil(statusAfterFirst, "首次伤害机会结算后逐寇计数应隐藏")
    lu.assertFalse(zhukouAgain, "同回合第二次造成伤害不触发逐寇")

    -- 2. 断念：有 1 张手牌上限 4 -> 出牌阶段结束弃 1 摸至 4；空手仅有装备不触发
    clearCards(zy)
    zy.maxHp = 4
    zy.hp = 2
    give(zy, "ziqiao__jink", Card.Heart, 2)
    skill_test.withSkillRequests(room, DUANNIAN, {
      askToSkillInvoke = function() return true end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = zy, reason = "game_rule", phase = Player.Play }):exec()
    end)
    lu.assertEquals(zy:getHandcardNum(), 4, "断念弃1摸至体力上限4")

    clearCards(zy)
    local eq = room:printCard("ziqiao__crossbow", Card.Club, 2)
    room:moveCardTo(eq, Card.PlayerEquip, zy, fk.ReasonPut, "test")
    local duannianAsked = false
    skill_test.withSkillRequests(room, DUANNIAN, {
      askToSkillInvoke = function() duannianAsked = true; return true end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = zy, reason = "game_rule", phase = Player.Play }):exec()
    end)
    lu.assertFalse(duannianAsked, "空手仅有装备不能发动断念")

    -- 3. 兴火：周夷死亡选甲 -> 甲显示「兴火」，乙无标记；甲火焰伤害+1且不消失，普通伤害与乙对甲火伤不加
    skill_test.withSkillRequests(room, XINGHUO, {
      askToChoosePlayers = function() return { a } end,
    }, function()
      room:killPlayer { who = zy }
    end)
    lu.assertNotNil(statusEntry(a, SP.XINGHUO_MARK))
    lu.assertEquals(statusEntry(a, SP.XINGHUO_MARK).title, "兴火")
    lu.assertNil(statusEntry(b, SP.XINGHUO_MARK))

    local bHp = b.hp
    room:damage { from = a, to = b, damage = 1, damageType = fk.FireDamage }
    lu.assertEquals(b.hp, bHp - 2, "甲造成火焰伤害应+1")
    lu.assertNotNil(statusEntry(a, SP.XINGHUO_MARK), "兴火持续至本局结束")

    local bHp2 = b.hp
    room:damage { from = a, to = b, damage = 1, damageType = fk.NormalDamage }
    lu.assertEquals(b.hp, bHp2 - 1, "甲造成普通伤害不受兴火加成")

    local aHp = a.hp
    room:damage { from = b, to = a, damage = 1, damageType = fk.FireDamage }
    lu.assertEquals(a.hp, aHp - 1, "乙对甲造成火焰伤害不受兴火加成")
  end)
end

function Testziqiao_sp_batch03:testJin044PeixiuTuguoAndTongxing()
  local room = support.initBlankZiqiaoRoom { "jin", "wei", "shu", "wu", "jin", "han", "qun", "wei" }
  -- 8人座次：p1(裴秀,jin) - p2(wei) - p3(shu) - p4(wu) - p5(甲,jin) ...
  -- 裴秀(1)到 p2 距离1，到 p3 距离2，到 p4 距离3；同势力甲(5)到 p2 距离为3
  local px, p2, p3, p4, ally, enemy = table.unpack(room.players, 1, 6)
  local TONGXING = "ziqiao__skill_jin044_2"

  inRoom(function()
    skill_test.installDualGenerals(room, px, {
      main = "ziqiao_heg__jin044", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 图国：裴秀到 p2 距离 1，同势力甲(5)原本到 p2 距离 3，图国令甲到 p2 距离为 1；异势力 enemy 不受影响；p2 到甲不受影响
    lu.assertEquals(px:distanceTo(p2), 1)
    lu.assertEquals(ally:distanceTo(p2), 1, "图国令同势力甲到裴秀距离1的角色距离为1")
    lu.assertEquals(enemy:distanceTo(p2), 4, "异势力不受图国影响")
    lu.assertEquals(p2:distanceTo(ally), 3, "反向距离不受图国影响")
    lu.assertEquals(px:distanceTo(p4), 3)

    -- 2. 通形：甲(p2)在距离1内受伤 -> 摸1交1 -> 进攻距离 −1，到 p4 距离变 2、到 p3 距离变 1；同回合不能再发
    local p2Hand = give(p2, "ziqiao__jink", Card.Spade, 2)
    skill_test.withSkillRequests(room, TONGXING, {
      askToSkillInvoke = function() return true end,
      askToCards = function() return { p2Hand.id } end,
    }, function()
      room:damage { from = enemy, to = p2, damage = 1 }
    end)
    lu.assertNil(statusEntry(px, SP.TONGXING_MARK))
    lu.assertEquals(statusEntry(px, "attack_distance").value, "−1")
    lu.assertNil(statusEntry(px, "defense_distance"))
    lu.assertEquals(px:distanceTo(p4), 2)
    lu.assertEquals(px:distanceTo(p3), 1)
    lu.assertEquals(ally:distanceTo(p3), 1, "裴秀距离修正后图国动态令甲到 p3 也为 1")

    -- 同回合 p3 受伤不能再发
    local sameTurnAsked = false
    skill_test.withSkillRequests(room, TONGXING, {
      askToSkillInvoke = function() sameTurnAsked = true; return true end,
    }, function()
      room:damage { from = enemy, to = p3, damage = 1 }
    end)
    lu.assertFalse(sameTurnAsked, "通形每回合限一次")

    -- 下一回合 p3 受伤再发 -> 进攻距离 −2，到 p4 变 1，p4 到裴秀距离不变；裴秀下回合开始清除恢复 3
    room:clearHistory(Player.HistoryTurn)
    local p3Hand = give(p3, "ziqiao__jink", Card.Club, 3)
    skill_test.withSkillRequests(room, TONGXING, {
      askToSkillInvoke = function() return true end,
      askToCards = function() return { p3Hand.id } end,
    }, function()
      room:damage { from = enemy, to = p3, damage = 1 }
    end)
    lu.assertEquals(statusEntry(px, "attack_distance").value, "−2")
    lu.assertStrContains(statusEntry(px, "attack_distance").description, "通形 −2")
    lu.assertEquals(px:distanceTo(p4), 1)
    lu.assertEquals(p4:distanceTo(px), 3, "反向距离不受通形影响")

    GameEvent.Turn:create(TurnData:new(px, "game_rule", {})):exec()
    lu.assertNil(statusEntry(px, "attack_distance"), "裴秀下回合开始清除通形标记")
    lu.assertEquals(px:distanceTo(p4), 3, "清除后到 p4 距离恢复为 3")
  end)
end

function Testziqiao_sp_batch03:testWei094WanglingMibeiExecuteAndReject()
  local room = support.initBlankZiqiaoRoom { "wei", "shu", "wu", "han", "qun", "jin", "shu", "wu" }
  local wl, rich, target = table.unpack(room.players, 1, 3)
  local MIBEI = "ziqiao__skill_wei094_1"
  local Junling = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.junling"

  inRoom(function()
    skill_test.installDualGenerals(room, wl, {
      main = "ziqiao_heg__wei094", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 执行军令：对方 7 手、王凌 2 手 -> 摸 3 至 5 手
    for i = 1, 7 do give(rich, "ziqiao__jink", Card.Spade, i) end
    for i = 1, 2 do give(wl, "ziqiao__jink", Card.Club, i) end
    local savedAsk = Junling.ask
    Junling.ask = function() return true end
    local ok, err = pcall(function()
      GameEvent.Phase:create(PhaseData:new { who = wl, reason = "game_rule", phase = Player.Start }):exec()
    end)
    Junling.ask = savedAsk
    if not ok then error(err, 0) end
    lu.assertEquals(wl:getHandcardNum(), 5, "执行秘备军令摸牌至对方张数（上限5）")

    -- 2. 拒绝军令：展示红桃【杀】，仅该实体牌带「秘备」标记；
    -- 先用另一张同名黑桃【杀】不触发，使用红桃【杀】时弃1手牌并令该杀多结算一次（造成2次结算）
    clearCards(wl)
    local heartSlash = give(wl, "ziqiao__slash", Card.Heart, 7)
    local spadeSlash = give(wl, "ziqiao__slash", Card.Spade, 7)
    local costCard = give(wl, "ziqiao__jink", Card.Diamond, 3)
    Junling.ask = function() return false end
    ok, err = pcall(function()
      skill_test.withSkillRequests(room, MIBEI, {
        askToCards = function() return { heartSlash.id } end,
      }, function()
        GameEvent.Phase:create(PhaseData:new { who = wl, reason = "game_rule", phase = Player.Start }):exec()
      end)
    end)
    Junling.ask = savedAsk
    if not ok then error(err, 0) end

    lu.assertEquals(heartSlash:getMark(SP.MIBEI_CARD_MARK), 1, "展示的实体牌显示秘备标记")
    lu.assertEquals(spadeSlash:getMark(SP.MIBEI_CARD_MARK), 0, "另一张同名杀无秘备标记")

    -- 先用普通黑桃杀：不触发秘备弃牌，仅结算 1 次
    local tHp = target.hp
    FkTest.setNextReplies(target, { "__cancel" })
    room:useCard { from = wl, tos = { target }, card = spadeSlash }
    lu.assertEquals(target.hp, tHp - 1)
    lu.assertTrue(table.contains(wl:getCardIds("h"), costCard.id), "使用另一张同名杀不触发秘备弃牌")

    -- 再用标记的红桃杀：弃 costCard 并多结算 1 次（共 2 次结算，target 掉 2 血）
    local tHp2 = target.hp
    skill_test.withSkillRequests(room, MIBEI, {
      askToDiscard = function(self, who, params)
        if not params.skip then self:throwCard({ costCard.id }, params.skill_name, who, who) end
        return { costCard.id }
      end,
    }, function()
      FkTest.setNextReplies(target, { "__cancel", "__cancel" })
      room:useCard { from = wl, tos = { target }, card = heartSlash }
    end)
    lu.assertEquals(target.hp, tHp2 - 2, "使用秘备展示牌应多结算一次共造成2点伤害")
    lu.assertFalse(table.contains(wl:getCardIds("h"), costCard.id))
  end)
end

function Testziqiao_sp_batch03:testJin043DengaiTuntianMainJixiAndDeputyZiliang()
  local room = support.initBlankZiqiaoRoom { "jin", "jin", "wei", "shu", "wu", "han", "qun", "wei" }
  local da, ally, p3, p4 = table.unpack(room.players, 1, 4)
  local TUNTIAN, JIXI, ZILIANG = "ziqiao__skill_jin043_1", "ziqiao__skill_jin043_2", "ziqiao__skill_jin043_3"

  -- 1. 晋邓艾作主将：配将体力贡献由 2 减至 1.5（配 1.5 副将 3 血无余鱼；配 2.0 副将 3 血余 1 鱼）；作副将仍按 2.0 计
  lu.assertEquals(PairHp.max_hp("ziqiao_heg__jin043", "ziqiao_heg__jin088"), 3,
    "晋邓艾主将急袭☯-1（1.5）配1.5副将上限应为3")
  lu.assertEquals(PairHp.half_left("ziqiao_heg__jin043", "ziqiao_heg__jin088"), 0,
    "晋邓艾主将（1.5）配1.5副将应无余鱼")
  lu.assertEquals(PairHp.max_hp("ziqiao_heg__jin043", "ziqiao_test__jin_2"), 3,
    "晋邓艾主将（1.5）配2.0副将上限应为3")
  lu.assertEquals(PairHp.half_left("ziqiao_heg__jin043", "ziqiao_test__jin_2"), 1,
    "晋邓艾主将（1.5）配2.0副将应有1枚余鱼")
  lu.assertEquals(PairHp.max_hp("ziqiao_test__jin_2", "ziqiao_heg__jin043"), 4,
    "晋邓艾作副将贡献仍为2.0，配2.0主将上限为4")
  inRoom(function()
    skill_test.installDualGenerals(room, da, {
      main = "ziqiao_heg__jin043", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    lu.assertTrue(da:hasSkill(JIXI), "主将位拥有急袭")
    lu.assertFalse(da:hasSkill(ZILIANG), "主将位不拥有副将技资粮")

    -- 回合外失牌判定：红桃获得不置田，黑桃置田并减距
    room.current = p3
    da.phase = Player.NotActive
    local distBefore = da:distanceTo(p3)
    local judgeHeart = room:printCard("ziqiao__peach", Card.Heart, 5)
    local judgeSpade = room:printCard("ziqiao__jink", Card.Spade, 6)
    room:moveCards({ ids = { judgeSpade.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })
    room:moveCards({ ids = { judgeHeart.id }, toArea = Card.DrawPile, moveReason = fk.ReasonPut, drawPilePosition = 1 })

    local drop1 = give(da, "ziqiao__jink", Card.Club, 1)
    skill_test.withSkillRequests(room, TUNTIAN, {
      askToSkillInvoke = function() return true end,
    }, function()
      room:throwCard({ drop1.id }, "test", da, p3)
    end)
    lu.assertTrue(table.contains(da:getCardIds("h"), judgeHeart.id), "屯田判红桃获得判定牌")
    lu.assertEquals(#da:getPile(SP.TIAN_PILE), 0)

    local drop2 = give(da, "ziqiao__jink", Card.Club, 2)
    skill_test.withSkillRequests(room, TUNTIAN, {
      askToSkillInvoke = function() return true end,
    }, function()
      room:throwCard({ drop2.id }, "test", da, p3)
    end)
    lu.assertEquals(#da:getPile(SP.TIAN_PILE), 1, "屯田判黑桃置为田")
    local attack = statusEntry(da, "attack_distance")
    lu.assertStrContains(attack.description, "屯田 −1")
    lu.assertEquals(attack.tooltipLines[1], { label = "屯田 ", value = "−1", tone = "gain" })
    lu.assertEquals(da:distanceTo(p3), distBefore - 1, "有1张田时邓艾到他人距离-1")
    lu.assertEquals(p3:distanceTo(da), distBefore, "他人到邓艾距离不变")

    -- 主将急袭：一张田当【逐近弃远】<助战→执行两项>；目标距离 1 仅有一张牌，
    -- 助战成功后必须先弃去该牌，不能收入手牌！
    room.current = da
    da.phase = Player.Play
    clearCards(p3)
    clearCards(ally)
    local p3Only = give(p3, "ziqiao__peach", Card.Heart, 9)
    local allySupport = give(ally, "ziqiao__duel", Card.Club, 1)
    local tianId = da:getPile(SP.TIAN_PILE)[1]
    local useData = useActive(room, da, JIXI, { p3 }, { tianId }, nil, {})
    lu.assertNotNil(useData)
    FkTest.setNextReplies(ally, { { card = { skill = "discard_skill", subcards = { allySupport.id } } } })
    skill_test.withSkillRequests(room, "ziqiao__chasing_near_skill", {
      askToChooseCard = function() return p3Only.id end,
    }, function()
      room:useCard(useData)
    end)
    lu.assertEquals(room:getCardArea(p3Only), Card.DiscardPile,
      "助战执行两项须先弃去目标唯一牌，不能收入手牌")
    lu.assertFalse(table.contains(da:getCardIds("h"), p3Only.id))
  end)

  -- 2. 晋邓艾作副将：拥有资粮（不拥有急袭），同势力队友与自己受伤均可将田交给受伤者
  inRoom(function()
    skill_test.installDualGenerals(room, da, {
      main = "ziqiao_test__jin_1", deputy = "ziqiao_heg__jin043", kingdom = "jin",
    })
    lu.assertFalse(da:hasSkill(JIXI), "副将位不拥有主将技急袭")
    lu.assertTrue(da:hasSkill(ZILIANG), "副将位拥有资粮")

    local t1 = room:printCard("ziqiao__jink", Card.Spade, 2)
    local t2 = room:printCard("ziqiao__jink", Card.Club, 3)
    da:addToPile(SP.TIAN_PILE, { t1.id, t2.id }, true, TUNTIAN)
    lu.assertEquals(#da:getPile(SP.TIAN_PILE), 2)

    clearCards(ally)
    skill_test.withSkillRequests(room, ZILIANG, {
      askToCards = function() return { t1.id } end,
    }, function()
      room:damage { from = p4, to = ally, damage = 1 }
    end)
    lu.assertTrue(table.contains(ally:getCardIds("h"), t1.id), "资粮将1张田交给受伤队友")
    lu.assertEquals(#da:getPile(SP.TIAN_PILE), 1)

    -- 邓艾自己受伤也可将田收进手牌
    clearCards(da)
    skill_test.withSkillRequests(room, ZILIANG, {
      askToCards = function() return { t2.id } end,
    }, function()
      room:damage { from = p4, to = da, damage = 1 }
    end)
    lu.assertTrue(table.contains(da:getCardIds("h"), t2.id), "邓艾自己受伤也属同势力，可将田收入手牌")
    lu.assertEquals(#da:getPile(SP.TIAN_PILE), 0)
  end)
end

return { name = "ziqiao_sp_batch03" }
