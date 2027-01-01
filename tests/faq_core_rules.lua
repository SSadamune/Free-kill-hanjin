-- 汉晋 FAQ 公共硬规则回归：
-- 1. 10 人局每国最多 4 人（第 5 人起转野，统一明置、效忠与升变预演）；
-- 2. 大合集和启用后置位补偿的自由模式中，7 人及以上局的 7 号位起各有 1 次额外手气卡；
-- 3. 4 人及以下局限制君主升变/继位，首亮角色不获得先驱（主动技能授先驱不受影响）；
-- 4. 阴阳鱼标记通用获得上限为 5 枚，且严格隔离于汉晋模式。
local H = require "packages.hegemony.util"
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local FaqRules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local support = __dofile("../../../tests/support/hegemony.lua")
local content = __dofile("../../../tests/support/ascension_content.lua")
local clientRoom = __dofile("../../../tests/support/client_room.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")

local G = content.generals
local addedClientIds = {}
local removedClientSpecs = {}

local function cleanupRoom()
  support.clearRoom()
  for i = #addedClientIds, 1, -1 do
    local id = addedClientIds[i]
    if ClientInstance:getPlayerById(id) then
      ClientInstance:removePlayer({ id })
    end
    addedClientIds[i] = nil
  end
  for i = #removedClientSpecs, 1, -1 do
    local spec = removedClientSpecs[i]
    if not ClientInstance:getPlayerById(spec[1]) then
      ClientInstance:addPlayer(spec)
    end
    removedClientSpecs[i] = nil
  end
end

local function createZiqiaoRoomWithPlayers(count, settings, mode)
  local ids = {}
  local want = {}
  for i = 1, count do
    ids[i] = i
    want[i] = true
  end
  local backend = FkTest.createFakeRoom(ids)

  -- 将 ClientInstance.players 精确对齐为 1..count，兼容 <8 人与 >8 人房间。
  local existing = table.simpleClone(ClientInstance.players)
  for _, cp in ipairs(existing) do
    local pid = cp.player:getId()
    if not want[pid] then
      table.insert(removedClientSpecs, {
        pid, cp.player:getScreenName(), cp.player:getAvatar(), true, 0,
      })
      ClientInstance:removePlayer({ pid })
    end
  end
  local players = backend:getPlayers()
  for i = 0, players:length() - 1 do
    local pl = players:at(i)
    local pid = pl:getId()
    if not ClientInstance:getPlayerById(pid) then
      ClientInstance:addPlayer({ pid, pl:getScreenName(), pl:getAvatar(), true, 0 })
      table.insert(addedClientIds, pid)
    end
  end

  return support.createRoom {
    mode = mode or "ziqiao_heg_mode",
    realSelection = true,
    backend = backend,
    settings = settings,
  }
end

local function setupAllHidden(room, kingdom)
  for _, pl in ipairs(room.players) do
    content.setupHidden(room, pl, "ziqiao_test__" .. kingdom .. "_1",
      "ziqiao_test__" .. kingdom .. "_2", kingdom)
    room:setPlayerMark(pl, "_vanguard_gained", 0)
  end
end

Testfaq_core_rules = {}
Testfaq_core_rules.tearDown = cleanupRoom

function Testfaq_core_rules:testRealDeathDoesNotAwardVictoryBeforeHiddenOverflow()
  local room = createZiqiaoRoomWithPlayers(6)
  local players = room.players
  local hidden = players[4]
  FkTest.runInRoom(function()
    for i = 1, 3 do
      content.setupRevealed(room, players[i], "ziqiao_test__qun_1", "ziqiao_test__qun_2", "qun")
    end
    content.setupHidden(room, hidden, "ziqiao_test__qun_1", "ziqiao_test__qun_2", "qun")
    for i = 5, 6 do
      content.setupRevealed(room, players[i], "ziqiao_test__shu_1", "ziqiao_test__shu_2", "shu")
    end
    room:killPlayer { who = players[6] }
    room:killPlayer { who = players[5] }
  end)
  lu.assertFalse(room.game_finished)
  lu.assertEquals(hidden.kingdom, "unknown")
  lu.assertEquals(hidden.general, "anjiang")
  FkTest.runInRoom(function() hidden:revealGeneral(false) end)
  lu.assertEquals(hidden.kingdom, "wild")
  lu.assertFalse(room.game_finished)
end

