-- 广覆盖：正式武将/翼从及旗授予技能的主动按钮查询，必须使用真实 ClientPlayer。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local ReqPlayCard = require "ltk.core.request_type.play_card"
local ActiveSkillLimits = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.active_skill_limits"

local YONGLIANG = "ziqiao__skill_han015_1"   -- 效果声明：出牌阶段限一次
local FENYUE = "ziqiao__skill_han013_1"      -- 骨架声明：函数（席面势力数）
local POZHU = "ziqiao__skill_jin006_2"       -- 效果声明：函数（三陈复原数）
local CRUISE = "ziqiao__skill_jin017_2"      -- 限定技：本局限一次


local EXPECTED_TRUE = {
  ["ziqiao__skill_wei013_1"] = true,
  ["ziqiao__skill_jin006_1"] = true,
  ["ziqiao__skill_wei011_1"] = true,
  ["ziqiao__skill_wei012_1"] = true,
  ["ziqiao__gongxin"] = true,
}

-- 不由正式武将持有、但会授予角色的主动技能（如《缘江烽火图》授予的攻心），
-- 仍须走同一条真实客户端按钮与点击入口。
local GRANTED_ACTIVE = {
  "ziqiao__gongxin",
  "ziqiao__skill_han027_1_zongheng", "ziqiao__skill_wei058_1_zongheng",
  "ziqiao__skill_shu074_2_zongheng", "ziqiao__skill_wu089_2_zongheng",
  "ziqiao__skill_qun078_1_zongheng", "ziqiao__skill_jin042_1_zongheng",
}

local EXPECTED_FALSE_SELF = {
  ["ziqiao__skill_wei013_1"] = true,
  ["ziqiao__skill_wei011_1"] = true,
  ["ziqiao__skill_wei012_1"] = true,
}

local TARGETS_WITHOUT_CARD_SELECTION = {
  "ziqiao__skill_jin006_1", "ziqiao__skill_jin016_2", "ziqiao__skill_qun018_2",
  "ziqiao__skill_wei011_1", "ziqiao__skill_wei013_1", "ziqiao__skill_wu012_1",
  "ziqiao__retinue_skill_qingzhou_jingrui",
}

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

--- 正式客户端的普通出牌请求类：由 board.client_klass 注册的 ZiqiaoPlayCard。
local function ziqiaoPlayCardClass()
  local board = assert(Fk:getBoardGame("ziqiao_heg_mode"))
  local client = board.client_klass:new(ClientInstance.client)
  return client.request_handlers.PlayCard
end

--- 服务端按正常出牌回包（params == nil）入口执行。
local function serverReply(room, player, skillName, targets, cards)
  return room:handleUseCardReply(
    player, FkTest.ReplyUseSkill(skillName, targets or {}, cards or {}), nil)
end

Testziqiao_client_active_skills = {
  setup = function()
    local room = support.initZiqiaoRoom()
    inRoom(function()
      skill_test.installBlankGenerals(room, { "wei", "jin", "wu", "shu", "qun", "han", "jin", "wei" })
      room.current = room.players[1]
      room.players[1].phase = Player.Play
      room.players[1].hp = 2
      room.players[2].hp = 4
      for _, who in ipairs({ room.players[1], room.players[2] }) do
        local c = room:printCard("ziqiao__jink", Card.Heart, 2)
        room:obtainCard(who, c, false, fk.ReasonJustMove)
      end
    end)
  end,
  tearDown = support.clearRoom,
}

