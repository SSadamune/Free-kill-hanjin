-- 调虎离山移出、玉玺多持有势力与公共查询的真实房间用例。
--
-- 收录于默认 cards 分组，单独验证可用
--   python scripts/test.py --file tests/ziqiao_removed_cards.lua
-- 运行。 本文件只依赖现有 support 夹具，不修改共享运行时或全局测试配置。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local H = require "packages.hegemony.util"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local client_room = __dofile("../../../tests/support/client_room.lua")

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end
local function p(n) return FkTest.room:getPlayerById(n) end

--- 按玩家 id 安装测试将，避免依赖 room.players 的排列顺序。
local function installById(room, kingdoms)
  for id, kingdom in ipairs(kingdoms) do
    local player = room:getPlayerById(id)
    skill_test.installDualGenerals(room, player, {
      main = "ziqiao_test__" .. kingdom .. "_1",
      deputy = "ziqiao_test__" .. kingdom .. "_2",
      kingdom = kingdom,
    })
  end
end

local function equipJade(player, suit, number)
  local room = FkTest.room
  local card = room:printCard("ziqiao__jade_seal", suit, number)
  room:obtainCard(player, card, false, fk.ReasonJustMove)
  room:moveCardIntoEquip(player, card, "test", false, player)
  return card
end

local function give(player, name, suit, number)
  local room = FkTest.room
  local card = room:printCard(name, suit, number)
  room:obtainCard(player, card, false, fk.ReasonJustMove)
  return card
end

local function useLure(room, from, tos)
  local card = room:printCard("ziqiao__lure_tiger", Card.Heart, 2)
  room:obtainCard(from, card, false, fk.ReasonJustMove)
  room:useCard(UseCardData:new {
    from = from, tos = tos, card = card, extra_data = {},
  })
  return card
end

Testziqiao_removed_cards = {
  setup = function()
    local room = support.initZiqiaoRoom()
    inRoom(function() room.current = room.players[1] end)
  end,
  tearDown = support.clearRoom,
}

function Testziqiao_removed_cards:testLastMemberDiesDuringTargetOrDyingEvent()
  local room = FkTest.room
  local user, victim = p(1), p(2)
  inRoom(function()
    installById(room, {"wei", "jin", "shu", "qun", "wei", "wei", "shu", "qun"})
    local slash = Fk:cloneCard("ziqiao__slash")
    local sword = Fk.skills.ziqiao__chixiao_sword_skill
    room:moveCardIntoEquip(user, give(user, "ziqiao__chixiao_sword", Card.Spade, 6), "test", false, user)
    lu.assertTrue(sword:getSkeleton().ziqiaoTargetPreview(user, victim, slash))
    room:killPlayer {who = victim}
    lu.assertTrue(victim.dead)
    lu.assertNil(H.getKingdomPlayersNum(room).jin)
    lu.assertEquals(H.getKingdomPlayersNum(room, true).jin, 1)
    lu.assertFalse(H.isBigKingdomPlayer(victim))
    lu.assertTrue(H.isBigKingdomPlayer(user))
    room:handleAddLoseSkills(user, "ziqiao__skill_jinwei030_2", nil, false, true)
    lu.assertFalse(Fk.skills.ziqiao__skill_jinwei030_2:triggerable(fk.EnterDying, victim, user, {who = victim}))
    lu.assertFalse(sword:triggerable(fk.TargetSpecified, user, user, {card = slash, to = victim}))
    lu.assertFalse(sword:getSkeleton().ziqiaoTargetPreview(user, victim, slash))
    local size = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.kingdom_size"
    lu.assertEquals(size.sameSize(room, victim), {})
  end)
end

