-- SP 第 02 批定向回归：拼点、展示与手牌交换（8 将，15 项牌面技能）。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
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

local function replyPindian(card)
  return { card = { skill = "choose_cards_skill", subcards = { card.id } } }
end

local function useActive(room, player, skillName, tos, cards)
  local targetIds = {}
  for _, t in ipairs(tos or {}) do table.insert(targetIds, t.id) end
  return room:handleUseCardReply(player, {
    card = { skill = skillName, subcards = cards or {} },
    targets = targetIds,
  }, nil)
end

local function killSeatsFrom(room, firstDeadSeat)
  for i = firstDeadSeat, #room.players do
    room:killPlayer { who = room.players[i] }
  end
end

local function ziqiaoPlayCardClass()
  local board = assert(Fk:getBoardGame("ziqiao_heg_mode"))
  local client = board.client_klass:new(ClientInstance.client)
  return client.request_handlers.PlayCard
end

local function statusEntry(player, id)
  for _, item in ipairs(SkillStatus.forPlayer(player, true)) do
    if item.id == id then return item end
  end
  return nil
end

Testziqiao_sp_batch02 = {
  tearDown = function()
    Fk.currentResponsePattern = nil
    if FkTest.room then support.clearRoom() end
  end,
}

function Testziqiao_sp_batch02:testBatch02MetadataCompanionsAndGuestLinks()
  local codes = { "wu015b", "wei021a", "han028", "shu050", "wei075", "jin025", "han035", "jin019" }
  for _, code in ipairs(codes) do
    local g = assert(Fk.generals["ziqiao_heg__" .. code], "missing " .. code)
    lu.assertEquals(g.package.name, "ziqiao_sp")
  end
  lu.assertEquals(Fk.generals.ziqiao_heg__wu015b.prefix, "ziqiao_prefix_sp_fenbi")
  lu.assertEquals(Fk.generals.ziqiao_heg__wei021a.prefix, "ziqiao_prefix_sp_fenbi")
  lu.assertEquals(Fk.generals.ziqiao_heg__han028.prefix, "ziqiao_prefix_sp_biece")
  lu.assertEquals(Fk.generals.ziqiao_heg__shu050.prefix, "ziqiao_prefix_sp_zunjiu")
  lu.assertEquals(Fk.generals.ziqiao_heg__jin025.prefix, "ziqiao_prefix_sp_zunjiu")

  -- 常规珠联（含毛玠↔崔琰、傅嘏↔荀顗）
  lu.assertTrue(Fk.generals.ziqiao_heg__wu015b:isCompanionWith(Fk.generals.ziqiao_heg__em_wu010))
  lu.assertTrue(Fk.generals.ziqiao_heg__wu015b:isCompanionWith(Fk.generals.ziqiao_heg__wu010))
  lu.assertTrue(Fk.generals.ziqiao_heg__wei021a:isCompanionWith(Fk.generals.ziqiao_heg__em_wei014))
  lu.assertTrue(Fk.generals.ziqiao_heg__wei021a:isCompanionWith(Fk.generals.ziqiao_heg__wei014))
  lu.assertTrue(Fk.generals.ziqiao_heg__wei021a:isCompanionWith(Fk.generals.ziqiao_heg__wei021b))
  lu.assertTrue(Fk.generals.ziqiao_heg__han028:isCompanionWith(Fk.generals.ziqiao_heg__han017))
  lu.assertTrue(Fk.generals.ziqiao_heg__jin019:isCompanionWith(Fk.generals.ziqiao_heg__jin086))

  -- 孔融↔太史慈（客将珠联）与 祢衡↔孔融（纵横包客将珠联联动）
  local room = support.initBlankZiqiaoRoom { "wei", "wu", "shu", "qun", "jin", "wei", "wu", "shu" }
  inRoom(function()
    -- 禁汉留魏/群：孔融以魏/群客将上场，太史慈可客魏/群，祢衡（主群）在禁群留汉时以汉客将上场
    room:setBanner("all_kingdoms", { "wei", "wu", "shu", "qun" })
    lu.assertTrue(Fk.generals.ziqiao_heg__han035:isCompanionWith(Fk.generals.ziqiao_heg__wu012),
      "禁汉时孔融以客将身份应与太史慈珠联")

    room:setBanner("all_kingdoms", { "han", "wei", "wu", "shu" })
    lu.assertTrue(Fk.generals.ziqiao_heg__qun060:isCompanionWith(Fk.generals.ziqiao_heg__han035),
      "禁群留汉时祢衡客将应与孔融珠联")
    lu.assertTrue(Fk.generals.ziqiao_heg__han035:isCompanionWith(Fk.generals.ziqiao_heg__qun060))
  end)
end