function Testfaq_core_rules:testWinnerCountsDeadMembersAndAllUnresolvedSeats()
  local room = createZiqiaoRoomWithPlayers(6)
  local players = room.players
  FkTest.runInRoom(function()
    content.setupRevealed(room, players[1], "ziqiao_test__qun_1", "ziqiao_test__qun_2", "qun")
    for i = 2, 3 do
      content.setupHidden(room, players[i], "ziqiao_test__qun_1", "ziqiao_test__qun_2", "qun")
    end
    for i, kingdom in ipairs({ "qun", "wei", "shu" }) do
      local player = players[i + 3]
      player.dead = true
      player.kingdom = kingdom
      table.removeOne(room.alive_players, player)
    end
    local mode = room:getGameMode()
    lu.assertEquals(mode:getWinner(players[6]), "")
    lu.assertEquals(players[2].general, "anjiang")
    lu.assertEquals(players[3].general, "anjiang")
    players[4].kingdom = "shu" -- 两名暗将正好填满空出的两个名额。
    lu.assertEquals(#mode:getWinner(players[6]), 3)
  end)
end

function Testfaq_core_rules:testTenPlayerRevealOverflowAndBoundaries()
  local room = createZiqiaoRoomWithPlayers(10)
  local p = room.players
  local wildPromptCalls = 0
  local originalAskToChoice = room.askToChoice
  room.askToChoice = function(self, target, params, ...)
    if params and params.prompt == "#wild-choose" then
      wildPromptCalls = wildPromptCalls + 1
    end
    return originalAskToChoice(self, target, params, ...)
  end

  local ok, err = pcall(function()
    FkTest.runInRoom(function()
      setupAllHidden(room, "wei")
      -- 1~3 号位先明置主将，正常为魏
      for i = 1, 3 do
        p[i]:revealGeneral(false)
        lu.assertEquals(p[i].kingdom, "wei")
      end
      -- 第 4 名暗置魏角色明置主将，仍合法为魏
      p[4]:revealGeneral(false)
      lu.assertEquals(p[4].kingdom, "wei")
      -- 已属魏势力的第 4 人再明置副将，不得误转野
      p[4]:revealGeneral(true)
      lu.assertEquals(p[4].kingdom, "wei")

      -- 第 5 名原本 unknown 的魏角色单亮主将：10 人局上限为 4，必须转野且不弹建国
      p[5]:revealGeneral(false)
      lu.assertEquals(p[5].kingdom, "wild")
      lu.assertEquals(p[5].role, "wild")
      lu.assertEquals(wildPromptCalls, 0, "普通溢出转野不得弹出野心家建国")

      -- 第 6 名原本 unknown 的魏角色同时双亮：同样转野且不弹建国
      p[6]:revealGenerals()
      lu.assertEquals(p[6].kingdom, "wild")
      lu.assertEquals(p[6].role, "wild")
      lu.assertEquals(wildPromptCalls, 0)

      -- 已死亡的同势力角色仍占势力名额：第 1 人阵亡后，第 7 人明置仍应转野
      p[1].dead = true
      table.removeOne(room.alive_players, p[1])
      p[7]:revealGeneral(false)
      lu.assertEquals(p[7].kingdom, "wild")
      lu.assertEquals(p[7].role, "wild")
    end)
  end)
  room.askToChoice = originalAskToChoice
  assert(ok, err)
end

function Testfaq_core_rules:testTenPlayerPopulationBlocksAscensionAndLoyalty()
  local room = createZiqiaoRoomWithPlayers(10)
  local p = room.players
  FkTest.runInRoom(function()
    setupAllHidden(room, "wei")
    lu.assertEquals(A.max_kingdom_players(room), 4)
    for i = 1, 3 do
      p[i]:revealGeneral(false)
    end
    -- 仅 3 名魏时，第 4 人尚未超员
    lu.assertFalse(A.population_blocks(room, p[4], "wei"))

    -- 第 4 名魏就位后，第 5 人在 10 人局必须被升变与效忠预演拦截
    p[4]:revealGeneral(false)
    lu.assertTrue(A.population_blocks(room, p[5], "wei"))

    -- 5 号位安装测试用野心家专属主将（可效忠魏）+ 暗置魏副将，效忠候选应排除魏
    content.setupHidden(room, p[5], G.wild_simple.name, G.wei_deputy.name, "wei")
    room:setBanner("all_kingdoms", { "wei", "shu", "wu", "qun" })
    local candidates = A.wild_candidates(room, p[5])
    local hasWei = table.find(candidates, function(c) return c.kingdom == "wei" end)
    lu.assertNil(hasWei, "10 人局已有 4 名魏时，第 5 人不得效忠魏")
  end)
end

function Testfaq_core_rules:testCollectionIgnoresRoomLuckAndStampsRedrawnCards()
  local askedPrompts = {}
  local initialBefore, replacement, stamped = {}, {}, {}
  local redrawCount = { [7] = 0, [8] = 0 }
  local originalStampCards = Adaptation.stampCards
  Adaptation.stampCards = function(room, cards, audience)
    stamped[audience[1].seat] = table.simpleClone(cards)
    return originalStampCards(room, cards, audience)
  end
  local originalAsk = Request.ask
  Request.ask = function(self, ...)
    if self.focus_text == "AskForLuckCard" then
      for _, pl in ipairs(self.players) do
        local d = self.data[pl.id]
        askedPrompts[pl.seat] = d and d[2] or ""
      end
      local p7 = self.room.players[7]
      local p8 = self.room.players[8]
      initialBefore[8] = table.simpleClone(p8:getCardIds("h"))
      -- 选牌堆中的四张牌，保证重抽结果与原手牌不同。
      local pile = self.room.draw_pile
      replacement = { pile[1], pile[2], pile[3], pile[4] }
      self.luck_data[p7.id].fix_ids = replacement
      local origDiscard = self.luck_data.discardInit
      self.luck_data.discardInit = function(r, pl)
        redrawCount[pl.seat] = (redrawCount[pl.seat] or 0) + 1
        return origDiscard(r, pl)
      end
      -- 7 号位确认重抽 1 次；8 号位清空回复队列走默认取消
      FkTest.setNextReplies(p7, { "1" })
      FkTest.cleanNextReplies(p8)
    end
    return originalAsk(self, ...)
  end

  local room
  local ok, err = pcall(function()
    room = createZiqiaoRoomWithPlayers(8, { luckTime = 1 })
  end)
  Request.ask = originalAsk
  Adaptation.stampCards = originalStampCards
  assert(ok, err)

  -- 大合集忽略房间次数，7、8 号位仍各自只收到 1 次手气卡。
  for seat = 1, 6 do
    lu.assertNil(askedPrompts[seat], "大合集 1~6 号位不应收到手气卡")
  end
  lu.assertEquals(askedPrompts[7], "#AskForLuckCard:::1")
  lu.assertEquals(askedPrompts[8], "#AskForLuckCard:::1")

  -- 7 号位确认重抽恰好发生 1 次；8 号位默认取消不重抽且起始手牌不变
  lu.assertEquals(redrawCount[7], 1, "7 号位确认手气卡后应真实重抽 1 次")
  lu.assertEquals(redrawCount[8], 0, "8 号位取消手气卡后不应重抽")
  local hand = room.players[7]:getCardIds("h")
  lu.assertItemsEquals(hand, replacement)
  lu.assertEquals(stamped[7], hand, "应变显示应收到重抽后的手牌")
  lu.assertEquals(room.players[8]:getCardIds("h"), initialBefore[8], "8 号位取消手气卡后起始手牌不变")
  lu.assertEquals(stamped[8], initialBefore[8])
end

function Testfaq_core_rules:testFreeModeSeatLuckFollowsRoomSetting()
  local function prompts(count, baseLuck, compensation)
    local asked = {}
    local originalAsk = Request.ask
    Request.ask = function(self, ...)
      if self.focus_text == "AskForLuckCard" then
        for _, player in ipairs(self.players) do
          asked[player.seat] = self.data[player.id][2]
          FkTest.cleanNextReplies(player)
        end
      end
      return originalAsk(self, ...)
    end
    local ok, err = pcall(createZiqiaoRoomWithPlayers, count, {
      luckTime = baseLuck, [FaqRules.seatLuckSetting] = compensation,
    }, "ziqiao_free_mode")
    Request.ask = originalAsk
    assert(ok, err)
    cleanupRoom()
    return asked
  end

  lu.assertEquals(prompts(7, 0), {})
  lu.assertEquals(prompts(7, 0, FaqRules.seatLuckNone), {})
  local normal = prompts(7, 1, FaqRules.seatLuckNone)
  local compensated = prompts(7, 1, FaqRules.seatLuckCard)
  for seat = 1, 7 do
    lu.assertEquals(normal[seat], "#AskForLuckCard:::1")
    lu.assertEquals(compensated[seat], seat == 7 and "#AskForLuckCard:::2" or "#AskForLuckCard:::1")
  end
  lu.assertEquals(prompts(6, 0, FaqRules.seatLuckCard), {})
end

function Testfaq_core_rules:testGameStartAwardsDianhouOnlyToEligibleSeats()
  for _, spec in ipairs({
    { "ziqiao_free_mode", 8, FaqRules.seatDianhou, { 7, 8 } },
    { "ziqiao_free_mode", 6, FaqRules.seatDianhou, {} },
    { "ziqiao_free_mode", 7, FaqRules.seatLuckCard, {} },
    { "ziqiao_heg_mode", 7, FaqRules.seatDianhou, {} },
  }) do
    local mode, count, compensation, expected = table.unpack(spec)
    local room = createZiqiaoRoomWithPlayers(count, { _mode = { [FaqRules.seatLuckSetting] = compensation } }, mode)
    FkTest.runInRoom(function()
      room.logic:trigger(fk.GameStart, room.players[1], {})
      for _, player in ipairs(room.players) do
        local awarded = table.contains(expected, player.seat)
        lu.assertEquals(player:getMark(Dianhou.mark), awarded and 1 or 0)
        lu.assertEquals(player:hasSkill(Dianhou.skill), awarded)
      end
      if #expected > 0 then
        room.logic:trigger(fk.TurnStart, room.players[1], {})
        lu.assertEquals(room.players[7]:getMark(Dianhou.mark), 1)
        room.logic:trigger(fk.TurnStart, room.players[7], {})
        lu.assertEquals(room.players[7]:getMark(Dianhou.mark), 0)
        lu.assertFalse(room.players[7]:hasSkill(Dianhou.skill))
        lu.assertEquals(room.players[8]:getMark(Dianhou.mark), 1)
      end
    end)
    cleanupRoom()
  end
end

function Testfaq_core_rules:testDianhouConvertsThroughUseAndResponseRequests()
  local room = support.initZiqiaoRoom()
  local owner, target = room.players[1], room.players[2]
  FkTest.runInRoom(function()
    skillTest.installBlankGenerals(room, { "wei", "shu", "wu", "qun" })
    room:setCurrent(owner)
    owner.phase = Player.Play
    Dianhou.grant(room, owner)
    Dianhou.grant(room, target)
    clientRoom.run(room, function(players)
      local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
      local skill = Fk.skills[Dianhou.skill]
      local function check(player, command, data, name)
        local handler = client.request_handlers[command]:new(player, data)
        local previous, pattern = ClientInstance.current_request_handler, Fk.currentResponsePattern
        ClientInstance.current_request_handler = handler
        Fk.currentResponsePattern = data and data[2] or nil
        local ok, err = pcall(function()
          handler:setup()
          handler:update("SkillButton", Dianhou.skill, "click", { selected = true })
          lu.assertEquals(skill.interaction.spec.choices, { name })
          lu.assertEquals(skill:viewAs(player, {}).name, name)
          handler:_finish()
        end)
        ClientInstance.current_request_handler, Fk.currentResponsePattern = previous, pattern
        if not ok then error(err, 0) end
      end
      check(players[1], "PlayCard", nil, "ziqiao__slash")
      check(players[2], "AskForResponseCard", { "", "jink", "", true, {} }, "ziqiao__jink")
    end)

    local function reply(name, targets)
      return { card = { skill = Dianhou.skill, subcards = {} }, targets = targets, interaction_data = name }
    end
    FkTest.setNextReplies(target, { reply("ziqiao__jink", {}) })
    local hp = target.hp
    room:handleUseCardReply(owner, reply("ziqiao__slash", { target.id }))
    lu.assertEquals(target.hp, hp)
    lu.assertEquals(owner:getMark(Dianhou.mark), 0)
    lu.assertEquals(target:getMark(Dianhou.mark), 0)

    Dianhou.grant(room, owner)
    local wrongCard = room:handleUseCardReply(owner, reply("ziqiao__jink", {}), { pattern = "slash", is_response = true })
    lu.assertEquals(wrongCard, Dianhou.skill)
    lu.assertEquals(owner:getMark(Dianhou.mark), 1)
    FkTest.setNextReplies(owner, { reply("ziqiao__slash", {}) })
    local response = room:askToResponse(owner, { pattern = "slash", cancelable = true })
    lu.assertNotNil(response)
    lu.assertEquals(response.card.name, "ziqiao__slash")
    lu.assertEquals(response.card:getColorString(), "nocolor")
    lu.assertEquals(response.card.subcards, {})
    room:responseCard(response)
    lu.assertEquals(owner:getMark(Dianhou.mark), 0)
  end)
end

function Testfaq_core_rules:testFreeModeUsesTwoRedrawsAndSixPlayerCollectionIgnoresRoomLuck()
  local asked8 = {}
  local p7Redraws = 0
  local originalAsk = Request.ask
  Request.ask = function(self, ...)
    if self.focus_text == "AskForLuckCard" then
      for _, pl in ipairs(self.players) do
        local d = self.data[pl.id]
        asked8[pl.seat] = d and d[2] or ""
        if pl.seat == 7 then
          FkTest.setNextReplies(pl, { "1", "1" })
        else
          FkTest.cleanNextReplies(pl)
        end
      end
      local p7 = self.room.players[7]
      local origDiscard = self.luck_data.discardInit
      self.luck_data.discardInit = function(r, pl)
        if pl == p7 then p7Redraws = p7Redraws + 1 end
        return origDiscard(r, pl)
      end
    end
    return originalAsk(self, ...)
  end

  local ok1, err1 = pcall(function()
    createZiqiaoRoomWithPlayers(8, {
      luckTime = 1, [FaqRules.seatLuckSetting] = FaqRules.seatLuckCard,
    }, "ziqiao_free_mode")
  end)
  Request.ask = originalAsk
  assert(ok1, err1)
  cleanupRoom()

  for seat = 1, 6 do
    lu.assertEquals(asked8[seat], "#AskForLuckCard:::1")
  end
  lu.assertEquals(asked8[7], "#AskForLuckCard:::2")
  lu.assertEquals(asked8[8], "#AskForLuckCard:::2")
  lu.assertEquals(p7Redraws, 2, "房间 luckTime=1 时 7 号位应可连续重抽 2 次")

  -- 大合集不足 7 人时，即使房间设置了手气卡次数，也不询问。
  local asked6 = 0
  Request.ask = function(self, ...)
    if self.focus_text == "AskForLuckCard" then asked6 = asked6 + 1 end
    return originalAsk(self, ...)
  end
  local ok2, err2 = pcall(function()
    createZiqiaoRoomWithPlayers(6, { luckTime = 1 })
  end)
  Request.ask = originalAsk
  assert(ok2, err2)
  lu.assertEquals(asked6, 0, "6 人局不应发放 7 号位独立手气卡")
end

function Testfaq_core_rules:testFourPlayerBlocksFirstShowVanguardAndLordAscension()
  -- 4 人局：单亮首亮不获先驱；主动技能授先驱不受影响；禁止君主普通升变与死亡继位
  local room = createZiqiaoRoomWithPlayers(4)
  local p = room.players
  FkTest.setNextReplies(p[1], { { "Cancel" } })
  FkTest.setRoomBreakpoint(p[1], "AskForOptions", function(data)
    lu.assertFalse(table.contains(data[1], A.ASCEND_ACCEPT))
    return false
  end)
  FkTest.runInRoom(function()
    setupAllHidden(room, "han")
    content.setupHidden(room, p[1], "ziqiao_heg__han001", "ziqiao_test__han_2", "han")
    room:setBanner("all_kingdoms", { "han", "wei", "shu", "wu" })
    room:setTag("TheFirstToShowRewarded", nil)

    lu.assertFalse(FaqRules.allows_lord_ascension(room))
    lu.assertFalse(FaqRules.allows_first_show_vanguard(room))

    -- 四人局只询问明置，不提供君主升变
    A.on_turn_start(room, p[1])
    lu.assertEquals(p[1].general, "anjiang", "4 人局不得触发普通君主升变")
    -- 死亡继位候选必须为空，直接调用 ascend(lord/succession) 亦被拒绝
    lu.assertNil(A.lord_candidate(room, p[1], "han"))
    lu.assertFalse(A.ascend(room, p[1], "ziqiao_heg__em_han001", "han", { kind = "lord" }))
    lu.assertFalse(A.ascend(room, p[1], "ziqiao_heg__em_han001", "han", { kind = "succession" }))

    -- 4 人局单亮首亮：记录首亮者但不给先驱标记
    p[1]:revealGeneral(false)
    lu.assertEquals(room:getTag("TheFirstToShowRewarded"), p[1].id)
    lu.assertEquals(p[1]:getMark("@!!vanguard"), 0, "4 人局首亮不得获得先驱")

    -- 主动技能授予先驱（如当先）不受 4 人局首亮禁用影响
    H.addHegMark(p[1], "vanguard", 1)
    lu.assertEquals(p[1]:getMark("@!!vanguard"), 1)
  end)
  cleanupRoom()

  -- 4 人局双亮首亮同样不获先驱
  local roomDual = createZiqiaoRoomWithPlayers(4)
  FkTest.runInRoom(function()
    setupAllHidden(roomDual, "wei")
    roomDual:setTag("TheFirstToShowRewarded", nil)
    roomDual.players[1]:revealGenerals()
    lu.assertEquals(roomDual.players[1]:getMark("@!!vanguard"), 0, "4 人局双亮首亮亦不得获得先驱")
  end)
  cleanupRoom()

  -- 5 人局对照：首亮正常获得先驱且允许君主升变
  local room5 = createZiqiaoRoomWithPlayers(5)
  FkTest.runInRoom(function()
    setupAllHidden(room5, "shu")
    room5:setTag("TheFirstToShowRewarded", nil)
    lu.assertTrue(FaqRules.allows_lord_ascension(room5))
    room5.players[1]:revealGeneral(false)
    lu.assertEquals(room5.players[1]:getMark("@!!vanguard"), 1, "5 人局首亮应正常获得先驱")
  end)
end

function Testfaq_core_rules:testYinyangFishUniversalCapAtFive()
  local room = support.initZiqiaoRoom()
  local p1 = room.players[1]
  FkTest.runInRoom(function()
    setupAllHidden(room, "wei")
    room:setPlayerMark(p1, "@!!yinyangfish", 0)

    -- 正常累加至上限 5，超出部分截断
    H.addHegMark(p1, "yinyangfish", 3)
    lu.assertEquals(p1:getMark("@!!yinyangfish"), 3)
    H.addHegMark(p1, "yinyangfish", 4)
    lu.assertEquals(p1:getMark("@!!yinyangfish"), 5, "单次过量获得阴阳鱼应截断至 5")
    H.addHegMark(p1, "yinyangfish", 1)
    lu.assertEquals(p1:getMark("@!!yinyangfish"), 5, "已满 5 枚后再获得仍保持 5")

    -- 消耗 1 枚降至 4 枚，再触发双亮应得 2 枚阴阳鱼时应截断补满至 5
    H.removeHegMark(room, p1, "yinyangfish", 1)
    lu.assertEquals(p1:getMark("@!!yinyangfish"), 4)
    room:setPlayerMark(p1, "HalfMaxHpLeft", 2)
    p1:revealGeneral(false)
    p1:revealGeneral(true)
    lu.assertEquals(p1:getMark("@!!yinyangfish"), 5, "双 2.5 双亮在已有 4 枚时应补至 5 不溢出")
    lu.assertTrue(p1:hasSkill("yinyangfish_skill&"))

    -- 珠联璧合与先驱不受阴阳鱼上限 5 约束
    local beforeCompanion = p1:getMark("@!!companion")
    local beforeVanguard = p1:getMark("@!!vanguard")
    H.addHegMark(p1, "companion", 6)
    H.addHegMark(p1, "vanguard", 6)
    lu.assertEquals(p1:getMark("@!!companion"), beforeCompanion + 6)
    lu.assertEquals(p1:getMark("@!!vanguard"), beforeVanguard + 6)
  end)
end

-- 走本模式注册的出牌客户端：普通先驱点确定，野心家点选项直接提交。
local function useVanguard(room, owner, target, mark, canView)
  local name = mark == "wild" and "wild_skill&" or "vanguard_skill&"
  local reply
  clientRoom.run(room, function(players)
    local board = Fk:getBoardGame("ziqiao_heg_mode")
    local handler = board.client_klass:new(ClientInstance.client).request_handlers.PlayCard:new(players[owner.seat])
    handler.change = {}
    handler:setup()
    lu.assertTrue(handler:skillButtonValidity(name))
    handler:update("SkillButton", name, "click", { selected = true })
    lu.assertEquals(handler:targetValidity(target.id), canView)
    local function wildEnabled()
      local item = handler.scene:getAllItems("Interaction")["1"]
      return table.contains(item.refresh_data or item.spec.options, "wild_vanguard")
    end
    if mark == "wild" then
      lu.assertTrue(wildEnabled(), "有合法目标时预选后可直接点先驱")
      if canView then
        lu.assertEquals(handler.selected_targets, { target.id })
        handler:update("Photo", target.id, "click", { selected = false })
        lu.assertFalse(wildEnabled(), "取消观看目标后，先驱选项应置灰")
      end
    else
      lu.assertEquals(handler.selected_targets, canView and { target.id } or {})
      lu.assertTrue(handler:feasible())
    end
    if canView then handler:update("Photo", target.id, "click", { selected = true }) end
    if mark == "wild" then
      lu.assertTrue(wildEnabled())
      handler:update("Interaction", "1", "finish", "wild_vanguard")
    else
      lu.assertTrue(handler:feasible())
    end
    local notify = ClientInstance.notifyUI
    ClientInstance.notifyUI = function(_, cmd, data) if cmd == "ReplyToServer" then reply = data end end
    local ok, err = pcall(handler.update, handler, "Button", "OK", "click", {})
    ClientInstance.notifyUI = notify
    if not ok then error(err) end
  end)
  lu.assertNotNil(reply)
  lu.assertEquals(reply.targets, canView and { target.id } or {})
  local before = owner:getMark("@!!" .. mark)
  room:handleUseCardReply(owner, reply)
  lu.assertEquals(owner:getMark("@!!" .. mark), before - 1)
end

function Testfaq_core_rules:testWildAndVanguardInSamePlayPhase()
  local room = support.initZiqiaoRoom()
  local owner, target = room.players[1], room.players[2]
  FkTest.runInRoom(function()
    skillTest.installBlankGenerals(room, {"wei", "shu", "wu", "qun"})
    room:setCurrent(owner)
    owner.phase = Player.Play
    if owner:getMark("@!!vanguard") > 0 then
      H.removeHegMark(room, owner, "vanguard", owner:getMark("@!!vanguard"))
    end
    local hand = owner:getCardIds("h")
    if #hand > 0 then room:throwCard(hand, "test", owner, owner) end
    H.addHegMark(owner, "wild", 2)
    target:hideGeneral(true)
    local seen = 0
    FkTest.setRoomBreakpoint(owner, "CustomDialog", function(data)
      if data.component.url == "packages/hegemony/qml/KnownBothBox.qml" then
        lu.assertEquals(data.component.model.prop.cards, {target.general, target:getMark("__heg_deputy")})
        seen = seen + 1
      end
      return false
    end)
    useVanguard(room, owner, target, "wild", true)
    lu.assertEquals(owner:getHandcardNum(), 4)
    H.addHegMark(owner, "vanguard", 2)
    useVanguard(room, owner, target, "vanguard", true)
    useVanguard(room, owner, target, "vanguard", true)
    useVanguard(room, owner, target, "wild", true)
    lu.assertEquals(seen, 4)
    lu.assertFalse(owner:hasSkill("vanguard_skill&"))
    lu.assertFalse(owner:hasSkill("wild_skill&"))
  end)
end

function Testfaq_core_rules:testRemovedHiddenGeneralDoesNotBlockVanguard()
  local room = support.initZiqiaoRoom()
  local owner, target = room.players[1], room.players[2]
  FkTest.runInRoom(function()
    skillTest.installBlankGenerals(room, {"wei", "shu", "wu", "qun"})
    room:setCurrent(owner)
    owner.phase = Player.Play
    target:hideGeneral(true)
    room:setPlayerMark(target, MarkEnum.PlayerRemoved, 1)
    if not owner:isKongcheng() then room:throwCard(owner:getCardIds("h"), "test", owner, owner) end
    H.addHegMark(owner, "vanguard")
    H.addHegMark(owner, "wild")
    useVanguard(room, owner, target, "wild", false)
    lu.assertEquals(owner:getHandcardNum(), 4)
    useVanguard(room, owner, target, "vanguard", false)
    lu.assertEquals(owner:getHandcardNum(), 4)
  end)
end

function Testfaq_core_rules:testModeIsolationInUpstreamHegemony()
  local room = support.initRoom()
  local p1 = room.players[1]
  FkTest.runInRoom(function()
    room:setPlayerMark(p1, "@!!yinyangfish", 0)
    H.addHegMark(p1, "yinyangfish", 6)
    lu.assertEquals(p1:getMark("@!!yinyangfish"), 6, "上游标准国战不应受汉晋阴阳鱼 5 上限约束")
  end)
end

function Testfaq_core_rules:testWildMarkerCanUseVanguardAfterRealVanguard()
  local room = createZiqiaoRoomWithPlayers(5)
  local p1 = room.players[1]
  FkTest.runInRoom(function()
    setupAllHidden(room, "wei")
    H.addHegMark(p1, "wild", 1)
    local wild = assert(Fk.skills["wild_skill&"])
    local choices = wild:refresh_interaction(p1, {}, {}, {})
    lu.assertFalse(table.contains(choices, "wild_vanguard"), "取消暗置目标后不能确认先驱")
    lu.assertTrue(table.contains(choices, "draw2"), "可以放弃观看，改选珠联璧合")

    -- 模拟已使用一枚真正的先驱标记：消耗后再次检查野心家转换。
    H.addHegMark(p1, "vanguard", 1)
    H.removeHegMark(room, p1, "vanguard", 1)
    choices = wild:refresh_interaction(p1, {}, { room.players[2] }, {})
    lu.assertTrue(table.contains(choices, "wild_vanguard"),
      "使用过先驱标记后，野心家仍应能转化执行先驱")
  end)
end

function Testfaq_core_rules:testCompanionDirectOptionConfirmsWithoutCardOrTarget()
  local room = support.initZiqiaoRoom()
  local owner = room.players[1]
  FkTest.runInRoom(function()
    skillTest.installBlankGenerals(room, {"wei", "shu", "wu", "qun"})
    room:setCurrent(owner)
    owner.phase = Player.Play
    H.addHegMark(owner, "companion")
    local before = owner:getHandcardNum()
    local reply
    clientRoom.run(room, function(players)
      local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
      local handler = client.request_handlers.PlayCard:new(players[1])
      handler:setup()
      handler:update("SkillButton", "companion_skill&", "click", { selected = true })
      lu.assertFalse(handler:update("Button", "OK", "click", {}))
      handler:update("Interaction", "1", "finish", "draw2")
      local notify = ClientInstance.notifyUI
      ClientInstance.notifyUI = function(_, command, data)
        if command == "ReplyToServer" then reply = data end
      end
      local ok, err = pcall(handler.update, handler, "Button", "OK", "click", {})
      ClientInstance.notifyUI = notify
      if not ok then error(err, 0) end
      handler:_finish()
    end)
    lu.assertNotNil(reply)
    lu.assertEquals(reply.interaction_data, "draw2")
    room:handleUseCardReply(owner, reply)
    lu.assertEquals(owner:getHandcardNum(), before + 2)
    lu.assertEquals(owner:getMark("@!!companion"), 0)
  end)
end

function Testfaq_core_rules:testWildPeachDoesNotUseThePrefilledVanguardTarget()
  local room = support.initZiqiaoRoom()
  local owner, hidden = room.players[1], room.players[2]
  FkTest.runInRoom(function()
    skillTest.installBlankGenerals(room, {"wei", "shu", "wu", "qun"})
    room:setCurrent(owner)
    owner.phase = Player.Play
    room:setPlayerProperty(owner, "hp", owner.maxHp - 1)
    hidden:hideGeneral(true)
    H.addHegMark(owner, "wild")
    local reply
    clientRoom.run(room, function(players)
      local client = Fk:getBoardGame("ziqiao_heg_mode").client_klass:new(ClientInstance.client)
      local handler = client.request_handlers.PlayCard:new(players[1])
      handler:setup()
      handler:update("SkillButton", "wild_skill&", "click", { selected = true })
      lu.assertEquals(handler.selected_targets, { hidden.id })
      handler:update("Interaction", "1", "finish", "companion_peach")
      lu.assertEquals(handler.selected_targets, {})
      local notify = ClientInstance.notifyUI
      ClientInstance.notifyUI = function(_, command, data)
        if command == "ReplyToServer" then reply = data end
      end
      local ok, err = pcall(handler.update, handler, "Button", "OK", "click", {})
      ClientInstance.notifyUI = notify
      if not ok then error(err, 0) end
      handler:_finish()
    end)
    lu.assertNotNil(reply)
    lu.assertEquals(reply.targets, {})
    lu.assertEquals(reply.interaction_data, "companion_peach")
    room:handleUseCardReply(owner, reply)
    lu.assertEquals(owner.hp, owner.maxHp)
    lu.assertEquals(owner:getMark("@!!wild"), 0)
  end)
end

return { name = "faq_core_rules" }
