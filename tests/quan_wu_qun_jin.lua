-- 六势力权包回归（下）：吴/群/晋六将与偏将胡车儿（限一）。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")

local H = require "packages.hegemony.util"
local Junling = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.junling"
local SkillStatus = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Duanchang = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.qun_duanchang"

local function room() return FkTest.room end
local function p(n) return FkTest.room.players[n] end
local function inRoom(fn)
  local ret
  FkTest.runInRoom(function() ret = fn() end)
  return ret
end

local function clearAllZones(player)
  for _, zone in ipairs({ "h", "e", "j" }) do
    local ids = player:getCardIds(zone)
    if #ids > 0 then
      room():moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
    end
  end
end

local function give(player, name, suit, number)
  local card
  inRoom(function()
    card = room():printCard(name, suit or Card.Spade, number or 7)
    room():obtainCard(player, card, false, fk.ReasonJustMove)
  end)
  return card
end

local function equip(player, name, suit, number)
  local card
  inRoom(function()
    card = room():printCard(name, suit or Card.Spade, number or 7)
    room():moveCardTo(card, Card.PlayerEquip, player, fk.ReasonJustMove, "test", nil, true)
  end)
  return card
end

local function prepareRoom(kingdoms)
  Fk.currentResponsePattern = nil
  local r = support.initZiqiaoRoom()
  inRoom(function()
    skill_test.installBlankGenerals(r, kingdoms or { "wu", "wu", "qun", "qun", "jin", "jin", "han", "wei" })
    for _, pl in ipairs(r.players) do
      clearAllZones(pl)
    end
    r.current = r.players[1]
    r:setBanner("RoundCount", 1)
  end)
  return r
end

Testziqiao_quan_wu_qun_jin = {
  setup = function() prepareRoom() end,
  tearDown = function()
    Fk.currentResponsePattern = nil
    support.clearRoom()
  end,
}