function Testziqiao_sp_batch02:testWu015bZhanghongShuoshanAndRoufu()
  local room = support.initBlankZiqiaoRoom { "wu", "wei", "shu", "han", "qun", "jin", "wei", "shu" }
  local zh, a, b, c = table.unpack(room.players, 1, 4)
  local SHUOSHAN, ROUFU = "ziqiao__skill_wu015b_1", "ziqiao__skill_wu015b_2"

  inRoom(function()
    skill_test.installDualGenerals(room, zh, {
      main = "ziqiao_heg__wu015b", deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = zh
    zh.phase = Player.Play

    -- 1. 说善：甲赢后剩 6 张，张纮剩 2 张 -> 张纮摸 3 张至 5 张
    local zhP = give(zh, "ziqiao__jink", Card.Spade, 3)
    for i = 1, 2 do give(zh, "ziqiao__jink", Card.Club, i) end
    local aP = give(a, "ziqiao__jink", Card.Heart, 10)
    for i = 1, 6 do give(a, "ziqiao__jink", Card.Diamond, i) end
    FkTest.setNextReplies(zh, { replyPindian(zhP) })
    FkTest.setNextReplies(a, { replyPindian(aP) })
    useActive(room, zh, SHUOSHAN, { a })
    lu.assertEquals(zh:getHandcardNum(), 5, "张纮拼点输后摸至上限 5 张")

    -- 2. 说善：张纮落败但手牌已与甲相同 -> 回复 1 点体力
    zh:setSkillUseHistory(SHUOSHAN, 0, Player.HistoryPhase)
    clearCards(zh)
    clearCards(a)
    zh.hp = 2
    local zhP2 = give(zh, "ziqiao__jink", Card.Spade, 2)
    give(zh, "ziqiao__jink", Card.Club, 4)
    local aP2 = give(a, "ziqiao__jink", Card.Heart, 9)
    give(a, "ziqiao__jink", Card.Diamond, 4)
    FkTest.setNextReplies(zh, { replyPindian(zhP2) })
    FkTest.setNextReplies(a, { replyPindian(aP2) })
    useActive(room, zh, SHUOSHAN, { a })
    lu.assertEquals(zh:getHandcardNum(), 1)
    lu.assertEquals(zh.hp, 3, "摸牌数为0改为回复1点体力")

    -- 3. 说善：双方受伤且同拼 7 -> 双方均为没赢者各回 1 点体力
    zh:setSkillUseHistory(SHUOSHAN, 0, Player.HistoryPhase)
    clearCards(zh)
    clearCards(a)
    zh.hp = 2
    a.hp = 2
    local zhP3 = give(zh, "ziqiao__jink", Card.Spade, 7)
    local aP3 = give(a, "ziqiao__jink", Card.Heart, 7)
    FkTest.setNextReplies(zh, { replyPindian(zhP3) })
    FkTest.setNextReplies(a, { replyPindian(aP3) })
    useActive(room, zh, SHUOSHAN, { a })
    lu.assertEquals(zh.hp, 3, "平点张纮回1血")
    lu.assertEquals(a.hp, 3, "平点目标也回1血")

    -- 4. 柔服：同回合甲、乙先后以张纮为唯一目标用伤害牌 -> 甲摸1交1、乙摸1交2；多目标不触发
    clearCards(zh)
    clearCards(a)
    clearCards(b)
    local aKeep = give(a, "ziqiao__jink", Card.Club, 5)
    local bKeep1 = give(b, "ziqiao__jink", Card.Club, 6)
    local bKeep2 = give(b, "ziqiao__jink", Card.Club, 7)
    local aSlash = give(a, "ziqiao__slash", Card.Spade, 8)
    local bDuel = give(b, "ziqiao__duel", Card.Club, 1)
    local multi = give(a, "ziqiao__archery_attack", Card.Heart, 1)

    local giveCalls = {}
    skill_test.withSkillRequests(room, ROUFU, {
      askToSkillInvoke = function() return true end,
      askToCards = function(_, who, params)
        table.insert(giveCalls, { who = who, min = params.min_num })
        return table.slice(who:getCardIds("h"), 1, params.min_num + 1)
      end,
    }, function()
      FkTest.setNextReplies(zh, { "__cancel" })
      room:useCard { from = a, tos = { zh }, card = aSlash }
      lu.assertEquals(zh:getHandcardNum(), 1, "首次柔服甲交1张")

      FkTest.setNextReplies(zh, { "__cancel" })
      FkTest.setNextReplies(b, { "__cancel" })
      room:useCard { from = b, tos = { zh }, card = bDuel }
      lu.assertEquals(zh:getHandcardNum(), 3, "第二次柔服乙交2张")

      local beforeMulti = #giveCalls
      FkTest.setNextReplies(zh, { "__cancel" })
      FkTest.setNextReplies(c, { "__cancel" })
      room:useCard { from = a, tos = { zh, c }, card = multi }
      lu.assertEquals(#giveCalls, beforeMulti, "多目标伤害牌不触发柔服")
    end)
    lu.assertEquals(giveCalls[1].min, 1)
    lu.assertEquals(giveCalls[2].min, 2)
    lu.assertNotNil(aKeep)
    lu.assertNotNil(bKeep1)
    lu.assertNotNil(bKeep2)
  end)
end

function Testziqiao_sp_batch02:testWei021aCuiyanYajunStatusAndDaixing()
  local room = support.initBlankZiqiaoRoom { "wei", "shu", "wu", "han", "qun", "jin", "shu", "wu" }
  local cy, p2, p3, p4, p5 = table.unpack(room.players, 1, 5)
  local YAJUN, JIANXIONG = "ziqiao__skill_wei021a_1", "ziqiao__skill_wei001_1"

  inRoom(function()
    skill_test.installDualGenerals(room, cy, {
      main = "ziqiao_heg__wei021a", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    -- p2 双暗，p3、p4 各单暗 -> 场上共 4 张暗置武将牌
    p2:hideGeneral(false)
    p2:hideGeneral(true)
    p3:hideGeneral(false)
    p4:hideGeneral(true)

    -- 1. 雅俊拼赢：多摸 1，手牌上限 +4，状态栏显示「雅俊 +4」
    local cyBig = give(cy, "ziqiao__jink", Card.Spade, 13)
    local p5Small = give(p5, "ziqiao__jink", Card.Club, 2)
    local handBefore = cy:getHandcardNum()
    skill_test.withSkillRequests(room, YAJUN, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { p5 } end,
    }, function()
      FkTest.setNextReplies(cy, { replyPindian(cyBig) })
      FkTest.setNextReplies(p5, { replyPindian(p5Small) })
      GameEvent.Phase:create(PhaseData:new { who = cy, reason = "game_rule", phase = Player.Draw }):exec()
    end)
    -- 原 1 张 + 摸 3 张 - 拼点 1 张 = 3 张
    lu.assertEquals(cy:getHandcardNum(), handBefore + 3 - 1)
    lu.assertEquals(cy:getMark(SP.YAJUN_MARK), 4)
    lu.assertEquals(cy:getMaxCards(), cy.hp + 4)
    lu.assertNil(statusEntry(cy, SP.YAJUN_MARK))
    lu.assertStrContains(statusEntry(cy, "hand_limit").description, "雅俊 +4")

    -- 2. 全明拼赢显示 +1；平点显示 -1；回合结束自动清除
    room:setPlayerMark(cy, SP.YAJUN_MARK, 0)
    p2:revealGenerals()
    p3:revealGeneral(false)
    p4:revealGeneral(true)
    clearCards(cy)
    clearCards(p5)
    local cyWin = give(cy, "ziqiao__jink", Card.Heart, 11)
    local p5Lose = give(p5, "ziqiao__jink", Card.Club, 3)
    skill_test.withSkillRequests(room, YAJUN, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { p5 } end,
    }, function()
      FkTest.setNextReplies(cy, { replyPindian(cyWin) })
      FkTest.setNextReplies(p5, { replyPindian(p5Lose) })
      GameEvent.Phase:create(PhaseData:new { who = cy, reason = "game_rule", phase = Player.Draw }):exec()
    end)
    lu.assertStrContains(statusEntry(cy, "hand_limit").description, "雅俊 +1")

    -- 平点分支并在完整回合末清除
    room:setPlayerMark(cy, SP.YAJUN_MARK, 0)
    clearCards(cy)
    clearCards(p5)
    local cyTie = give(cy, "ziqiao__jink", Card.Spade, 7)
    local p5Tie = give(p5, "ziqiao__jink", Card.Club, 7)
    local seenMinusOne
    skill_test.withSkillRequests(room, YAJUN, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { p5 } end,
    }, function()
      local spy = fk.CreateSkill { name = "#test_sp_yajun_turn_spy" }
      spy:addEffect(fk.EventPhaseEnd, {
        global = true,
        can_refresh = function(self, event, target, player, data)
          return target == cy and player == cy and data.phase == Player.Draw
        end,
        on_refresh = function()
          local entry = statusEntry(cy, "hand_limit")
          seenMinusOne = entry and entry.description
        end,
      })
      local spyInst = spy:createSkill()
      Fk.skills[spyInst.name] = spyInst
      room:addSkill(spyInst)
      FkTest.setNextReplies(cy, { replyPindian(cyTie) })
      FkTest.setNextReplies(p5, { replyPindian(p5Tie) })
      GameEvent.Turn:create(TurnData:new(cy, "game_rule", { Player.Draw })):exec()
    end)
    lu.assertStrContains(seenMinusOne, "雅俊 −1")
    lu.assertNil(statusEntry(cy, "hand_limit"), "回合结束后雅俊标记应清除")

    -- 3. 代行：无君主时崔琰拥有奸雄；魏君主（如君曹操/曹丕）入场后转移给君主；
    -- 暗置后代行撤回但不伤君曹操原有独立奸雄；暗置崔琰也不能借代行亮将发动奸雄。
    SP.syncDaixing(room)
    lu.assertTrue(cy:hasShownSkill(JIANXIONG), "无君主时明置崔琰应通过代行拥有奸雄")

    -- 暗置崔琰 -> 失去代行奸雄且不能借此发动
    cy:hideGeneral(false)
    SP.syncDaixing(room)
    lu.assertFalse(cy:hasSkill(JIANXIONG), "暗置崔琰不得借代行拥有或亮将发动奸雄")

    -- 复明崔琰，并安排魏君主君曹丕入场
    cy:revealGeneral(false)
    SP.syncDaixing(room)
    lu.assertTrue(cy:hasShownSkill(JIANXIONG))
    skill_test.installDualGenerals(room, p3, {
      main = "ziqiao_heg__em_wei014", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    SP.syncDaixing(room)
    lu.assertFalse(cy:hasSkill(JIANXIONG), "己方君主在场后崔琰不再借代行获得奸雄")
    lu.assertTrue(p3:hasShownSkill(JIANXIONG), "己方君主曹丕应通过代行拥有奸雄")

    -- 崔琰暗置 -> 君曹丕失去代行来源的奸雄
    cy:hideGeneral(false)
    SP.syncDaixing(room)
    lu.assertFalse(p3:hasSkill(JIANXIONG), "崔琰暗置后代行来源消失")

    -- 君主本身已带独立奸雄来源（如副将为普通曹操 ziqiao_heg__wei001）：崔琰明置再暗置不得误删原有奸雄
    skill_test.installDualGenerals(room, p3, {
      main = "ziqiao_heg__em_wei001", deputy = "ziqiao_heg__wei001", kingdom = "wei",
    })
    cy:revealGeneral(false)
    SP.syncDaixing(room)
    lu.assertTrue(p3:hasShownSkill(JIANXIONG))
    local function invokeJianxiong()
      local before = p3:getHandcardNum()
      skill_test.withSkillRequests(room, JIANXIONG, {
        askToSkillInvoke = function() return true end,
        askToDiscard = function() return {} end,
      }, function()
        room.logic:trigger(fk.Damaged, p3, { from = cy, to = p3, damage = 1 })
      end)
      return p3:getHandcardNum() - before
    end
    lu.assertEquals(invokeJianxiong(), 2)
    cy:hideGeneral(false)
    SP.syncDaixing(room)
    lu.assertTrue(p3:hasShownSkill(JIANXIONG), "撤回代行不得影响接收者原有独立奸雄")
    lu.assertEquals(invokeJianxiong(), 1)

    -- 群客将崔琰可令同势力群君主（君董卓）获得奸雄
    skill_test.installDualGenerals(room, cy, {
      main = "ziqiao_heg__wei021a", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    skill_test.installDualGenerals(room, p5, {
      main = "ziqiao_heg__em_qun006", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    SP.syncDaixing(room)
    lu.assertTrue(p5:hasShownSkill(JIANXIONG), "群客将崔琰应令群君主董卓拥有奸雄")
    lu.assertFalse(cy:hasSkill(JIANXIONG))
  end)
end

function Testziqiao_sp_batch02:testHan028XushaoYuepingAndShengwei()
  local room = support.initBlankZiqiaoRoom { "han", "han", "wu", "wu", "wei", "shu", "qun", "jin" }
  local xs, hanAlly, sunce, wuAlly = table.unpack(room.players, 1, 4)
  local YUEPING, SHENGWEI, YINGYANG = "ziqiao__skill_han028_1", "ziqiao__skill_han028_2", "ziqiao__skill_wu010_2"

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, xs, {
      main = "ziqiao_heg__han028", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    skill_test.installDualGenerals(room, sunce, {
      main = "ziqiao_heg__wu010", deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 声威 + 孙策鹰扬（审阅重点判例）：
    -- 许劭 K(13) vs 孙策 Q(12) + 鹰扬(+3 -> 封顶 13)；声威汉方弃 2、吴方弃 A(1) -> 最终 15 vs 14 许劭赢！
    -- 且因由月评触发，许劭赢令孙策下轮最后行动。
    local xsK = give(xs, "ziqiao__jink", Card.Spade, 13)
    local scQ = give(sunce, "ziqiao__jink", Card.Heart, 12)
    local han2 = give(hanAlly, "ziqiao__jink", Card.Club, 2)
    local wu1 = give(wuAlly, "ziqiao__jink", Card.Diamond, 1)

    local finalFrom, finalTo, finalWinner
    local spyPindian = fk.CreateSkill { name = "#test_sp_shengwei_spy" }
    spyPindian:addEffect(fk.PindianResultConfirmed, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return player.seat == 1 and data.reason == YUEPING
      end,
      on_refresh = function(self, event, target, player, data)
        finalFrom = data.fromCard.number
        finalTo = data.toCard.number
        finalWinner = data.winner
      end,
    })
    local spyInst = spyPindian:createSkill()
    Fk.skills[spyInst.name] = spyInst
    room:addSkill(spyInst)

    skill_test.withSkillRequests(room, YUEPING, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function() return { sunce } end,
    }, function()
      skill_test.withSkillRequests(room, YINGYANG, {
        askToChoice = function() return "ziqiao__skill_wu010_2-plus3" end,
      }, function()
        skill_test.withSkillRequests(room, SHENGWEI, {
          askToSkillInvoke = function() return true end,
          askToDiscard = function(_, who)
            if who == hanAlly then return { han2.id } end
            if who == wuAlly then return { wu1.id } end
            return {}
          end,
        }, function()
          FkTest.setNextReplies(xs, { replyPindian(xsK) })
          FkTest.setNextReplies(sunce, { replyPindian(scQ) })
          room.logic:trigger(fk.RoundEnd, xs, {})
        end)
      end)
    end)
    lu.assertEquals(finalFrom, 15, "声威加点后许劭应为 13+2=15（可超过13）")
    lu.assertEquals(finalTo, 14, "孙策鹰扬先封顶13再加吴方弃A应为 14")
    lu.assertIs(finalWinner, xs, "最终 15 > 14 许劭赢")

    -- 2. 验证下轮额定回合顺序：孙策被月评排到最后，座次不变
    local turnOrder = {}
    local spyTurn = fk.CreateSkill { name = "#test_sp_yueping_turn_order" }
    spyTurn:addEffect(fk.PreTurnStart, {
      global = true,
      can_refresh = function(self, event, target, player, data)
        return target == player
      end,
      on_refresh = function(self, event, target, player, data)
        table.insert(turnOrder, target.seat)
        data.turn_end = true
      end,
    })
    local spyTurnInst = spyTurn:createSkill()
    Fk.skills[spyTurnInst.name] = spyTurnInst
    room:addSkill(spyTurnInst)

    skill_test.withSkillRequests(room, YUEPING, {
      askToSkillInvoke = function() return false end,
    }, function()
      GameEvent.Round:create(RoundData:new {}):exec()
    end)
    lu.assertEquals(turnOrder, { 1, 2, 4, 3 }, "许劭赢月评应使3号位孙策下轮最后行动")
    lu.assertEquals(sunce.seat, 3, "原座次不变")

    -- 3. 再测对方赢（置首）及平局不重复选（且已选过孙策不能再选）
    clearCards(xs)
    clearCards(wuAlly)
    local xs4 = give(xs, "ziqiao__jink", Card.Spade, 4)
    local wu10 = give(wuAlly, "ziqiao__jink", Card.Heart, 10)
    local offered
    skill_test.withSkillRequests(room, YUEPING, {
      askToSkillInvoke = function() return true end,
      askToChoosePlayers = function(_, _, params)
        offered = params.targets
        return { wuAlly }
      end,
    }, function()
      skill_test.withSkillRequests(room, SHENGWEI, {
        askToSkillInvoke = function() return false end,
      }, function()
        FkTest.setNextReplies(xs, { replyPindian(xs4) })
        FkTest.setNextReplies(wuAlly, { replyPindian(wu10) })
        room.logic:trigger(fk.RoundEnd, xs, {})
      end)
    end)
    lu.assertFalse(table.contains(offered, sunce), "已评过的孙策不得再次被选")

    turnOrder = {}
    skill_test.withSkillRequests(room, YUEPING, {
      askToSkillInvoke = function() return false end,
    }, function()
      GameEvent.Round:create(RoundData:new {}):exec()
    end)
    lu.assertEquals(turnOrder, { 4, 1, 2, 3 }, "4号位赢月评应下轮第一个行动")

    -- 4. 全部对手都选过后，轮末仍可发动月评摸 1 张
    room:addTableMarkIfNeed(xs, "ziqiao_sp_yueping_chosen", hanAlly.id)
    local beforeAllChosen = xs:getHandcardNum()
    skill_test.withSkillRequests(room, YUEPING, {
      askToSkillInvoke = function() return true end,
    }, function()
      room.logic:trigger(fk.RoundEnd, xs, {})
    end)
    lu.assertEquals(xs:getHandcardNum(), beforeAllChosen + 1, "所有对手均受评后仍可轮末摸1张")
  end)
end

function Testziqiao_sp_batch02:testShu050SunqianShuomengAndQianya()
  local room = support.initBlankZiqiaoRoom { "shu", "wei", "wu", "han", "qun", "jin", "wei", "wu" }
  local sq, a, b, c = table.unpack(room.players, 1, 4)
  local SHUOMENG, QIANYA = "ziqiao__skill_shu050_1", "ziqiao__skill_shu050_2"

  inRoom(function()
    skill_test.installDualGenerals(room, sq, {
      main = "ziqiao_heg__shu050", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = sq
    sq.phase = Player.Play

    -- 1. 说盟：孙乾赢（9 vs 6）-> 孙乾对甲视为使用【远交近攻】（甲摸1、孙乾摸3）
    local sq9 = give(sq, "ziqiao__jink", Card.Spade, 9)
    local a6 = give(a, "ziqiao__jink", Card.Club, 6)
    FkTest.setNextReplies(sq, { replyPindian(sq9) })
    FkTest.setNextReplies(a, { replyPindian(a6) })
    useActive(room, sq, SHUOMENG, { a })
    lu.assertEquals(a:getHandcardNum(), 1)
    lu.assertEquals(sq:getHandcardNum(), 3)

    -- 2. 说盟平局（9 vs 9）：无远交近攻且已耗尽阶段次数
    sq:setSkillUseHistory(SHUOMENG, 0, Player.HistoryPhase)
    clearCards(sq)
    clearCards(a)
    local sqT = give(sq, "ziqiao__jink", Card.Spade, 9)
    local aT = give(a, "ziqiao__jink", Card.Heart, 9)
    FkTest.setNextReplies(sq, { replyPindian(sqT) })
    FkTest.setNextReplies(a, { replyPindian(aT) })
    useActive(room, sq, SHUOMENG, { a })
    lu.assertEquals(sq:getHandcardNum(), 0)
    lu.assertEquals(a:getHandcardNum(), 0)
    lu.assertEquals(sq:usedSkillTimes(SHUOMENG, Player.HistoryPhase), 1)

    -- 3. 孙乾输说盟 -> 甲对孙乾用【远交近攻】-> 孙乾发动谦雅令该牌无效并显示「谦雅」
    sq:setSkillUseHistory(SHUOMENG, 0, Player.HistoryPhase)
    local sq3 = give(sq, "ziqiao__jink", Card.Spade, 3)
    local a8 = give(a, "ziqiao__jink", Card.Heart, 8)
    skill_test.withSkillRequests(room, QIANYA, {
      askToSkillInvoke = function() return true end,
    }, function()
      FkTest.setNextReplies(sq, { replyPindian(sq3) })
      FkTest.setNextReplies(a, { replyPindian(a8) })
      useActive(room, sq, SHUOMENG, { a })
    end)
    lu.assertEquals(sq:getHandcardNum(), 0, "谦雅令远交近攻对孙乾无效")
    lu.assertEquals(a:getHandcardNum(), 0, "未对任何目标生效，甲不摸3")
    local st = statusEntry(sq, SP.QIANYA_MARK)
    lu.assertNotNil(st)
    lu.assertEquals(st.title, "谦雅")

    -- 4. 乙对孙乾与丙用【万箭齐发】：孙乾无需响应、丙受伤；他人回合结束标记仍在；孙乾下回合开始清除
    local sqHp, cHp = sq.hp, c.hp
    local aa = give(b, "ziqiao__archery_attack", Card.Heart, 1)
    FkTest.setNextReplies(c, { "__cancel" })
    room:useCard { from = b, tos = { sq, c }, card = aa }
    lu.assertEquals(sq.hp, sqHp, "谦雅期间万箭齐发对孙乾无效")
    lu.assertEquals(c.hp, cHp - 1, "其他目标丙照常响应并受伤")

    GameEvent.Turn:create(TurnData:new(b, "game_rule", {})):exec()
    lu.assertNotNil(statusEntry(sq, SP.QIANYA_MARK), "他人回合结束后谦雅标记应保留")

    GameEvent.Turn:create(TurnData:new(sq, "game_rule", {})):exec()
    lu.assertNil(statusEntry(sq, SP.QIANYA_MARK), "孙乾下回合开始应清除谦雅标记")

    -- 清除后杀照常生效
    local slash = give(b, "ziqiao__slash", Card.Spade, 7)
    FkTest.setNextReplies(sq, { "__cancel" })
    room:useCard { from = b, tos = { sq }, card = slash }
    lu.assertEquals(sq.hp, sqHp - 1, "谦雅结束后杀照常结算")
  end)
end

function Testziqiao_sp_batch02:testWei075JiangganDaoshuXiaoqiaoAndDaizui()
  local room = support.initBlankZiqiaoRoom { "wei", "shu", "wu", "han", "qun", "jin", "shu", "han" }
  local jg, a, xq, b = table.unpack(room.players, 1, 4)
  local DAOSHU, DAIZUI = "ziqiao__skill_wei075_1", "ziqiao__skill_wei075_2"

  inRoom(function()
    skill_test.installDualGenerals(room, jg, {
      main = "ziqiao_heg__wei075", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    skill_test.installDualGenerals(room, xq, {
      main = "ziqiao_heg__wu011", deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 命中：甲准备阶段，蒋干宣红桃，取乙红桃【桃】 -> 乙受 1 点伤害
    local bHeart = give(b, "ziqiao__peach", Card.Heart, 4)
    local bHp = b.hp
    skill_test.withSkillRequests(room, DAOSHU, {
      askToChoice = function() return "heart" end,
      askToChoosePlayers = function() return { b } end,
      askToChooseCard = function() return bHeart.id end,
    }, function()
      skill_test.withSkillRequests(room, DAIZUI, {
        askToSkillInvoke = function() return false end,
      }, function()
        GameEvent.Phase:create(PhaseData:new { who = a, reason = "game_rule", phase = Player.Start }):exec()
      end)
    end)
    lu.assertEquals(b.hp, bHp - 1, "盗书命中应对原持有者造成1点伤害")
    lu.assertTrue(table.contains(jg:getCardIds("h"), bHeart.id))
    lu.assertEquals(jg:usedSkillTimes(DAOSHU, Player.HistoryRound), 1)

    -- 2. 戴罪复原：杀被闪抵消不复原，真实造成伤害后复原
    local missSlash = give(jg, "ziqiao__slash", Card.Club, 7)
    local aJink = give(a, "ziqiao__jink", Card.Diamond, 2)
    FkTest.setNextReplies(a, { FkTest.ReplyCard(aJink, {}) })
    room:useCard { from = jg, tos = { a }, card = missSlash }
    lu.assertEquals(jg:usedSkillTimes(DAOSHU, Player.HistoryRound), 1, "杀被闪抵消不复原盗书")

    local hitSlash = give(jg, "ziqiao__slash", Card.Club, 8)
    skill_test.withSkillRequests(room, DAIZUI, {
      askToSkillInvoke = function() return true end,
    }, function()
      FkTest.setNextReplies(a, { "__cancel" })
      room:useCard { from = jg, tos = { a }, card = hitSlash }
    end)
    lu.assertEquals(jg:usedSkillTimes(DAOSHU, Player.HistoryRound), 0, "戴罪应复原本轮盗书")

    -- 3. 猜错普通黑桃：刚取来的黑桃不能原样交回（pattern 排除黑桃，仅红桃/方块合法）
    clearCards(jg)
    clearCards(b)
    local jgDiamond = give(jg, "ziqiao__jink", Card.Diamond, 5)
    local bSpade = give(b, "ziqiao__slash", Card.Spade, 9)
    local seenPattern
    skill_test.withSkillRequests(room, DAOSHU, {
      askToChoice = function() return "heart" end,
      askToChoosePlayers = function() return { b } end,
      askToChooseCard = function() return bSpade.id end,
      askToCards = function(_, _, params)
        seenPattern = Exppattern:Parse(params.pattern)
        return { jgDiamond.id }
      end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = b, reason = "game_rule", phase = Player.Start }):exec()
    end)
    lu.assertNotNil(seenPattern)
    lu.assertFalse(seenPattern:match(bSpade), "普通黑桃展示后不能原样交回")
    lu.assertTrue(seenPattern:match(jgDiamond), "不同花色的方块手牌可以交出")

    -- 4. 猜错小乔受红颜影响的黑桃（核心验收判例！）：
    -- 蒋干宣方块，取小乔黑桃（小乔红颜下展示为红桃）；牌入蒋干手按黑桃算，
    -- 黑桃 ~= 展示花色红桃，可以把同一张牌交回小乔！
    jg:setSkillUseHistory(DAOSHU, 0, Player.HistoryRound)
    clearCards(jg)
    clearCards(xq)
    local xqSpade = give(xq, "ziqiao__slash", Card.Spade, 10)
    -- 确认在小乔手中该牌受红颜影响视为红桃
    lu.assertEquals(Fk:getCardById(xqSpade.id).suit, Card.Heart)
    local seenXiaoqiaoPattern
    skill_test.withSkillRequests(room, DAOSHU, {
      askToChoice = function() return "diamond" end,
      askToChoosePlayers = function() return { xq } end,
      askToChooseCard = function() return xqSpade.id end,
      askToCards = function(_, _, params)
        seenXiaoqiaoPattern = Exppattern:Parse(params.pattern)
        return { xqSpade.id }
      end,
    }, function()
      GameEvent.Phase:create(PhaseData:new { who = xq, reason = "game_rule", phase = Player.Start }):exec()
    end)
    lu.assertNotNil(seenXiaoqiaoPattern)
    lu.assertTrue(seenXiaoqiaoPattern:match(xqSpade),
      "小乔黑桃展示为红桃、到蒋干手变为黑桃，与红桃不同，应可原样交回小乔")
    lu.assertTrue(table.contains(xq:getCardIds("h"), xqSpade.id), "该黑桃已交回小乔")
  end)
end

function Testziqiao_sp_batch02:testJin025ShichongYiyiPreviewAndSwap()
  local room = support.initBlankZiqiaoRoom { "jin", "wei", "shu", "wu", "han", "qun", "wei", "shu" }
  local sc, p2, p3, p4 = table.unpack(room.players, 1, 4)
  local YIYI = "ziqiao__skill_jin025_1"

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, sc, {
      main = "ziqiao_heg__jin025", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = sc
    sc.phase = Player.Play
    for i = 1, 7 do give(p2, "ziqiao__jink", Card.Spade, i) end
    for i = 1, 2 do give(p3, "ziqiao__jink", Card.Club, i) end
    for i = 1, 4 do give(p4, "ziqiao__jink", Card.Heart, i) end
  end)

  -- 1. 客户端发动前预览（石崇 0 张，另三人 7、2、4）：「预计摸至 5 张，随后弃至 2 张」，取消后手牌原样保留
  local seenPrompt
  client_room.run(room, function(clients)
    local me = clients[1]
    local client = ZiqiaoClient:new(ClientInstance.client)
    client.players, client.alive_players, client.current = clients, clients, me
    client.settings = { gameMode = "ziqiao_heg_mode" }
    function client:notifyUI() end
    local savedClient, savedSelf = ClientInstance, Self
    ClientInstance, Self = client, me
    local ok, err = pcall(function()
      local handler = ziqiaoPlayCardClass():new(me)
      handler:setup()
      lu.assertTrue(handler:skillButtonValidity(YIYI))
      handler.change = {}
      handler:selectSkill(YIYI, { selected = true })
      seenPrompt = handler.change._prompt
      handler:selectSkill(YIYI, { selected = false })
      handler:_finish()
    end)
    ClientInstance, Self = savedClient, savedSelf
    if not ok then error(err, 0) end
  end)
  lu.assertEquals(seenPrompt, "#ziqiao__skill_jin025_1-prompt:::5:2")
  lu.assertEquals(Fk:translate("#ziqiao__skill_jin025_1-prompt"), "亿亿：预计摸至 %arg 张，随后弃至 %arg2 张")

  inRoom(function()
    lu.assertEquals(sc:getHandcardNum(), 0, "取消后石崇手牌原样保留")

    -- 2. 石崇 3 张手牌，另三人 7、2、4 -> 摸 5 至 8，弃 6 至 2，选 4 张的乙（p4）交换
    for i = 1, 3 do give(sc, "ziqiao__jink", Card.Diamond, i) end
    local p4Old = table.simpleClone(p4:getCardIds("h"))
    local discardedSix
    skill_test.withSkillRequests(room, YIYI, {
      askToDiscard = function(self, who, params)
        lu.assertEquals(params.min_num, 6)
        discardedSix = table.slice(who:getCardIds("h"), 1, 7)
        if not params.skip then self:throwCard(discardedSix, params.skill_name, who, who) end
        return discardedSix
      end,
      askToChoosePlayers = function(_, _, params)
        lu.assertTrue(table.contains(params.targets, sc), "石崇应可选自己")
        lu.assertTrue(table.contains(params.targets, p4))
        lu.assertFalse(table.contains(params.targets, p2), "7张>6张的角色不可选")
        return { p4 }
      end,
    }, function()
      useActive(room, sc, YIYI, {})
    end)
    lu.assertEquals(sc:getHandcardNum(), 2, "选乙交换后石崇保留自己余下2张")
    lu.assertEquals(p4:getHandcardNum(), 6, "乙获得这6张弃牌")
    for _, cid in ipairs(p4Old) do
      lu.assertEquals(room:getCardArea(cid), Card.DiscardPile, "乙原有4张进入弃牌堆")
    end
    for _, cid in ipairs(discardedSix) do
      lu.assertTrue(table.contains(p4:getCardIds("h"), cid))
    end

    -- 3. 改选石崇自己交换：2 张余牌进弃牌堆，取回刚才弃下的牌
    sc:setSkillUseHistory(YIYI, 0, Player.HistoryPhase)
    clearCards(sc)
    clearCards(p2)
    clearCards(p3)
    clearCards(p4)
    for i = 1, 3 do give(sc, "ziqiao__jink", Card.Diamond, i) end
    for i = 1, 7 do give(p2, "ziqiao__jink", Card.Spade, i) end
    for i = 1, 2 do give(p3, "ziqiao__jink", Card.Club, i) end
    for i = 1, 4 do give(p4, "ziqiao__jink", Card.Heart, i) end
    local selfDiscarded
    skill_test.withSkillRequests(room, YIYI, {
      askToDiscard = function(self, who, params)
        selfDiscarded = table.slice(who:getCardIds("h"), 1, params.min_num + 1)
        if not params.skip then self:throwCard(selfDiscarded, params.skill_name, who, who) end
        return selfDiscarded
      end,
      askToChoosePlayers = function() return { sc } end,
    }, function()
      useActive(room, sc, YIYI, {})
    end)
    lu.assertEquals(sc:getHandcardNum(), 6, "选自己交换应取回6张弃牌、丢掉2张余牌")
    for _, cid in ipairs(selfDiscarded) do
      lu.assertTrue(table.contains(sc:getCardIds("h"), cid))
    end
  end)
end

function Testziqiao_sp_batch02:testHan035KongrongMingshiAndLirang()
  local room = support.initBlankZiqiaoRoom { "han", "wei", "shu", "wu", "qun", "jin", "wei", "shu" }
  local kr, src, ally = room.players[1], room.players[2], room.players[3]
  local MINGSHI, LIRANG = "ziqiao__skill_han035_1", "ziqiao__skill_han035_2"

  inRoom(function()
    killSeatsFrom(room, 5)
    skill_test.installDualGenerals(room, kr, {
      main = "ziqiao_heg__han035", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end

    -- 1. 来源单亮且双方均无牌 -> 名士仍可减伤至 0
    src:hideGeneral(true)
    local hpBefore = kr.hp
    skill_test.withSkillRequests(room, MINGSHI, {
      askToSkillInvoke = function() return true end,
    }, function()
      room:damage { from = src, to = kr, damage = 1 }
    end)
    lu.assertEquals(kr.hp, hpBefore, "来源有暗将时即使双方无牌也可减伤至0")

    -- 2. 来源全明时，孔融无牌或来源无牌均不能发动名士
    src:revealGeneral(true)
    give(src, "ziqiao__jink", Card.Spade, 2)
    local asked = false
    skill_test.withSkillRequests(room, MINGSHI, {
      askToSkillInvoke = function() asked = true; return true end,
    }, function()
      room:damage { from = src, to = kr, damage = 1 }
    end)
    lu.assertFalse(asked, "来源全明且孔融无牌时不能发动名士")
    lu.assertEquals(src:getHandcardNum(), 1)

    clearCards(src)
    give(kr, "ziqiao__jink", Card.Spade, 3)
    asked = false
    skill_test.withSkillRequests(room, MINGSHI, {
      askToSkillInvoke = function() asked = true; return true end,
    }, function()
      room:damage { from = src, to = kr, damage = 1 }
    end)
    lu.assertFalse(asked, "来源全明且来源无牌时不能发动名士")
    lu.assertEquals(kr:getHandcardNum(), 1)

    -- 3. 来源全明且双方有牌：孔融 1 手 1 装备，甲 3 手 -> 弃装备与甲 1 手后孔融 1 手 < 甲 2 手 -> 孔融摸 1 张
    kr.hp = kr.maxHp
    clearCards(kr)
    clearCards(src)
    clearCards(ally)
    give(kr, "ziqiao__jink", Card.Club, 1)
    local eq = room:printCard("ziqiao__crossbow", Card.Club, 2)
    room:moveCardTo(eq, Card.PlayerEquip, kr, fk.ReasonPut, "test")
    local s1 = give(src, "ziqiao__jink", Card.Heart, 1)
    give(src, "ziqiao__jink", Card.Heart, 2)
    give(src, "ziqiao__jink", Card.Heart, 3)

    -- 同时测试礼让每阶段限 3 张 + 名士弃自己装备联动（甲手牌不归孔融分配）
    -- 先在同阶段假定礼让已转交 2 张，剩余 1 张额度；名士弃掉装备 eq 时只能分配 eq，不分配 s1
    room:setPlayerMark(kr, "ziqiao_sp_lirang_given-phase", 2)
    local lirangOfferedCards, lirangMax
    skill_test.withSkillRequests(room, MINGSHI, {
      askToSkillInvoke = function() return true end,
      askToDiscard = function(self, who, params)
        if not params.skip then self:throwCard({ eq.id }, params.skill_name, who, who) end
        return { eq.id }
      end,
      askToChooseCard = function() return s1.id end,
    }, function()
      skill_test.withSkillRequests(room, LIRANG, {
        askToYiji = function(_, _, params)
          lirangOfferedCards = params.cards
          lirangMax = params.max_num
          return { [ally.id] = { eq.id } }
        end,
      }, function()
        room:damage { from = src, to = kr, damage = 1 }
      end)
    end)
    lu.assertEquals(lirangOfferedCards, { eq.id }, "名士弃掉的自己装备触发礼让，对方手牌不归孔融分配")
    lu.assertEquals(lirangMax, 1, "已交2张后本阶段礼让剩余额度为1")
    lu.assertTrue(table.contains(ally:getCardIds("h"), eq.id))
    lu.assertEquals(kr:getMark("ziqiao_sp_lirang_given-phase"), 3)
    lu.assertEquals(kr:getHandcardNum(), 2, "弃后孔融1手<甲2手，孔融摸1张至2手")

    -- 4. 弃牌阶段一次弃 4 张，礼让最多交 3 张
    room:setPlayerMark(kr, "ziqiao_sp_lirang_given-phase", 0)
    clearCards(kr)
    clearCards(ally)
    local d = {}
    for i = 1, 4 do d[i] = give(kr, "ziqiao__jink", Card.Diamond, i) end
    local discardMaxOffered
    skill_test.withSkillRequests(room, LIRANG, {
      askToYiji = function(_, _, params)
        discardMaxOffered = params.max_num
        return { [ally.id] = { d[1].id, d[2].id, d[3].id } }
      end,
    }, function()
      room:throwCard({ d[1].id, d[2].id, d[3].id, d[4].id }, "phase_discard", kr, kr)
    end)
    lu.assertEquals(discardMaxOffered, 3, "一次弃4张礼让上限仍为3")
    lu.assertEquals(ally:getHandcardNum(), 3)
  end)
end

function Testziqiao_sp_batch02:testJin019XunyiMingliAndXuyi()
  local room = support.initBlankZiqiaoRoom { "jin", "jin", "wei", "shu", "wu", "han", "qun", "wei" }
  local xy, ally, enemy, other1 = table.unpack(room.players, 1, 4)
  local MINGLI = "ziqiao__skill_jin019_1"

  inRoom(function()
    killSeatsFrom(room, 6)
    skill_test.installDualGenerals(room, xy, {
      main = "ziqiao_heg__jin019", deputy = "ziqiao_test__jin_2", kingdom = "jin",
    })
    for _, pl in ipairs(room.players) do clearCards(pl) end
    room.current = xy
    xy.phase = Player.Play

    -- 1. 明礼：5 人在场最多选 2 人；队友上限 4 现 2 血 3 手 -> 补 1 至 4；
    -- 异势力乙上限 3 现 4 手（含 2 黑桃）-> 不补牌，展示并弃尽 2 黑桃
    ally.maxHp = 4
    ally.hp = 2
    for i = 1, 3 do give(ally, "ziqiao__jink", Card.Club, i) end

    enemy.maxHp = 3
    enemy.hp = 3
    local sp1 = give(enemy, "ziqiao__jink", Card.Spade, 5)
    local sp2 = give(enemy, "ziqiao__jink", Card.Spade, 6)
    local ht1 = give(enemy, "ziqiao__jink", Card.Heart, 7)
    local dm1 = give(enemy, "ziqiao__jink", Card.Diamond, 8)

    local mingliSkill = Fk.skills[MINGLI]
    lu.assertEquals(mingliSkill:getMaxTargetNum(xy), 2, "5人在场向下取整最多选2人")

    skill_test.withSkillRequests(room, MINGLI, {
      askToChoice = function(_, _, params)
        lu.assertTrue(table.contains(params.choices, "spade"))
        return "spade"
      end,
    }, function()
      useActive(room, xy, MINGLI, { ally, enemy })
    end)
    lu.assertEquals(ally:getHandcardNum(), 4, "队友摸至体力上限4")
    lu.assertEquals(enemy:getHandcardNum(), 2, "异势力乙原有4张被弃尽2张黑桃剩2张")
    lu.assertEquals(room:getCardArea(sp1), Card.DiscardPile)
    lu.assertEquals(room:getCardArea(sp2), Card.DiscardPile)
    lu.assertTrue(table.contains(enemy:getCardIds("h"), ht1.id))
    lu.assertTrue(table.contains(enemy:getCardIds("h"), dm1.id))

    -- 2. 虚仪：本轮先敌受伤，再队友受伤 -> 受伤荀顗回 1 血；次轮荀顗先受伤，再队友受伤 -> 两次均不回
    xy.hp = 2
    room:clearHistory(Player.HistoryRound)
    -- 轮 1：敌人先伤，再队友伤
    room:damage { from = other1, to = enemy, damage = 1 }
    lu.assertEquals(xy.hp, 2)
    room:damage { from = other1, to = ally, damage = 1 }
    lu.assertEquals(xy.hp, 3, "同势力首次受伤为队友，荀顗回复1点体力")
    -- 同轮队友再次受伤不再触发
    xy.hp = 2
    room:damage { from = other1, to = ally, damage = 1 }
    lu.assertEquals(xy.hp, 2, "同轮第二次同势力受伤不再触发虚仪")

    -- 轮 2：荀顗自己先伤，再队友伤 -> 两次均不回
    room:clearHistory(Player.HistoryRound)
    xy.hp = 3
    room:damage { from = other1, to = xy, damage = 1 }
    lu.assertEquals(xy.hp, 2)
    room:damage { from = other1, to = ally, damage = 1 }
    lu.assertEquals(xy.hp, 2, "本轮荀顗先受伤已占掉首次同势力受伤名额，队友再伤不回复")
  end)
end

return { name = "ziqiao_sp_batch02" }