function Testziqiao_client_active_skills:testGuixinSelectsTargetNearYanrouAndResolvesReply()
  local room = FkTest.room
  local user, owner, target = table.unpack(room.players, 1, 3)
  local attached = "ziqiao__buchen_guixin&"
  local root = "ziqiao__skill_weihan088_1"
  local slash, reply
  inRoom(function()
    skill_test.installDualGenerals(room, owner, {
      main = "ziqiao_heg__weihan088", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    slash = room:printCard("ziqiao__slash", Card.Spade, 8)
    room:obtainCard(user, slash, false, fk.ReasonJustMove)
  end)
  client_room.run(room, function(players)
    local me = players[user.seat]
    local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
    client.players, client.alive_players, client.current = players, players, me
    client.settings = {gameMode = "ziqiao_heg_mode"}
    for _, id in ipairs(me:getCardIds("h")) do
      if id < -1 then client.printed_cards[id] = Fk:getCardById(id) end
    end
    function client:notifyUI(command, data)
      if command == "ReplyToServer" then reply = data end
    end
    local savedClient, savedSelf = ClientInstance, Self
    ClientInstance, Self = client, me
    Fk.currentRoom = function() return client end
    local ok, err = xpcall(function()
      local handler = client.request_handlers.PlayCard:new(me)
      handler:setup()
      lu.assertTrue(handler:skillButtonValidity(attached))
      handler.change = {}
      handler:selectSkill(attached, {selected = true})
      local prompt = Fk:translate(handler.change._prompt)
      lu.assertStrContains(prompt, "归信：将一张【杀】当【远交近攻】使用")
      lu.assertStrContains(prompt, "阎柔可以取消此牌并令你收回【杀】")
      lu.assertTrue(handler:cardValidity(slash.id))
      handler:update("CardItem", slash.id, "click", {selected = true})
      lu.assertFalse(handler:targetValidity(owner.id)) -- 与使用者同势力
      lu.assertFalse(handler:targetValidity(players[5].id)) -- 距阎柔超过 1
      players[owner.seat]:setMark(MarkEnum.PlayerRemoved, 1)
      lu.assertFalse(handler:targetValidity(target.id))
      players[owner.seat]:setMark(MarkEnum.PlayerRemoved, 0)
      lu.assertTrue(handler:targetValidity(target.id))
      handler:update("Photo", target.id, "click", {selected = true})
      lu.assertTrue(handler:feasible())
      handler:update("Button", "OK", "click", {})
      handler:_finish()
    end, debug.traceback)
    ClientInstance, Self = savedClient, savedSelf
    if not ok then error(err, 0) end
  end)
  lu.assertNotNil(reply)
  local userHand, targetHand = user:getHandcardNum(), target:getHandcardNum()
  inRoom(function()
    local logs, broadcast = {}, room.doBroadcastNotify
    function room:doBroadcastNotify(cmd, msg, ...)
      if cmd == "GameLog" and (msg.arg == attached or msg.arg == root) and msg.type:startsWith("#InvokeSkill") then
        table.insert(logs, { msg.type, msg.from, msg.to, msg.arg })
      end
      return broadcast(self, cmd, msg, ...)
    end
    skill_test.withSkillRequests(room, root, {
      askToSkillInvoke = function() return false end,
    }, function() room:handleUseCardReply(user, reply, nil) end)
    room.doBroadcastNotify = broadcast
    lu.assertEquals(logs, {{"#InvokeSkillZiqiaoOther", user.id, {owner.id}, root}})
  end)
  lu.assertEquals(room:getCardArea(slash.id), Card.DiscardPile)
  lu.assertEquals(user:getHandcardNum(), userHand - 1 + 3)
  lu.assertEquals(target:getHandcardNum(), targetHand + 1)
  lu.assertEquals(user:usedSkillTimes(attached, Player.HistoryPhase), 1)
end

function Testziqiao_client_active_skills:testTargetOnlySkillsKeepHandCardsUnselectable()
  client_room.run(FkTest.room, function(clients)
    local me, first, second = table.unpack(clients, 1, 3)
    local hand = me:getCardIds(Player.Hand)
    lu.assertTrue(#hand > 0)
    local handlerClass = ziqiaoPlayCardClass()
    me.player_skills = table.simpleClone(me.player_skills)
    for _, name in ipairs(TARGETS_WITHOUT_CARD_SELECTION) do
      table.insert(me.player_skills, Fk.skills[name])
      local handler = handlerClass:new(me)
      handler:setup()
      handler:selectSkill(name, { selected = true })
      for _, id in ipairs(hand) do
        lu.assertFalse(handler.scene:getAllItems("CardItem")[id].enabled, name)
      end
      handler:update("CardItem", hand[1], "click", { selected = true })
      lu.assertEquals(handler.pendings, {}, name)

      if name == "ziqiao__skill_jin006_1" or name == "ziqiao__skill_jin016_2" then
        local multi = name == "ziqiao__skill_jin016_2"
        lu.assertEquals(handler.selected_targets, {})
        handler:update("Photo", first.id, "click", { selected = true })
        handler:update("Photo", second.id, "click", { selected = true })
        lu.assertEquals(handler.selected_targets, multi and { first.id, second.id } or { second.id })
        lu.assertEquals(handler.scene:getAllItems("Photo")[first.id].selected, multi)
        lu.assertTrue(handler.scene:getAllItems("Photo")[second.id].selected)
        lu.assertTrue(handler.scene:getAllItems("Button").OK.enabled)
      end
      handler:_finish()
    end
  end)
end

function Testziqiao_client_active_skills:testSingleTargetNativePromptUsesTheSameReplacement()
  local room, me, first, second = FkTest.room, table.unpack(FkTest.room.players, 1, 3)
  client_room.confirmSelection(room, me, {
    skill_name = "choose_players_skill",
    cancelable = true,
    extra_data = {
      skillName = "ziqiao__skill_han008_2", targets = { first.id, second.id },
      pattern = "", min_num = 1, num = 1,
    },
  }, {}, { second }, function(handler)
    lu.assertEquals(handler.selected_targets, {})
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 1 })
    lu.assertFalse(handler:feasible())
    handler:update("Photo", first.id, "click", { selected = true })
    handler:update("Photo", second.id, "click", { selected = true })
    lu.assertFalse(handler.scene:getAllItems("Photo")[first.id].selected)
    lu.assertTrue(handler:feasible())
    handler:update("Photo", second.id, "click", { selected = false, autoTarget = true })
    lu.assertEquals(handler.selected_targets, {})
    lu.assertFalse(handler.scene:getAllItems("Button").OK.enabled)
    handler:update("Button", "OK", "click", {})
  end)
end

function Testziqiao_client_active_skills:testNativeCardSelectionShowsRemainingAndAllowsSingleReplacement()
  local room, player = FkTest.room, FkTest.room.players[1]
  local hand = player:getCardIds("h")
  local params = {
    skill_name = "choose_cards_skill", cancelable = false,
    extra_data = { min_num = 1, num = 1, pattern = ".|.|.|hand" },
  }
  client_room.confirmSelection(room, player, params, { hand[2] }, {}, function(handler)
    local cards = handler.scene:getAllItems("CardItem")
    lu.assertEquals(handler.pendings, {})
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 1, 0 })
    lu.assertTrue(cards[hand[2]].enabled)
    handler:update("CardItem", hand[1], "click", { selected = true })
    handler:update("CardItem", hand[2], "click", { selected = true })
    lu.assertFalse(cards[hand[1]].selected)
    lu.assertTrue(cards[hand[2]].selected)
  end)

  params.extra_data.min_num, params.extra_data.num = 2, 3
  client_room.confirmSelection(room, player, params, { hand[1], hand[2] }, {}, function(handler)
    lu.assertEquals(handler.pendings, {})
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 2, 0 })
    handler:update("CardItem", hand[1], "click", { selected = true })
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 1, 0 })
    handler:update("CardItem", hand[2], "click", { selected = true })
    lu.assertTrue(handler.scene:getAllItems("Button").OK.enabled)
  end)