function Testziqiao_removed_cards:testJadeSealMultipleHolderKingdomsAreAllBig()
  local room = FkTest.room
  local p1, p2, p3, p4, p5, p6 = p(1), p(2), p(3), p(4), p(5), p(6)
  inRoom(function()
    installById(room, {"wei", "wu", "shu", "qun", "wei", "wu", "shu", "qun"})
    equipJade(p1, Card.Spade, 2)
    equipJade(p2, Card.Heart, 2)
  end)
  inRoom(function()
    lu.assertTrue(H.isBigKingdomPlayer(p1), "魏持有者的势力应为大势力")
    lu.assertTrue(H.isBigKingdomPlayer(p2), "吴持有者的势力也应为大势力")
    lu.assertTrue(H.isBigKingdomPlayer(p5), "同属魏的未持有者也应是大势力角色")
    lu.assertTrue(H.isBigKingdomPlayer(p6), "同属吴的未持有者也应是大势力角色")
    lu.assertFalse(H.isBigKingdomPlayer(p3), "蜀不是玉玺持有势力")
    lu.assertFalse(H.isBigKingdomPlayer(p4), "群不是玉玺持有势力")
    lu.assertTrue(H.isSmallKingdomPlayer(p3))
    lu.assertTrue(H.isSmallKingdomPlayer(p4))
    local mapper = H.getKingdomPlayersNum(room, false)
    lu.assertEquals(mapper.wei, 2)
    lu.assertEquals(mapper.wu, 2)
  end)
end