function Testziqiao_quan_wu_qun_jin:testWu019LukangJueyanAndKeshou()
  local lukang, enemy = p(1), p(7)
  inRoom(function()
    skill_test.installDualGenerals(room(), lukang, { main = "ziqiao_heg__wu019", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    room().current = lukang
    lukang.phase = Player.Start
  end)
  -- 给陆抗判定区塞一张【乐不思蜀】测试决堰选判定区牌当冰杀
  local ind
  inRoom(function()
    ind = room():printCard("ziqiao__indulgence", Card.Heart, 6)
    room():moveCardTo(ind, Card.PlayerJudge, lukang, fk.ReasonJustMove, "test", nil, true)
  end)
  local baseRange = lukang:getAttackRange()
  skill_test.withSkillRequests(room(), "ziqiao__skill_wu019_1", {
    askToSkillInvoke = function() return true end,
    askToChooseCard = function() return ind.id end,
    askToChoosePlayers = function() return { enemy } end,
    askToCustomDialog = function(_, _, params)
      local prop = params.component.prop
      lu.assertEquals(prop.thirdStat, "range")
      lu.assertFalse(prop.cancelable)
      lu.assertEquals(#prop.options, 10)
      for _, opt in ipairs(prop.options) do
        lu.assertTrue(opt.draw >= 0 and opt.slash >= 0 and opt.range >= 0)
        lu.assertEquals(opt.draw + opt.slash + opt.range, 3)
      end
      return { draw = 1, slash = 1, range = 1 }
    end,
    askToUseCard = function() return nil end, -- 不出闪
  }, function()
    inRoom(function()
      room().logic:trigger(fk.EventPhaseStart, lukang, {})
    end)
  end)
  lu.assertEquals(#lukang:getCardIds("j"), 0, "判定区牌已被当冰杀用出")
  lu.assertEquals(lukang:getMark(Quan.JUEYAN_DRAW_MARK), 1)
  lu.assertEquals(lukang:getMark(Quan.JUEYAN_SLASH_MARK), 1)
  lu.assertEquals(lukang:getMark(Quan.JUEYAN_RANGE_MARK), 1)
  lu.assertEquals(lukang:getAttackRange(), baseRange + 1, "决堰攻击范围+1应生效")
  local slashMax = inRoom(function()
    return Fk.skills["slash_skill"]:getMaxUseTime(lukang, Player.HistoryPhase, Fk:cloneCard("ziqiao__slash"))
  end)
  lu.assertEquals(slashMax, 2, "决堰出杀次数+1应生效")
  local states = SkillStatus.forPlayer(lukang)
  lu.assertNil(table.find(states, function(s) return s.id == Quan.JUEYAN_DRAW_MARK end))
  local draw = table.find(states, function(s) return s.id == "draw_count" end)
  lu.assertEquals(draw.value, "3")
  lu.assertEquals(draw.description, "默认摸牌数 2\n决堰 +1")
  lu.assertNil(table.find(states, function(s) return s.id == Quan.JUEYAN_SLASH_MARK end))
  local slash = table.find(states, function(s) return s.id == "slash_count" end)
  lu.assertEquals(slash.value, "0/2")
  lu.assertEquals(slash.description, "用杀次数 0\n决堰 上限+1")
  lu.assertNil(table.find(states, function(s) return s.id == Quan.JUEYAN_RANGE_MARK end))
  local range = table.find(states, function(s) return s.id == "attack_range" end)
  lu.assertEquals(range.value, tostring(baseRange + 1))
  lu.assertEquals(range.description, "默认攻击范围 " .. baseRange .. "\n决堰 +1")

  -- 恪守：限使用不限打出；孤军（本势力仅存活自己 1 人）应变在 0 鱼时获得 1 鱼，有鱼时可消耗 1 鱼摸 1 牌
  inRoom(function()
    -- 将 p(2) 改为汉势力，使陆抗成为吴势力唯一存活角色（满足孤军条件）
    p(2).kingdom = "han"
    room():setPlayerProperty(p(2), "kingdom", "han")
  end)
  local keshou = assert(Fk.skills["ziqiao__skill_wu019_2"])
  local k1 = give(lukang, "ziqiao__slash", Card.Spade, 2)
  local k2 = give(lukang, "ziqiao__slash", Card.Club, 3)
  Fk.currentResponsePattern = "jink"
  lu.assertFalse(keshou:enabledAtResponse(lukang, true), "恪守仅限使用，不可用于纯打出响应")
  lu.assertTrue(keshou:enabledAtResponse(lukang, false), "恪守可用于使用【闪】窗口")
  local jinkCard = keshou:viewAs(lukang, { k1.id, k2.id })
  lu.assertNotNil(jinkCard)
  lu.assertEquals(jinkCard.name, "ziqiao__jink")
  -- 使用该转化闪响应【杀】（带真实 toCard）且此时孤军 -> 触发 ziqiao_keshou_yinyangfish 获得1枚阴阳鱼
  inRoom(function()
    room():setPlayerMark(lukang, "@!!yinyangfish", 0)
    room():useCard { from = lukang, tos = {}, toCard = Fk:cloneCard("ziqiao__slash"), card = jinkCard }
  end)
  lu.assertEquals(lukang:getMark("@!!yinyangfish"), 1, "孤军恪守0鱼时应获得1枚阴阳鱼")

  -- 已有1枚阴阳鱼时再孤军使用恪守（响应无懈可击），选择消耗阴阳鱼摸1牌
  local k3 = give(lukang, "ziqiao__slash", Card.Heart, 4)
  local k4 = give(lukang, "ziqiao__slash", Card.Diamond, 5)
  Fk.currentResponsePattern = "nullification"
  local nullCard = keshou:viewAs(lukang, { k3.id, k4.id })
  lu.assertNotNil(nullCard)
  lu.assertEquals(nullCard.name, "ziqiao__nullification")
  skill_test.withSkillRequests(room(), "ziqiao__skill_wu019_2", {
    askToOptions = function() return { "#ziqiao__skill_wu019_2-consume-draw" } end,
  }, function()
    inRoom(function()
      room():useCard { from = lukang, tos = {}, toCard = Fk:cloneCard("ziqiao__dismantlement"), card = nullCard }
    end)
  end)
  Fk.currentResponsePattern = nil
  lu.assertEquals(lukang:getMark("@!!yinyangfish"), 0, "消耗阴阳鱼后标记归零")
  lu.assertEquals(lukang:getHandcardNum(), 1, "消耗阴阳鱼摸1牌生效")
end

local function checkKeshouWithCargo(pattern, cargoCount, incoming)
  local lukang, attacker = p(1), p(2)
  local skillName = "ziqiao__skill_wu019_2"
  inRoom(function()
    skill_test.installDualGenerals(room(), lukang, { main = "ziqiao_heg__wu019", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    room().current, attacker.phase = attacker, Player.Play
  end)
  local ox = equip(lukang, "ziqiao__wooden_ox", Card.Diamond, 5)
  local first = give(lukang, "ziqiao__peach", Card.Heart, 3).id
  local second = give(lukang, "ziqiao__analeptic", Card.Club, 6).id
  inRoom(function()
    lukang:addToPile("$sa_carriage", cargoCount == 2 and { first, second } or { second }, false, "ziqiao__wooden_ox_skill")
  end)

  local reply
  client_room.run(room(), function(clients)
    local board = Fk:getBoardGame(room():getSettings("gameMode"))
    local client = board.client_klass:new(ClientInstance.client)
    local handler = client.request_handlers.AskForUseCard:new(clients[lukang.seat], { nil, pattern, "", true, {} })
    Fk.currentResponsePattern = pattern
    handler:setup()
    lu.assertTrue(handler:skillButtonValidity(skillName))
    handler:selectSkill(skillName, { selected = true })
    local items = handler.scene:getAllItems("CardItem")
    for _, id in ipairs({ first, second }) do
      lu.assertNotNil(items[id], "恪守应展开可用的辎")
      if not items[id].selected then handler:update("CardItem", id, "click", { selected = true }) end
    end
    lu.assertItemsEquals(handler.pendings, { first, second })
    lu.assertTrue(handler:feasible())
    local notify = ClientInstance.notifyUI
    ClientInstance.notifyUI = function(_, command, data)
      if command == "ReplyToServer" then reply = data end
    end
    local ok, err = pcall(function() handler:doOKButton() end)
    ClientInstance.notifyUI = notify
    assert(ok, err)
    handler:_finish()
  end)
  lu.assertNotNil(reply)
  local hp = lukang.hp
  FkTest.setNextReplies(lukang, { reply })
  inRoom(function()
    room():useCard { from = attacker, tos = { lukang }, card = Fk:cloneCard(incoming) }
  end)
  lu.assertEquals(lukang.hp, hp, "转化牌应实际抵消来牌")
  lu.assertEquals(room():getCardArea(first), Card.DiscardPile)
  lu.assertEquals(room():getCardArea(second), Card.DiscardPile)
  lu.assertEquals(lukang:getPile("$sa_carriage"), {})
  lu.assertEquals(lukang:getCardIds("e"), { ox.id })
end

function Testziqiao_quan_wu_qun_jin:testKeshouJinkWithTwoCargo()
  checkKeshouWithCargo("jink", 2, "ziqiao__slash")
end

function Testziqiao_quan_wu_qun_jin:testKeshouNullificationWithHandAndCargo()
  checkKeshouWithCargo("nullification", 1, "ziqiao__duel")
end

function Testziqiao_quan_wu_qun_jin:testWu024WuguotaiBuyiAndGanlu()
  local wuguotai, wuAlly, caojie = p(1), p(2), p(7)
  inRoom(function()
    skill_test.installDualGenerals(room(), wuguotai, { main = "ziqiao_heg__wu024", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    skill_test.installDualGenerals(room(), wuAlly, { main = "ziqiao_heg__wu009", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    skill_test.installDualGenerals(room(), caojie, { main = "ziqiao_heg__han021", deputy = "ziqiao_test__han_2", kingdom = "han" })
  end)

  -- 补益：同势力角色脱离濒死（含自伤来源），发起军令不执行 -> 回复1血
  local origAsk = Junling.ask
  local junlingTargetId
  Junling.ask = function(from, to)
    junlingTargetId = to.id
    return false
  end
  inRoom(function()
    room():loseHp(wuAlly, wuAlly.hp - 1, "test") -- 剩 1 血
  end)
  skill_test.withSkillRequests(room(), "ziqiao__skill_wu024_1", {
    askToSkillInvoke = function() return true end,
  }, function()
    inRoom(function()
      -- 构造已脱离濒死的 AfterDying 事件（hp=1，damage.from = wuAlly 自伤）
      room().logic:trigger(fk.AfterDying, wuAlly, {
        who = wuAlly,
        damage = { from = wuAlly, to = wuAlly, damage = 1 },
      })
    end)
  end)
  Junling.ask = origAsk
  lu.assertEquals(junlingTargetId, wuAlly.id, "补益允许对自伤来源发起军令")
  lu.assertEquals(wuAlly.hp, 2, "补益不执行军令应令濒死角色回复1点体力")

  -- 甘露：装备数差<=已损体力值；与曹节【守玺】及废除栏位联动
  inRoom(function()
    room():loseHp(wuguotai, 1, "test") -- lostHp = 1
    room().current = wuguotai
    wuguotai.phase = Player.Play
  end)
  local eqA1 = equip(caojie, "ziqiao__crossbow", Card.Spade, 1)
  local eqA2 = equip(caojie, "ziqiao__chitu", Card.Heart, 5)
  local eqB1 = equip(wuAlly, "ziqiao__zhuahuangfeidian", Card.Diamond, 13)
  local cjSpade = give(caojie, "ziqiao__slash", Card.Spade, 9)
  local ganlu = assert(Fk.skills["ziqiao__skill_wu024_2"])

  -- 客户端校验：|2 - 1| = 1 <= lostHp(1) 合法
  client_room.run(room(), function(clients)
    local me = clients[1]
    lu.assertTrue(ganlu:canUse(me))
    lu.assertTrue(ganlu:targetFilter(me, clients[7], {}))
    lu.assertTrue(ganlu:targetFilter(me, clients[2], { clients[7] }))
  end)

  -- 甘露结算中，曹节弃黑桃发动【守玺】防住黑桃诸葛连弩离开，其余两件正常互换
  skill_test.withSkillRequests(room(), "ziqiao__skill_han021_1", {
    askToDiscard = function(self, who, params)
      if params.pattern == ".|.|spade" then
        self:throwCard({ cjSpade.id }, params.skill_name, who, who)
        return { cjSpade.id }
      end
      return {}
    end,
  }, function()
    inRoom(function()
      room():useSkill(wuguotai, ganlu, function()
        ganlu:onUse(room(), { from = wuguotai, cards = {}, tos = { caojie, wuAlly } })
      end, { from = wuguotai, cards = {}, tos = { caojie, wuAlly } })
    end)
  end)
  lu.assertTrue(table.contains(caojie:getCardIds("e"), eqA1.id), "被守玺防止的装备应留在曹节装备区")
  lu.assertTrue(table.contains(caojie:getCardIds("e"), eqB1.id), "对方装备应换入曹节装备区")
  lu.assertTrue(table.contains(wuAlly:getCardIds("e"), eqA2.id), "未防住的装备应换入盟友装备区")
end

function Testziqiao_quan_wu_qun_jin:testQun021YuanshuYongsiAndWeidi()
  local yuanshu, drawnTarget, undrawnTarget = p(3), p(5), p(6)
  inRoom(function()
    skill_test.installDualGenerals(room(), yuanshu, { main = "ziqiao_heg__qun021", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    room().current = yuanshu
    yuanshu.phase = Player.Play
    drawnTarget:drawCards(2, "test_draw")
  end)
  give(undrawnTarget, "ziqiao__jink", Card.Club, 2) -- ReasonJustMove 不算摸牌
  local yongsi = assert(Fk.skills["ziqiao__skill_qun021_1"])

  -- 客户端校验：仅本回合摸过牌的其他角色可选
  client_room.run(room(), function(clients)
    local me = clients[3]
    clients[5].mark[Quan.DRAWN_TURN_MARK] = 1
    lu.assertTrue(yongsi:canUse(me))
    lu.assertTrue(yongsi:targetFilter(me, clients[5], {}))
    lu.assertFalse(yongsi:targetFilter(me, clients[6], {}))
    lu.assertFalse(yongsi:targetFilter(me, me, {}))
  end)

  -- 庸肆不执行军令：获得目标所有手牌（2张），然后交还等量（2张）牌
  local origAsk = Junling.ask
  Junling.ask = function() return false end
  give(yuanshu, "ziqiao__slash", Card.Spade, 2)
  skill_test.withSkillRequests(room(), "ziqiao__skill_qun021_1", {
    askToCards = function(self, who, params)
      lu.assertEquals(params.min_num, 2)
      local ids = who:getCardIds("h")
      return { ids[1], ids[2] }
    end,
  }, function()
    inRoom(function()
      room():useSkill(yuanshu, yongsi, function()
        yongsi:onUse(room(), { from = yuanshu, cards = {}, tos = { drawnTarget } })
      end, { from = yuanshu, cards = {}, tos = { drawnTarget } })
    end)
  end)
  Junling.ask = origAsk
  lu.assertEquals(drawnTarget:getHandcardNum(), 2, "庸肆应交还实际获得张数的牌")
  lu.assertEquals(yuanshu:getHandcardNum(), 1)

  -- 伪帝：场上无实体玉玺 -> 视为装备玉玺（大势力 + 摸牌+1）；实体玉玺入场后立即让位
  inRoom(function()
    lu.assertTrue(Quan.virtualJadeSealActive(yuanshu, room()))
    local label = table.find(SkillStatus.forPlayer(yuanshu), function(entry) return entry.action == "derivedSkills" end)
    lu.assertEquals(label.value, "玉玺")
    lu.assertStrContains(label.skills[1].heading, "自己的〖伪帝〗")
    lu.assertTrue(H.isBigKingdomPlayer(yuanshu), "无实体玉玺时伪帝应为大势力")
    local drawData = { n = 2 }
    room().logic:trigger(fk.DrawNCards, yuanshu, drawData)
    lu.assertEquals(drawData.n, 3, "无实体玉玺时伪帝摸牌阶段+1")
  end)
  local seal = equip(drawnTarget, "ziqiao__jade_seal", Card.Club, 12)
  inRoom(function()
    lu.assertFalse(Quan.virtualJadeSealActive(yuanshu, room()), "实体玉玺在场时伪帝让位")
    lu.assertNil(table.find(SkillStatus.forPlayer(yuanshu), function(entry) return entry.action == "derivedSkills" end))
    local drawData = { n = 2 }
    room().logic:trigger(fk.DrawNCards, yuanshu, drawData)
    lu.assertEquals(drawData.n, 2, "实体玉玺在场时伪帝不再+1摸牌")
  end)
  lu.assertNotNil(seal)

  -- 【知己知彼】只让用牌者私看；〖伪帝〗应让旁观座位也知道袁术的全部手牌。
  local observer = p(1)
  local hiddenCard = give(yuanshu, "ziqiao__jink", Card.Heart, 2)
  local hand = yuanshu:getCardIds(Player.Hand)
  local knownBoth = give(drawnTarget, "ziqiao__known_both", Card.Club, 3)
  lu.assertFalse(table.contains(observer.card_tracker:getPlayerKnownCards(yuanshu, Player.Hand).known_cards, hiddenCard.id))
  inRoom(function()
    -- 固定让〖锋势〗参与目标检查，确保覆盖原先间歇报错的事件路径。
    room():handleAddLoseSkills(drawnTarget, "ziqiao__skill_shuwu071_1")
    room().current = drawnTarget
    yuanshu.phase = Player.NotActive
    drawnTarget.phase = Player.Play
    room():useCard { from = drawnTarget, tos = { yuanshu }, card = knownBoth }
  end)
  lu.assertEquals(room():getCardArea(knownBoth.id), Card.DiscardPile)
  lu.assertItemsEquals(observer.card_tracker:getPlayerKnownCards(yuanshu, Player.Hand).known_cards, hand)
end

function Testziqiao_quan_wu_qun_jin:testQun023ZhangxiuCongjianFudiAndHucheer()
  local zhangxiu, unknownEnemy, other, wuLord = p(3), p(4), p(5), p(1)
  inRoom(function()
    skill_test.installDualGenerals(room(), zhangxiu, { main = "ziqiao_heg__qun023", deputy = "ziqiao_test__qun_2", kingdom = "qun" })
    unknownEnemy.kingdom = "unknown"
    room():setPlayerProperty(unknownEnemy, "kingdom", "unknown")
    room().current = zhangxiu
  end)

  -- 从谏：张绣回合内，其他角色造成伤害 +1，张绣自己造成伤害不 +1
  local hp1 = other.hp
  inRoom(function()
    room():damage { from = unknownEnemy, to = other, damage = 1, skillName = "test" }
  end)
  lu.assertEquals(other.hp, hp1 - 2, "张绣回合内其他角色造成伤害应+1")

  local hp2 = other.hp
  inRoom(function()
    room():damage { from = zhangxiu, to = other, damage = 1, skillName = "test" }
  end)
  lu.assertEquals(other.hp, hp2 - 1, "张绣回合内自己造成伤害不+1")

  -- 张绣回合外：受到未确定势力角色伤害 -> 附敌交1张手牌并对其势力（含自己）最大体力且>=张绣的角色造成1点伤害 -> 叠加从谏变2点
  local handCard = give(zhangxiu, "ziqiao__jink", Card.Club, 3)
  local enemyHpBefore = unknownEnemy.hp
  skill_test.withSkillRequests(room(), "ziqiao__skill_qun023_2", {
    askToCards = function() return { handCard.id } end,
  }, function()
    inRoom(function()
      room().current = unknownEnemy
      room():damage { from = unknownEnemy, to = zhangxiu, damage = 1, skillName = "test" }
    end)
  end)
  lu.assertTrue(table.contains(unknownEnemy:getCardIds("h"), handCard.id), "附敌应交1张手牌给伤害来源")
  lu.assertEquals(unknownEnemy.hp, enemyHpBefore - 2, "回合外附敌伤害应与从谏叠加为2点")

  -- 偏将·胡车儿（限一）：相互在攻击范围内，排除明置聚宝宝物；获得装备并立即装备+1马离开其攻击范围 -> 摸1牌
  inRoom(function()
    skill_test.installDualGenerals(room(), wuLord, { main = "ziqiao_heg__em_wu001", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    -- 相邻座位 p(3) 和 p(4)：给张绣一把射程2武器，使张绣即使对方装有+1马也能打到对方（双方互在攻击范围内）
    R.grant(zhangxiu, { general = "ziqiao_heg__retinue_hucheer", skill = "ziqiao__retinue_skill_hucheer", position = "deputy" })
    clearAllZones(zhangxiu)
    clearAllZones(unknownEnemy)
  end)
  equip(zhangxiu, "ziqiao__qinggang_sword", Card.Spade, 6)
  local defHorse = equip(unknownEnemy, "ziqiao__jueying", Card.Spade, 5)
  local zxHandBefore = zhangxiu:getHandcardNum()
  skill_test.withSkillRequests(room(), "ziqiao__retinue_skill_hucheer", {
    askToSkillInvoke = function() return true end,
    askToUseRealCard = function(self, who, params)
      lu.assertEquals(params.pattern, { defHorse.id })
      local use = { from = who, tos = { who }, card = defHorse }
      self:useCard(use)
      return use
    end,
  }, function()
    inRoom(function()
      room().current = unknownEnemy
      unknownEnemy.phase = Player.Play
      room().logic:trigger(fk.EventPhaseStart, unknownEnemy, {})
    end)
  end)
  lu.assertTrue(table.contains(zhangxiu:getCardIds("e"), defHorse.id), "胡车儿应可使用刚获得的装备")
  lu.assertFalse(unknownEnemy:inMyAttackRange(zhangxiu), "装上+1马后应离开对方攻击范围")
  lu.assertEquals(zhangxiu:getHandcardNum(), zxHandBefore + 1, "离开对方攻击范围应摸1张牌")

  -- 校验聚宝保护过滤：只有明置聚宝的宝物牌时胡车儿不可触发
  inRoom(function()
    -- 将 p(2) 设为君孙权（与 p(3) 张绣相邻互在攻击范围），仅装定澜夜明珠
    skill_test.installDualGenerals(room(), p(2), { main = "ziqiao_heg__em_wu001", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    clearAllZones(p(2))
    clearAllZones(zhangxiu)
    local pearl = room():printCard(Wu.PEARL, Card.Club, 6)
    room():moveCardTo(pearl, Card.PlayerEquip, p(2), fk.ReasonJustMove, "test", nil, true)
    room():setBanner("RoundCount", 2) -- 新一轮重置轮次技
    zhangxiu:setSkillUseHistory("ziqiao__retinue_skill_hucheer", 0, Player.HistoryRound)
  end)
  local hucheerTriggered = false
  skill_test.withSkillRequests(room(), "ziqiao__retinue_skill_hucheer", {
    askToSkillInvoke = function() hucheerTriggered = true; return true end,
  }, function()
    inRoom(function()
      room().current = p(2)
      p(2).phase = Player.Play
      room().logic:trigger(fk.EventPhaseStart, p(2), {})
    end)
  end)
  lu.assertFalse(hucheerTriggered, "目标仅有明置聚宝保护的宝物牌时胡车儿不可触发")
end

function Testziqiao_quan_wu_qun_jin:testJin021WeiguanChengxiAndZhuizhu()
  local weiguan, jinAlly, enemy = p(5), p(6), p(1)
  inRoom(function()
    skill_test.installDualGenerals(room(), weiguan, { main = "ziqiao_heg__jin021", deputy = "ziqiao_test__jin_2", kingdom = "jin" })
    skill_test.installDualGenerals(room(), jinAlly, { main = "ziqiao_heg__jin001", deputy = "ziqiao_test__jin_2", kingdom = "jin" })
    room().current = weiguan
    weiguan.phase = Player.Start
    -- 确保牌堆顶4张全是基本牌，方便精确控制谁弃非基本牌
    for i = 1, 6 do
      local c = room():printCard("ziqiao__slash", Card.Spade, (i % 13) + 1)
      table.insert(room().draw_pile, 1, c.id)
    end
  end)
  -- 给 weiguan 一张非基本牌（锦囊），jinAlly 全是基本牌
  local trickCard = give(weiguan, "ziqiao__dismantlement", Card.Spade, 3)
  local basicCard = give(weiguan, "ziqiao__jink", Card.Club, 2)
  local wgHpBefore = weiguan.hp
  local allyHpBefore = jinAlly.hp
  local damageSources = {}

  skill_test.withSkillRequests(room(), "ziqiao__skill_jin021_1", {
    askToChoosePlayers = function() return { weiguan } end,
  }, function()
    skill_test.withSkillRequests(room(), "await_exhausted_skill", {
      askToDiscard = function(self, who, params)
        if who == weiguan then
          -- 卫瓘弃置1张锦囊+1张基本牌 -> 受到自己造成的1点伤害
          self:throwCard({ trickCard.id, basicCard.id }, params.skill_name, who, who)
          return { trickCard.id, basicCard.id }
        end
        -- jinAlly 全弃基本牌 -> 不受伤害
        local hs = who:getCardIds("h")
        self:throwCard({ hs[1], hs[2] }, params.skill_name, who, who)
        return { hs[1], hs[2] }
      end,
    }, function()
      inRoom(function()
        local origDamage = room().damage
        room().damage = function(self, dmg)
          table.insert(damageSources, { from = dmg.from and dmg.from.id, to = dmg.to and dmg.to.id, skill = dmg.skillName })
          return origDamage(self, dmg)
        end
        local ok, err = pcall(function()
          room().logic:trigger(fk.EventPhaseStart, weiguan, {})
        end)
        room().damage = origDamage
        if not ok then error(err, 0) end
      end)
    end)
  end)
  lu.assertEquals(weiguan.hp, wgHpBefore - 1, "弃置非基本牌的使用者自身应受1点伤害")
  lu.assertEquals(jinAlly.hp, allyHpBefore, "仅弃置基本牌的目标不应受伤")
  lu.assertEquals(#damageSources, 1)
  lu.assertEquals(damageSources[1].from, weiguan.id, "伤害来源应为【以逸待劳】使用者")

  -- 追诛：轮次技，致命伤害时可对自己发动；执行后可自选防止；不执行翻倍
  local origAsk = Junling.ask
  Junling.ask = function() return true end
  inRoom(function()
    room():loseHp(weiguan, weiguan.hp - 1, "test") -- 剩 1 血
  end)
  local wgHp1 = weiguan.hp
  skill_test.withSkillRequests(room(), "ziqiao__skill_jin021_2", {
    askToSkillInvoke = function() return true end, -- 发动且防止
  }, function()
    inRoom(function()
      room():damage { from = enemy, to = weiguan, damage = 1, skillName = "test" }
    end)
  end)
  lu.assertEquals(weiguan.hp, wgHp1, "追诛执行后选择防止应防止致命伤害")

  -- 同一轮已用过，不可再触发；重置轮次后测试不执行翻倍
  inRoom(function()
    weiguan:setSkillUseHistory("ziqiao__skill_jin021_2", 0, Player.HistoryRound)
    room():loseHp(jinAlly, jinAlly.hp - 2, "test") -- 剩 2 血
  end)
  Junling.ask = function() return false end
  local inflictedAmount
  skill_test.withSkillRequests(room(), "ziqiao__skill_jin021_2", {
    askToSkillInvoke = function() return true end,
  }, function()
    inRoom(function()
      local dmgData = { from = enemy, to = jinAlly, damage = 2, skillName = "test" }
      room().logic:trigger(fk.DamageInflicted, jinAlly, dmgData)
      inflictedAmount = dmgData.damage
    end)
  end)
  Junling.ask = origAsk
  lu.assertEquals(inflictedAmount, 4, "追诛不执行军令应令致命伤害翻倍")
end

function Testziqiao_quan_wu_qun_jin:testJin024JiananfengShangbaiAndFeilu()
  local jnf, victim, lordOnly = p(5), p(1), p(2)
  inRoom(function()
    skill_test.installDualGenerals(room(), jnf, { main = "ziqiao_heg__jin024", deputy = "ziqiao_test__jin_2", kingdom = "jin" })
    skill_test.installDualGenerals(room(), victim, { main = "ziqiao_heg__wu005", deputy = "ziqiao_heg__wu009", kingdom = "wu" })
    victim.deputyGeneral = "anjiang"
    room():setPlayerMark(victim, "__heg_deputy", "ziqiao_heg__wu009")
  end)

  -- 伤败：造成伤害后令对方三区各弃一
  give(victim, "ziqiao__jink", Card.Club, 2)
  equip(victim, "ziqiao__chitu", Card.Heart, 5)
  inRoom(function()
    local ind = room():printCard("ziqiao__indulgence", Card.Spade, 6)
    room():moveCardTo(ind, Card.PlayerJudge, victim, fk.ReasonJustMove, "test", nil, true)
  end)
  skill_test.withSkillRequests(room(), "ziqiao__skill_jin024_1", {
    askToSkillInvoke = function() return true end,
    askToDiscard = function(self, who, params)
      local id = who:getCardIds("h")[1]
      self:throwCard({ id }, params.skill_name, who, who)
      return { id }
    end,
  }, function()
    inRoom(function()
      room():damage { from = jnf, to = victim, damage = 1, skillName = "test" }
    end)
  end)
  lu.assertEquals(#victim:getCardIds("h"), 0)
  lu.assertEquals(#victim:getCardIds("e"), 0)
  lu.assertEquals(#victim:getCardIds("j"), 0)

  -- 废戮分支1：暗置副将选项仅显示 deputyGeneral（不泄露暗将牌名），移除后回复 1 血；且对同一角色限一次
  local seenRemoveChoices
  inRoom(function()
    victim.hp = 0
  end)
  skill_test.withSkillRequests(room(), "ziqiao__skill_jin024_2", {
    askToSkillInvoke = function() return true end,
    askToOptions = function() return { "#ziqiao__skill_jin024_2-opt1" } end,
    askToChoice = function(self, who, params)
      seenRemoveChoices = params.choices
      return "deputyGeneral"
    end,
  }, function()
    inRoom(function()
      room().logic:trigger(fk.EnterDying, victim, { who = victim })
    end)
  end)
  lu.assertNotNil(seenRemoveChoices)
  lu.assertTrue(table.contains(seenRemoveChoices, "deputyGeneral"), "暗置副将不得泄露真实牌名")
  lu.assertEquals(victim.hp, 1, "废戮选项1移除武将后目标应回复1点体力")

  -- 同一目标第二次进入濒死不再触发废戮
  local secondAsk = false
  skill_test.withSkillRequests(room(), "ziqiao__skill_jin024_2", {
    askToSkillInvoke = function() secondAsk = true; return true end,
  }, function()
    inRoom(function()
      victim.hp = 0
      room().logic:trigger(fk.EnterDying, victim, { who = victim })
    end)
  end)
  lu.assertFalse(secondAsk, "废戮每名角色限一次")

  -- 废戮分支2：目标无可移除普通武将（仅士兵）时仅选项2可选；贾南风按将牌失去废戮且目标无来源直接死亡
  inRoom(function()
    lordOnly.general = "blank_shibing"
    lordOnly.deputyGeneral = "blank_shibing"
    room():setPlayerMark(lordOnly, "__heg_general", "blank_shibing")
    room():setPlayerMark(lordOnly, "__heg_deputy", "blank_shibing")
    lordOnly.hp = 0
  end)
  local availOptionsSeen
  local deathDataSeen
  skill_test.withSkillRequests(room(), "ziqiao__skill_jin024_2", {
    askToSkillInvoke = function() return true end,
    askToOptions = function(self, who, params)
      availOptionsSeen = params.options
      return { "#ziqiao__skill_jin024_2-opt2" }
    end,
  }, function()
    inRoom(function()
      local origKill = room().killPlayer
      room().killPlayer = function(self, spec)
        deathDataSeen = spec
        return origKill(self, spec)
      end
      local ok, err = pcall(function()
        room().logic:trigger(fk.EnterDying, lordOnly, { who = lordOnly })
      end)
      room().killPlayer = origKill
      if not ok then error(err, 0) end
    end)
  end)
  lu.assertEquals(availOptionsSeen, { "#ziqiao__skill_jin024_2-opt2" }, "无可移除普通武将时选项1不可选")
  lu.assertTrue(lordOnly.dead, "选项2应令目标直接死亡")
  lu.assertNotNil(deathDataSeen)
  lu.assertNil(deathDataSeen.killer, "废戮选项2应按无来源死亡结算")
  lu.assertNil(deathDataSeen.damage, "废戮选项2不应附带伤害来源")
  lu.assertFalse(jnf:hasSkill("ziqiao__skill_jin024_2", true, true), "贾南风应失去废戮")
  lu.assertTrue(Duanchang.isLost(room(), "ziqiao_heg__jin024", "ziqiao__skill_jin024_2"), "失技记录应归属贾南风将牌")
end

function Testziqiao_quan_wu_qun_jin:testShouxiProtectsEquipmentUsedByAnotherFaction()
  local lukang, caojie, enemy = p(1), p(2), p(7)
  local jueyan, shouxi = "ziqiao__skill_wu019_1", "ziqiao__skill_han021_1"
  local sword = equip(lukang, "ziqiao__qinggang_sword", Card.Spade)
  local payment = give(caojie, "ziqiao__slash", Card.Spade)
  local defenses = 0
  inRoom(function()
    skill_test.installDualGenerals(room(), lukang, { main = "ziqiao_heg__wu019", deputy = "ziqiao_test__wu_2", kingdom = "wu" })
    room():handleAddLoseSkills(caojie, shouxi, nil, false, true)
    room():setCurrent(lukang)
    lukang.phase = Player.Start
  end)
  skill_test.withSkillRequests(room(), shouxi, {
    askToDiscard = function(r, who, params)
      defenses = defenses + 1
      lu.assertEquals(params.pattern, ".|.|spade")
      r:throwCard(payment.id, shouxi, who, who)
      return { payment.id }
    end,
  }, function()
    skill_test.withSkillRequests(room(), jueyan, {
      askToSkillInvoke = function() return true end,
      askToChooseCard = function() return sword.id end,
      askToChoosePlayers = function() return { enemy } end,
      askToOptions = function() return { "#ziqiao__skill_wu019_1-draw" } end,
    }, function()
      inRoom(function() room().logic:trigger(fk.EventPhaseStart, lukang, {}) end)
    end)
  end)
  lu.assertEquals(defenses, 1)
  lu.assertEquals(room():getCardArea(payment.id), Card.DiscardPile)
  lu.assertEquals(lukang:getEquipments(Card.SubtypeWeapon), { sword.id })
end

return { name = "ziqiao_quan_wu_qun_jin" }