end

function Testziqiao_client_active_skills:testNativeTargetSelectionNeedsACompleteSelection()
  local room, player, first, second, third = FkTest.room, table.unpack(FkTest.room.players, 1, 4)
  local params = {
    skill_name = "choose_players_skill", cancelable = true,
    extra_data = { targets = { first.id, second.id, third.id }, pattern = "", min_num = 2, num = 3 },
  }
  client_room.confirmSelection(room, player, params, {}, { first, second, third }, function(handler)
    lu.assertEquals(handler.selected_targets, {})
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 2 })
    handler:update("Photo", first.id, "click", { selected = true })
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 1 })
    handler:update("Photo", second.id, "click", { selected = true })
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 0 })
    lu.assertTrue(handler.scene:getAllItems("Button").OK.enabled)
    lu.assertTrue(handler.scene:getAllItems("Photo")[third.id].enabled)
    handler:update("Photo", third.id, "click", { selected = true })
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 0 })
  end)
  params.extra_data.targets = { first.id, second.id }
  client_room.confirmSelection(room, player, params, {}, { first, second }, function(handler)
    lu.assertItemsEquals(handler.selected_targets, { first.id, second.id })
    lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 0 })
  end)
  params.extra_data.targets = { first.id }
  client_room.run(room, function(clients)
    local client = Fk:getBoardGame(room:getSettings("gameMode")).client_klass:new(ClientInstance.client)
    local skill = Fk.skills.choose_players_skill
    local saved = skill._extra_data
    skill._extra_data = params.extra_data
    local handler = client.request_handlers.AskForUseActiveSkill:new(clients[1], {
      params.skill_name, "", params.cancelable, params.extra_data,
    })
    local ok, err = pcall(function()
      handler:setup()
      lu.assertEquals(handler.selected_targets, { first.id })
      lu.assertEquals(handler.change.ziqiaoSelectionMissing, { 0, 1 })
      lu.assertFalse(handler.scene:getAllItems("Button").OK.enabled)
      lu.assertFalse(handler:update("Button", "OK", "click", {}))
      handler:_finish()
    end)
    skill._extra_data = saved
    if not ok then error(err, 0) end
  end)