function Testziqiao_removed_cards:testRemovedJadeHolderExcludedFromKingdomAndMapper()
  local room = FkTest.room
  local p1, p2, p3 = p(1), p(2), p(3)
  inRoom(function()
    -- p1 为唯一的魏；p2 为唯一的吴；其余为蜀/群。
    installById(room, {"wei", "wu", "shu", "qun", "shu", "qun", "shu", "qun"})
    equipJade(p1, Card.Spade, 2)
    equipJade(p2, Card.Heart, 2)
    room:setPlayerMark(p1, MarkEnum.PlayerRemoved .. "-turn", 1)
  end)
  inRoom(function()
    lu.assertTrue(p1:isRemoved())
    -- 移出者仍留在房间列表中：胜负与天然野心家需要继续计入。
    lu.assertTrue(table.contains(room.alive_players, p1),
      "room.alive_players 不能删除移出者")
    lu.assertFalse(table.contains(room:getAlivePlayers(), p1),
      "常规角色查询须排除移出者")

    lu.assertTrue(H.isBigKingdomPlayer(p2), "另一玉玺持有势力仍为大")
    lu.assertFalse(H.isBigKingdomPlayer(p1), "移出者本身不是大势力角色")
    lu.assertFalse(H.isBigKingdomPlayer(p3), "蜀仍不是持有势力")
    lu.assertTrue(H.isSmallKingdomPlayer(p3))

    local mapper = H.getKingdomPlayersNum(room, false)
    -- 扣到 0 也必须保留键：上游存在 mapper[kingdom] < number 的锁定调用。
    lu.assertEquals(mapper.wei, 0)
    lu.assertEquals(mapper.wu, 1)
    lu.assertTrue(mapper.wei < #room.players // 2)
    lu.assertEquals(H.getKingdomPlayersNum(room, true).wei, 0)
    lu.assertEquals(H.getSameKingdomPlayersNum(room, p1), 0)
    lu.assertEquals(H.getSameKingdomPlayersNum(room, p2), 1)
  end)
end

function Testziqiao_removed_cards:testLureTigerPreventsCurrentAndDyingThenReturnsBeforePojun()
  local room = FkTest.room
  local p1, p2, p3, p4 = p(1), p(2), p(3), p(4)
  local pojunCard
  inRoom(function()
    installById(room, {"wei", "wei", "shu", "qun", "shu", "qun", "shu", "qun"})
    room.current = p1
    p4.hp = 0
    room:handleAddLoseSkills(p3, "ziqiao__skill_wu020_2", nil, false, false)
    pojunCard = give(p3, "ziqiao__slash", Card.Spade, 7)
    -- p1 是当前回合角色；p3 是正常目标；p4 是濒死角色。
    useLure(room, p2, { p1, p3 })
    useLure(room, p2, { p4 })
  end)

  lu.assertFalse(p1:isRemoved(), "当前回合角色不能被移出")
  lu.assertFalse(p4:isRemoved(), "濒死角色不能被移出")
  lu.assertTrue(p3:isRemoved(), "其他目标应真实移出")
  lu.assertEquals(p3:getMark(MarkEnum.PlayerRemoved .. "-turn"), 1)

  inRoom(function()
    lu.assertFalse(p3:hasSkill("ziqiao__skill_wu020_2"),
      "Skill:isEffectable 应当在扣费/计数前令移出者技能不可发动")
    local slash = Fk:cloneCard("slash")
    lu.assertTrue(p3:prohibitUse(slash), "移出者不能使用牌")
    lu.assertTrue(p3:prohibitResponse(slash), "移出者不能打出牌")
    lu.assertTrue(p2:isProhibited(p3, slash), "移出者不能成为牌的目标")

    local hp = p3.hp
    room:loseHp(p3, 1)
    lu.assertEquals(p3.hp, hp, "移出者不能失去体力")
    room:damage { to = p3, damage = 1 }
    lu.assertEquals(p3.hp, hp, "移出者不能受到伤害")
    p3.hp = p3.maxHp - 1
    room:recover { who = p3, num = 1 }
    lu.assertEquals(p3.hp, p3.maxHp - 1, "移出者不能回复体力")
  end)

  local seen = {}
  inRoom(function()
    room:moveCards {
      ids = { pojunCard.id }, from = p3, toArea = Card.Void,
      moveReason = fk.ReasonJustMove, moveVisible = false,
    }
    room:addSkill("ziqiao__wu020_pojun_rule")
    local turn = GameEvent.Turn:create(TurnData:new(p1, "game_rule", { Player.Finish }))

    local skel = fk.CreateSkill { name = "#ziqiao_removed_order_probe" }
    -- TurnStart 时 Turn 事件才完成入栈并取得正式 id，破军待归列表要用这个 id。
    skel:addEffect(fk.TurnStart, {
      global = true,
      priority = -1000,
      mute = true,
      can_trigger = function(self, event, target, player)
        return target == player
      end,
      on_cost = Util.TrueFunc,
      on_use = function()
        local turnEvent = room.logic:getCurrentEvent():findParent(GameEvent.Turn, true)
        room:setTag("ziqiao_wu020_pojun_pending", {
          { target = p3.id, turn = turnEvent.id, ids = { pojunCard.id } },
        })
      end,
    })
    -- priority -2：晚于移回角色的 -1，早于 Turn exit 中的破军牌移回。
    skel:addEffect(fk.TurnEnd, {
      global = true,
      priority = -2,
      mute = true,
      can_trigger = function(self, event, target, player)
        return target == player
      end,
      on_cost = Util.TrueFunc,
      on_use = function()
        seen.removed = p3:isRemoved()
        seen.cardArea = room:getCardArea(pojunCard.id)
      end,
    })
    local probe = skel:createSkill()
    Fk.skills[probe.name] = probe
    for _, sub in ipairs(probe.related_skills or {}) do
      Fk.skills[sub.name] = sub
    end
    room:addSkill(probe)
    turn:exec()
  end)

  lu.assertFalse(seen.removed, "角色移回应先于破军牌移回")
  lu.assertEquals(seen.cardArea, Card.Void, "角色移回时破军牌仍在游戏外")
  lu.assertFalse(p3:isRemoved(), "回合结束时角色应移回")
  inRoom(function()
    lu.assertTrue(p3:hasSkill("ziqiao__skill_wu020_2"), "移回后技能恢复")
  end)
  lu.assertEquals(room:getCardArea(pojunCard.id), Card.PlayerHand,
    "破军牌应在角色移回后回到手牌")
  lu.assertTrue(table.contains(p3:getCardIds("h"), pojunCard.id))
end

function Testziqiao_removed_cards:testLureResolvesSeparatelyButAllDuePlayersReturnTogether()
  local room = FkTest.room
  local notices = {}
  local done = inRoom(function()
    installById(room, {"wei", "wei", "shu", "qun", "shu", "qun", "shu", "qun"})
    local before, current, first, other, blocked, dying =
      room.players[2], room.players[4], room.players[5], room.players[6], room.players[7], room.players[8]
    room:setCurrent(current)
    local original = room.logic.trigger
    function room.logic:trigger(timing, target, data, ...)
      if timing == H.PlayerRemoved then
        table.insert(notices, { target.seat, first:isRemoved(), before:isRemoved(), other:isRemoved(),
          blocked:isRemoved(), other:getMark("@@lure_tiger-turn") })
      end
      local result, triggered = original(self, timing, target, data, ...)
      if timing == fk.TurnStart and target == current then
        useLure(room, current, { first, before })
        local Removed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
        dying.dying = true
        Removed.removeGroupForTurn(room, { blocked, other, other, current, dying, first })
        dying.dying = false
        -- 七号位另有未到期的移出效果。本回合标记清除，但不产生移回通知。
        room:setPlayerMark(blocked, MarkEnum.PlayerRemoved, 1)
      end
      return result, triggered
    end
    GameEvent.Turn:create(TurnData:new(current, "game_rule", { Player.Finish })):exec()
    room.logic.trigger = original
    lu.assertEquals(blocked:getMark(MarkEnum.PlayerRemoved .. "-turn"), 0)
    lu.assertTrue(blocked:isRemoved())
    return true
  end)
  lu.assertTrue(done)
  lu.assertEquals(notices, {
    { 5, true, false, false, false, 0 }, { 2, true, true, false, false, 0 },
    { 6, true, true, true, true, 1 }, { 7, true, true, true, true, 1 },
    { 5, false, false, false, true, 0 }, { 6, false, false, false, true, 0 },
    { 2, false, false, false, true, 0 },
  })
end

function Testziqiao_removed_cards:testRemovedPlayerSkillEffectIsPrevented()
  local room = FkTest.room
  local p3 = p(3)
  inRoom(function()
    installById(room, {"wei", "wei", "wei", "wei", "wei", "wei", "wei", "wei"})
    room:setPlayerMark(p3, MarkEnum.PlayerRemoved .. "-turn", 1)
  end)
  local called = false
  inRoom(function()
    local skill = assert(Fk.skills["ziqiao__skill_wu020_2"], "missing probe skill")
    room:useSkill(p3, skill, function() called = true end, {})
  end)
  lu.assertFalse(called, "移出者的技能效果不应执行")
end

function Testziqiao_removed_cards:testRemovedPlayerExcludedFromCountsAndHandMaximum()
  local room, player, absent = FkTest.room, p(1), p(3)
  inRoom(function()
    for _ = 1, 12 do
      give(player, "ziqiao__slash", Card.Club, 2)
      give(absent, "ziqiao__jink", Card.Heart, 2)
    end
    give(absent, "ziqiao__jink", Card.Heart, 3)
    lu.assertFalse(Adaptation.conditionSatisfied(room, player, "fujia"))

    room:setPlayerMark(absent, MarkEnum.PlayerRemoved .. "-turn", 1)
    lu.assertEquals(#room:getPresentPlayers(), #room.alive_players - 1)
    lu.assertFalse(table.contains(room:getAlivePlayers(), absent))
    lu.assertFalse(table.contains(room:getOtherPlayers(player, false), absent))
    lu.assertTrue(table.contains(room:getOtherPlayers(player, false, true), absent),
      "引擎明置转野使用的全员查询仍须包含移出角色")
    lu.assertTrue(table.contains(room.alive_players, absent))
    lu.assertTrue(Adaptation.conditionSatisfied(room, player, "fujia"))
    client_room.run(room, function(clients, client)
      local me = client:getPlayerById(player.id)
      lu.assertEquals(#client:getPresentPlayers(), #room.alive_players - 1)
      lu.assertTrue(Adaptation.conditionSatisfied(client, me, "fujia"))
    end)

    room:setPlayerMark(absent, MarkEnum.PlayerRemoved .. "-turn", 0)
    lu.assertFalse(Adaptation.conditionSatisfied(room, player, "fujia"))
  end)
end

function Testziqiao_removed_cards:testSharedChooserRejectsRemovedTargetsAndStaleReplies()
  local room, player, present, absent = FkTest.room, p(1), p(2), p(3)
  inRoom(function()
    room:setPlayerMark(absent, MarkEnum.PlayerRemoved .. "-turn", 1)
    local none = room:askToChoosePlayers(player, {
      targets = { absent }, min_num = 1, max_num = 1, cancelable = false,
    })
    lu.assertEquals(none, {})
    local request = Request:new(player, "AskForUseActiveSkill")
    request._asked = true
    request.result[player.id] = FkTest.ReplyChoosePlayer({ absent })
    lu.assertEquals(request:getResult(player), "")
  end)
  inRoom(function()
    local askActive = room.askToUseActiveSkill
    local sentTargets
    room.askToUseActiveSkill = function(_, _, params)
      sentTargets = params.extra_data.targets
      return true, { targets = { present } }
    end
    local chosen = room:askToChoosePlayers(player, {
      targets = { absent, present }, min_num = 1, max_num = 1, cancelable = false,
    })
    room.askToUseActiveSkill = askActive
    lu.assertEquals(sentTargets, { present.id })
    lu.assertEquals(#chosen, 1)
    lu.assertIs(chosen[1], present)
  end)
end

function Testziqiao_removed_cards:testClientChooserDoesNotAllowRemovedTarget()
  local room, player, present, absent = FkTest.room, p(1), p(2), p(3)
  inRoom(function()
    room:setPlayerMark(absent, MarkEnum.PlayerRemoved .. "-turn", 1)
    client_room.run(room, function(_, clientRoom)
      local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
      local data = {
        targets = { absent.id, present.id }, num = 1, min_num = 1, pattern = "",
      }
      local skill = Fk.skills.choose_players_skill
      local oldData = skill._extra_data
      skill._extra_data = data
      local handler = client.request_handlers.AskForUseActiveSkill:new(
        clientRoom:getPlayerById(player.id), { skill.name, "", true, data })
      handler:setup()
      lu.assertFalse(handler:targetValidity(absent.id))
      lu.assertTrue(handler:targetValidity(present.id))
      handler:update("Photo", present.id, "click", { selected = true })
      lu.assertEquals(handler.selected_targets, { present.id })
      handler:_finish()
      skill._extra_data = oldData
    end)
  end)
end

-- 词条「移出游戏/移回游戏」的两组对照。逐目标移出也须在回合末同时移回。
local function checkGuian(useWumei)
  local room = FkTest.room
  lu.assertTrue(inRoom(function()
    local current, a, b, c, d, e, zhanglu, f = table.unpack(room.players)
    skill_test.installBlankGenerals(room, {"wei", "wei", "shu", "wei", "shu", "shu", "qun", "wu"})
    skill_test.installDualGenerals(room, current, {
      main = "ziqiao_heg__wei100", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    for _, who in ipairs(room.players) do who:throwAllCards("he") end
    skill_test.installDualGenerals(room, zhanglu, {
      main = "ziqiao_heg__qunwei048", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    room:setCurrent(current)
    -- 只有A、B不是周宣使用【过河拆桥】的合法目标。魏、蜀各三人。
    for _, who in ipairs({ c, d, e, zhanglu, f }) do give(who, "ziqiao__jink", Card.Heart, 3) end
    lu.assertTrue(H.isBigKingdomPlayer(a) and H.isBigKingdomPlayer(b))
    local turn = TurnData:new(current, "game_rule", {})
    local states = {}
    skill_test.withSkillRequests(room, "ziqiao__skill_qunwei048_2", {
      askToChoosePlayers = function(_, who)
        lu.assertIs(who, zhanglu)
        table.insert(states, { H.isBigKingdomPlayer(c), H.isBigKingdomPlayer(d) })
        return { zhanglu }
      end,
    }, function()
      if useWumei then
        local cost = give(current, "ziqiao__dismantlement", Card.Heart, 12)
        turn.reason, turn.extra_data = "ziqiao__skill_wei100_1", { ziqiao_wumei = true }
        skill_test.withSkillRequests(room, turn.reason, {
          askToDiscard = function() return { cost.id } end,
        }, function() room.logic:trigger(fk.TurnStart, current, turn) end)
      else
        useLure(room, current, { a, b })
      end
      lu.assertTrue(a:isRemoved() and b:isRemoved())
      lu.assertEquals(#room:getPresentPlayers(), 6)
      lu.assertEquals(states, useWumei and {} or { { false, true }, { true, true } })
      room.logic:trigger(fk.TurnEnd, current, turn)
      lu.assertEquals(#room:getPresentPlayers(), 8)
      lu.assertEquals(states, useWumei and {} or { { false, true }, { true, true } })
      lu.assertEquals(zhanglu:getHandcardNum(), useWumei and 1 or 3)
    end)
    return true
  end))
end

function Testziqiao_removed_cards:testGuianWumeiPreservesTiedKingdoms()
  checkGuian(true)
end

function Testziqiao_removed_cards:testGuianLureChangesBigKingdomsTwiceOnlyOnRemoval()
  checkGuian(false)
end

local function checkShuairan(usePianan)
  local room = FkTest.room
  lu.assertTrue(inRoom(function()
    local liuzhang, a, b, c, d, e, f, shenpei = table.unpack(room.players)
    skill_test.installBlankGenerals(room, {"qun", "qun", "wei", "wei", "wei", "wei", "qun", "qun"})
    skill_test.installDualGenerals(room, liuzhang, {
      main = "ziqiao_heg__qun094", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    skill_test.installDualGenerals(room, shenpei, {
      main = "ziqiao_heg__qun063", deputy = "ziqiao_test__qun_2", kingdom = "qun",
    })
    room:setCurrent(liuzhang)
    for _, who in ipairs(room.players) do who:throwAllCards("he") end
    -- F、审配、刘璋、A成队列。两端离开后，中间两人仍成队列。
    lu.assertEquals(#H.getFormationRelation(shenpei), 3)
    for _, who in ipairs({ liuzhang, shenpei }) do who.hp = who.maxHp - 2 end
    if usePianan then
      liuzhang.phase = Player.Play
      skill_test.withSkillRequests(room, "ziqiao__skill_qun094_1", {
        askToSkillInvoke = Util.TrueFunc,
        askToChoosePlayers = function() return { b, c, d, e, shenpei } end,
      }, function() room.logic:trigger(fk.EventPhaseStart, liuzhang, {}) end)
    else
      useLure(room, liuzhang, { a, f })
    end
    lu.assertTrue(a:isRemoved() and f:isRemoved())
    lu.assertEquals(#room:getPresentPlayers(), 6)
    for _, who in ipairs({ liuzhang, shenpei }) do
      lu.assertEquals(who.maxHp - who.hp, usePianan and 1 or 0)
    end
    local hands = {}
    for _, who in ipairs(room.players) do hands[who] = who:getHandcardNum() end
    room.logic:trigger(fk.TurnEnd, liuzhang, TurnData:new(liuzhang, "game_rule", {}))
    lu.assertEquals(#room:getPresentPlayers(), 8)
    for _, who in ipairs(room.players) do
      lu.assertEquals(who:getHandcardNum() - hands[who], who.kingdom == "qun" and 1 or 0)
    end
    return true
  end))
end

function Testziqiao_removed_cards:testShuairanPiananRecoversOnceAndDrawsOnce()
  checkShuairan(true)
end

function Testziqiao_removed_cards:testShuairanLureRecoversTwiceButDrawsOnce()
  checkShuairan(false)
end

return { name = "ziqiao_removed_cards" }