end

function Testziqiao_client_active_skills:testAllFormalSkillButtonsUseClientRoom()
  local room = FkTest.room
  local names = {}
  for id, general in pairs(Fk.generals) do
    if id:startsWith("ziqiao_heg__") then
      for _, skill in ipairs(general:getSkillNameList()) do
        local sk = Fk.skills[skill]
        if sk ~= nil and (sk:isInstanceOf(ActiveSkill) or sk:isInstanceOf(ViewAsSkill)) then
          names[skill] = true
        end
      end
    end
  end
  -- 授技来源不在武将技能表中，单独补入后与正式技能同样枚举。
  for _, skill in ipairs(GRANTED_ACTIVE) do
    local sk = Fk.skills[skill]
    if sk ~= nil and (sk:isInstanceOf(ActiveSkill) or sk:isInstanceOf(ViewAsSkill)) then
      names[skill] = true
    end
  end
  local sorted = {}
  for name in pairs(names) do table.insert(sorted, name) end
  table.sort(sorted)
  for _, skill in ipairs(GRANTED_ACTIVE) do
    lu.assertTrue(table.contains(sorted, skill), "授予技能应进入客户端枚举：" .. skill)
  end
  for name in pairs(EXPECTED_TRUE) do
    lu.assertTrue(table.contains(sorted, name), "已知合法技能应进入客户端枚举：" .. name)
  end

  local targetOnly = "ziqiao__retinue_skill_bingzhou_langqi"
  lu.assertTrue(table.contains(sorted, targetOnly))
  local tested = 0
  local available, entered, filtered = 0, 0, 0
  for _, skill in ipairs(sorted) do
    local ok, err = xpcall(function()
      client_room.run(room, function(clients)
        local me = clients[1]
        me.player_skills = table.simpleClone(me.player_skills or {})
        table.insert(me.player_skills, Fk.skills[skill])
        lu.assertNil(me.room, "ClientPlayer 不应有 room：" .. skill)
        local sk = assert(Fk.skills[skill], "缺少技能：" .. skill)
        tested = tested + 1
        local handler = ReqPlayCard:new(me)
        handler.skill_name = skill
        if sk:isInstanceOf(ViewAsSkill) then
          handler.extra_data = handler.extra_data or {}
        else
          handler:setup()
        end
        local valid = handler:skillButtonValidity(skill)
        lu.assertTrue(type(valid) == "boolean", "按钮结果应为布尔：" .. skill)
        if EXPECTED_TRUE[skill] then
          lu.assertTrue(valid, "通用夹具下合法主动技应可用：" .. skill)
        end
        if valid then
          available = available + 1
          -- 真实点击：进入技能选择后必须能走通该技能的选牌/目标筛选。
          handler:selectSkill(skill, { selected = true })
          lu.assertEquals(handler.skill_name, skill, "点击后应进入技能选择：" .. skill)
          entered = entered + 1
          local anyCard = false
          for _, cid in ipairs(me:getHandlyIds(true)) do
            local okCard = handler:cardValidity(cid)
            lu.assertTrue(type(okCard) == "boolean", "选牌结果应为布尔：" .. skill)
            anyCard = anyCard or okCard
          end
          if skill == targetOnly then
            lu.assertFalse(anyCard, "并州狼骑只允许选择目标")
            lu.assertTrue(handler:targetValidity(clients[2].id))
          end
          for _, target in ipairs(clients) do
            local okTarget = handler:targetValidity(target.id)
            lu.assertTrue(type(okTarget) == "boolean", "目标结果应为布尔：" .. skill)
          end
          lu.assertTrue(type(handler:feasible()) == "boolean", "确认结果应为布尔：" .. skill)
          filtered = filtered + 1
          if EXPECTED_TRUE[skill] then
            lu.assertTrue(sk:targetFilter(me, clients[2], {}, {}), "合法目标应通过：" .. skill)
            if EXPECTED_FALSE_SELF[skill] then
              lu.assertFalse(sk:targetFilter(me, me, {}, {}), "自身不应是合法目标：" .. skill)
            end
          end
        end
        handler:_finish()
      end)
    end, debug.traceback)
    if not ok then error(skill .. ": " .. tostring(err), 0) end
  end
  lu.assertTrue(tested >= 60, "客户端主动扫描覆盖过少：" .. tested)
  local expected = 0
  for name in pairs(EXPECTED_TRUE) do
    if table.contains(sorted, name) then expected = expected + 1 end
  end
  lu.assertTrue(available >= expected,
    "可用按钮数量不得少于已知合法技能（可用 " .. available .. " / " .. tested .. "）")
  lu.assertEquals(entered, available, "每个可用按钮都必须实际进入技能选择")
  lu.assertEquals(filtered, available, "每个可用按钮都必须走选牌/目标筛选")
end

-- 正式客户端 ZiqiaoPlayCard：按钮可用性与确认键共用同一条次数声明检查。
-- 用良的效果声明为出牌阶段限一次，但 can_use 本身不检查次数；这里只用声明，
-- 不复制技能自己的可用性策略。
function Testziqiao_client_active_skills:testZiqiaoPlayCardBlocksExhaustedDeclaration()
  local room = FkTest.room
  local user, target = room.players[1], room.players[2]
  inRoom(function()
    room:handleAddLoseSkills(user, YONGLIANG, nil, false, true)
    user.phase = Player.Play
    room.current = user
  end)
  local skill = assert(Fk.skills[YONGLIANG])
  lu.assertTrue(ActiveSkillLimits.appliesTo(skill), "正式主主动效果应进入共享检查")
  lu.assertFalse(ActiveSkillLimits.appliesTo(Fk.skills["#ziqiao__skill_han007_1_aux"]),
    "辅助主动技不进入共享检查")

  client_room.run(room, function(clients)
    local me = clients[1]
    local handler = ziqiaoPlayCardClass():new(me)
    handler.skill_name = YONGLIANG
    handler:setup()
    lu.assertTrue(handler:skillButtonValidity(YONGLIANG), "未发动时按钮应可用")

    handler:selectSkill(YONGLIANG, { selected = true })
    local clientTarget = clients[2]
    lu.assertTrue(handler:targetValidity(clientTarget.id), "合法目标应可点击")
    handler:selectTarget(clientTarget.id, { selected = true })
    local card = table.find(me:getCardIds("h"), function(id) return handler:cardValidity(id) end)
    lu.assertNotNil(card)
    lu.assertEquals(handler.pendings, {})
    lu.assertFalse(handler:feasible(), "只选择目标时还不能确认")
    lu.assertTrue(handler:cardValidity(card))
    handler:selectCard(card, { selected = true })
    lu.assertTrue(handler:feasible(), "选定费用和目标后可确认")

    me:setSkillUseHistory(YONGLIANG, 1, Player.HistoryPhase)
    lu.assertFalse(handler:skillButtonValidity(YONGLIANG), "声明次数用尽后按钮应禁用")
    lu.assertFalse(handler:feasible(), "声明次数用尽后确认键应禁用")
    handler:_finish()
  end)
end

-- 正常服务端入口（params == nil）用同一份声明覆盖多种声明形态：
-- 固定效果声明、标记驱动的动态效果声明、动态骨架声明与限定技。
-- 每个场景只验证共享入口在计次前拒绝且不增加历史，不重复技能自身结算。
function Testziqiao_client_active_skills:testServerNormalPlaySharedDeclarationScenarios()
  local room = FkTest.room
  local user, target = room.players[1], room.players[2]

  local function resolveLimit(owner, declarations, scope)
    local limit = declarations[scope]
    if type(limit) == "function" then limit = limit(owner, user) end
    return limit
  end

  local scenarios = {
    {
      name = "固定效果声明（用良）",
      skill = YONGLIANG,
      scope = Player.HistoryPhase,
      prepare = function()
        local card = room:printCard("ziqiao__jink", Card.Heart, 4)
        room:obtainCard(user, card, false, fk.ReasonJustMove)
      end,
      limit = function() return 1 end,
    },
    {
      name = "动态骨架声明（奋钺）",
      skill = FENYUE,
      scope = Player.HistoryPhase,
      prepare = function() end,
      limit = function()
        local skeleton = assert(Fk.skills[FENYUE]:getSkeleton())
        return resolveLimit(skeleton, skeleton.max_use_time, Player.HistoryPhase)
      end,
    },
    {
      name = "标记驱动的转化技能骨架声明（破竹）",
      skill = POZHU,
      scope = Player.HistoryPhase,
      prepare = function()
        local card = room:printCard("ziqiao__jink", Card.Heart, 5)
        room:obtainCard(user, card, false, fk.ReasonJustMove)
        room:setPlayerMark(user, "ziqiao_jin006_1_phase", { uses = 0, restored = 1 })
      end,
      limit = function()
        local skeleton = assert(Fk.skills[POZHU]:getSkeleton())
        return resolveLimit(skeleton, skeleton.max_use_time, Player.HistoryPhase)
      end,
    },
    {
      name = "限定技（遄征）",
      skill = CRUISE,
      scope = Player.HistoryGame,
      prepare = function() end,
      limit = function() return 1 end,
    },
  }

  for _, case in ipairs(scenarios) do
    local expected
    inRoom(function()
      room:handleAddLoseSkills(user, case.skill, nil, false, true)
      user.phase = Player.Play
      room.current = user
      case.prepare()
      local limit = case.limit()
      lu.assertTrue(type(limit) == "number" and limit >= 1,
        case.name .. " 应有次数声明")
      user:setSkillUseHistory(case.skill, limit, case.scope)
      expected = limit
    end)

    local result
    inRoom(function() result = serverReply(room, user, case.skill, { target }) end)
    lu.assertNil(result, case.name .. " 次数用尽后应拒绝回包")
    inRoom(function()
      lu.assertEquals(user:usedSkillTimes(case.skill, case.scope), expected,
        case.name .. " 被拒绝时不得增加技能历史")
    end)
  end
end

function Testziqiao_client_active_skills:testSijuCardNameShowsReadableDefault()
  local room=FkTest.room
  local me=room.players[1]
  inRoom(function()
    skill_test.installDualGenerals(room,me,{main="ziqiao_heg__shujin096",deputy="ziqiao_test__shu_2",kingdom="shu"})
    room.current,me.phase=me,Player.Play
    me.faceup=true
  end)
  client_room.run(room,function(clients)
    local handler=ziqiaoPlayCardClass():new(clients[1])
    handler:setup()
    handler:selectSkill("ziqiao__skill_shujin096_2",{selected=true})
    local item=handler.scene:getAllItems("Interaction")["1"]
    local spec=item and item.spec
    lu.assertEquals(spec and spec.type,"combo","死拒应使用可显示文字的下拉框")
    lu.assertIs(spec.default,Fk:translate("ziqiao__archery_attack"),"默认选项应为万箭齐发")
    lu.assertTrue(table.contains(spec.choices,spec.default))
    handler:_finish()
  end)
end

function Testziqiao_client_active_skills:testDaoyunSelectsCardsAndTargetInOneRequest()
  local room = FkTest.room
  local me, near, far = room.players[1], room.players[2], room.players[3]
  inRoom(function()
    skill_test.installDualGenerals(room, me, {
      main = "ziqiao_heg__wei086", deputy = "ziqiao_test__wei_2", kingdom = "wei",
    })
    room:setPlayerProperty(near, "kingdom", "shu")
    room:setPlayerProperty(far, "kingdom", "shu")
    room.current, me.phase = me, Player.Play
    me:throwAllCards("he")
    local card = room:printCard("ziqiao__jink", Card.Heart, 2)
    room:obtainCard(me, card, false, fk.ReasonJustMove)
  end)

  client_room.run(room, function(clients)
    local clientMe = clients[1]
    local handler = ziqiaoPlayCardClass():new(clientMe)
    handler.skill_name = "ziqiao__skill_wei086_2"
    handler:setup()
    handler:selectSkill("ziqiao__skill_wei086_2", { selected = true })

    lu.assertFalse(handler:targetValidity(clients[2].id), "距离为1的角色不能成为导运目标")
    lu.assertTrue(handler:targetValidity(clients[3].id), "距离为2的不同势力角色应可选")
    local card = clientMe:getCardIds(Player.Hand)[1]
    lu.assertEquals(handler.selected_targets, {})
    handler:update("Photo", clients[3].id, "click", { selected = true })
    lu.assertEquals(handler.pendings, { card })
    handler:update("CardItem", card, "click", { selected = false })
    lu.assertFalse(handler:feasible(), "只选目标、未选牌时不能确认")
    lu.assertTrue(handler:cardValidity(card), "选中目标后应能在同一请求内选牌")
    handler:update("CardItem", card, "click", { selected = true })
    lu.assertTrue(handler:feasible(), "选牌和选目标在同一请求内完成时应可确认")
    handler:_finish()
  end)
end

return { name = "ziqiao_client_active_skills" }
