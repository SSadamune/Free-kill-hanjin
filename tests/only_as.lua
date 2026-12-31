local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local content = __dofile("../../../tests/support/only_as_content.lua")
local clientRoom = __dofile("../../../tests/support/client_room.lua")
local O = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local H = require "packages.hegemony.util"

local function setup()
  Fk.currentResponsePattern = nil
  -- 从选将开始固定白板，避免随机开局技能留下额外的牌或状态。
  return support.initBlankZiqiaoRoom({ "han", "wei", "shu", "wu", "qun", "jin", "han", "wei" })
end

local function teardown()
  Fk.currentResponsePattern = nil
  support.clearRoom()
end

Testziqiao_only_as = { setup = setup, tearDown = teardown }

local function room() return FkTest.room end
local function run(fn) FkTest.runInRoom(fn) end

local function enterBattleRoyal()
  run(function() BattleRoyal.enter(room()) end)
end

local function give(player, name, suit, number)
  local card
  run(function()
    card = room():printCard(name, suit, number)
    room():obtainCard(player, card, true)
  end)
  return card
end

local function hasTarget(t, target)
  return table.contains(t, target)
end

local function markSources(player)
  return player:getMark(O.SOURCE_MARK)
end

function Testziqiao_only_as:testSourceUnionIndependentRemovalAndSync()
  local player = room().players[1]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local heartUid = nil
  run(function()
    heartUid = O.addSource(room(), {
      def = "ziqiao_test_heart_dismantlement",
      holder = player,
      duration = "game",
    })
  end)

  local useTargets = O.availableTargets(room(), player, peach.id, "use")
  lu.assertTrue(hasTarget(useTargets, "ziqiao__slash"))
  lu.assertTrue(hasTarget(useTargets, "ziqiao__jink"))
  lu.assertTrue(hasTarget(useTargets, "ziqiao__dismantlement"))
  local responseTargets = O.availableTargets(room(), player, peach.id, "response")
  lu.assertTrue(hasTarget(responseTargets, "ziqiao__slash"))
  lu.assertTrue(hasTarget(responseTargets, "ziqiao__jink"))
  lu.assertFalse(hasTarget(responseTargets, "ziqiao__dismantlement"))
  -- 红桃来源只允许“使用”，不授予打出拆的权限。
  lu.assertTrue(O.isForbidden(player, peach))

  local mark = markSources(player)
  lu.assertTrue(type(mark) == "table")
  local defs = {}
  for _, rec in ipairs(mark) do defs[rec.def] = true end
  lu.assertTrue(defs["battle_royal"])
  lu.assertTrue(defs["ziqiao_test_heart_dismantlement"])

  run(function() O.removeSource(room(), heartUid) end)
  lu.assertFalse(hasTarget(O.availableTargets(room(), player, peach.id, "use"), "ziqiao__dismantlement"))
  lu.assertTrue(O.isForbidden(player, peach))
  mark = markSources(player)
  for _, rec in ipairs(mark) do
    lu.assertNotEquals(rec.def, "ziqiao_test_heart_dismantlement")
  end

  -- 二次 GameStart 初始化不得清除已登记来源。
  run(function()
    O.addSource(room(), {
      def = "ziqiao_test_heart_dismantlement", holder = player, duration = "game",
    })
    room().logic:trigger(fk.GameStart, player, {})
  end)
  lu.assertTrue(hasTarget(O.availableTargets(room(), player, peach.id, "use"), "ziqiao__dismantlement"))

  run(function() O.clearSources(room(), player) end)
  lu.assertFalse(O.isForbidden(player, peach))
  lu.assertEquals(markSources(player), 0)
end

function Testziqiao_only_as:testTurnExpiryAndIndependentSources()
  local player = room().players[1]
  enterBattleRoyal()
  local material = give(player, "ziqiao__jink", Card.Spade, 4)
  run(function()
    O.addSource(room(), {
      def = "tuxi",
      holder = player,
      duration = "turn",
      cards = { material.id },
    })
  end)
  lu.assertTrue(hasTarget(O.availableTargets(room(), player, material.id, "use"), "ziqiao__slash"))
  local other = give(player, "ziqiao__jink", Card.Spade, 5)
  lu.assertFalse(hasTarget(O.availableTargets(room(), player, other.id, "use"), "ziqiao__slash"))
  run(function() room().logic:trigger(fk.TurnEnd, player, {}) end)
  lu.assertFalse(hasTarget(O.availableTargets(room(), player, material.id, "use"), "ziqiao__slash"))
  lu.assertFalse(O.isForbidden(player, material))
  local mark = markSources(player)
  for _, rec in ipairs(mark) do lu.assertNotEquals(rec.def, "tuxi") end
  lu.assertNotNil(table.find(mark, function(rec) return rec.def == "battle_royal" end))
end

function Testziqiao_only_as:testInternalRuleTriggersAreNotPlayerChoiceEntries()
  local count = 0
  for _, list in pairs(room().logic.skill_table or {}) do
    for _, s in ipairs(list) do
      local skel = s:getSkeleton()
      if skel ~= nil and skel.name == O.RULE_SKILL then
        count = count + 1
        -- Positive priorities enter the trigger-selection UI when another global
        -- trigger shares the timing. The internal rule must run automatically.
        lu.assertTrue(s.priority <= 0, "Internal rule trigger must not be a player choice: " .. s.name)
        lu.assertTrue(s.mute, "Internal rule trigger must stay mute")
      end
    end
  end
  lu.assertTrue(count > 0)
end

function Testziqiao_only_as:testRealUseRequestRejectsDirectPeachAndAllowsConversion()
  local player, target = room().players[1], room().players[2]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local hp = target.hp
  lu.assertTrue(player:prohibitUse(peach))
  lu.assertTrue(player:prohibitResponse(peach))

  -- 服务端复核：即使伪造直接使用实体桃的回复，PreCardUse 也会中止。
  local directUse
  FkTest.setNextReplies(player, { { card = peach.id, targets = { target.id } } })
  run(function()
    directUse = room():askToUseCard(player, {
      pattern = "slash", skill_name = "ziqiao_test_direct", cancelable = true,
    })
  end)
  lu.assertNotNil(directUse)
  run(function() room():useCard(directUse) end)
  lu.assertEquals(target.hp, hp)
  lu.assertTrue(table.contains(player:getCardIds("h"), peach.id))
  lu.assertEquals(Fk:getCardById(peach.id).trueName, "peach")

  -- 真实 AskForUseCard → handleUseCardReply → before_use → PreCardUse。
  local use
  FkTest.setNextReplies(player, { {
    card = { skill = BattleRoyal.SKILL, subcards = { peach.id } },
    targets = { target.id },
    interaction_data = "ziqiao__slash",
  } })
  run(function()
    use = room():askToUseCard(player, {
      pattern = "slash", skill_name = "ziqiao_test_converted", cancelable = true,
    })
  end)
  lu.assertNotNil(use)
  lu.assertEquals(use.card.trueName, "slash")
  lu.assertTrue(table.contains(use.card.skillNames, BattleRoyal.SKILL))
  lu.assertFalse(table.contains(use.card.skillNames, "ziqiao_only_as"))
  lu.assertEquals(use.card.subcards, { peach.id })
  -- 实体牌本身牌名不变。
  lu.assertEquals(Fk:getCardById(peach.id).trueName, "peach")
  run(function() room():useCard(use) end)
  lu.assertEquals(target.hp, hp - 1)
  lu.assertFalse(table.contains(player:getCardIds("h"), peach.id))
end

function Testziqiao_only_as:testHiddenBazhenKeepsConvertedResponseRequest()
  local player = room().players[1]
  run(function()
    skill_test.installDualGenerals(room(), player, {
      main = "ziqiao_heg__shu011", deputy = "ziqiao_test__shu_2", kingdom = "shu",
    })
    player:hideGeneral(false)
  end)
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  FkTest.setNextReplies(player, { {
    card = { skill = BattleRoyal.SKILL, subcards = { peach.id } },
    targets = {}, interaction_data = "ziqiao__jink",
  } })
  local respond
  run(function()
    respond = room():askToResponse(player, {
      pattern = "jink", skill_name = "ziqiao_test_response", cancelable = true,
    })
  end)
  lu.assertNotNil(respond)
  lu.assertEquals(respond.card.trueName, "jink")
  lu.assertEquals(respond.card.subcards, { peach.id })
  lu.assertFalse(player:hasShownSkill("ziqiao__skill_shu011_1"))
  run(function() room():responseCard(respond) end)
  lu.assertFalse(table.contains(player:getCardIds("h"), peach.id))
end

function Testziqiao_only_as:testRealResponseRequestAndDirectResponseRejection()
  local player = room().players[1]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)

  -- 伪造直接打出实体桃：PreCardRespond 中止，桃仍在手。
  local direct
  FkTest.setNextReplies(player, { { card = peach.id } })
  run(function()
    direct = room():askToResponse(player, {
      pattern = "jink", skill_name = "ziqiao_test_response", cancelable = true,
    })
  end)
  lu.assertNotNil(direct)
  run(function() room():responseCard(direct) end)
  lu.assertTrue(table.contains(player:getCardIds("h"), peach.id))

  -- 真实响应请求，选择鏖战提供的桃当闪。
  local respond
  FkTest.setNextReplies(player, { {
    card = { skill = BattleRoyal.SKILL, subcards = { peach.id } },
    targets = {},
    interaction_data = "ziqiao__jink",
  } })
  run(function()
    respond = room():askToResponse(player, {
      pattern = "jink", skill_name = "ziqiao_test_response", cancelable = true,
    })
  end)
  lu.assertNotNil(respond)
  lu.assertEquals(respond.card.trueName, "jink")
  lu.assertEquals(respond.card.subcards, { peach.id })
  run(function() room():responseCard(respond) end)
  lu.assertFalse(table.contains(player:getCardIds("h"), peach.id))
  lu.assertEquals(Fk:getCardById(peach.id).trueName, "peach")

  -- 桃当【杀】打出：真实打出请求按 pattern 只接受杀。
  local peach2 = give(player, "ziqiao__peach", Card.Spade, 7)
  local slashRespond
  FkTest.setNextReplies(player, { {
    card = { skill = BattleRoyal.SKILL, subcards = { peach2.id } },
    targets = {},
    interaction_data = "ziqiao__slash",
  } })
  run(function()
    slashRespond = room():askToResponse(player, {
      pattern = "slash", skill_name = "ziqiao_test_response", cancelable = true,
    })
  end)
  lu.assertNotNil(slashRespond)
  lu.assertEquals(slashRespond.card.trueName, "slash")
  run(function() room():responseCard(slashRespond) end)
  lu.assertFalse(table.contains(player:getCardIds("h"), peach2.id))
  lu.assertEquals(Fk:getCardById(peach2.id).trueName, "peach")
end

function Testziqiao_only_as:testPeachAsJinkUseOffsetsRealSlash()
  local victim, attacker = room().players[1], room().players[2]
  enterBattleRoyal()
  local peach = give(victim, "ziqiao__peach", Card.Heart, 4)
  local hp = victim.hp
  -- 被【杀】时询问“使用【闪】”走 AskForUseCard（ReqUseCard + pattern jink），
  -- 不是 AskForResponseCard。鏖战的桃当闪必须在这里可选并由服务端接受。
  FkTest.setNextReplies(victim, { {
    card = { skill = BattleRoyal.SKILL, subcards = { peach.id } },
    targets = {},
    interaction_data = "ziqiao__jink",
  } })
  run(function() room():useVirtualCard("slash", nil, attacker, victim) end)
  lu.assertEquals(victim.hp, hp)
  lu.assertFalse(table.contains(victim:getCardIds("h"), peach.id))
  lu.assertEquals(Fk:getCardById(peach.id).trueName, "peach")
end

function Testziqiao_only_as:testClientRequestWindowsShowOnlyCurrentLegalUse()
  local player = room().players[1]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local result = {}
  FkTest.runInClient(function()
    -- 测试后端不会把本房间的移动通知重放进长期存活的 Client 实例；只补
    -- 客户端自己的手牌入口，请求处理器、技能过滤与目标判断仍走真实客户端路径。
    Self.player_cards[Player.Hand] = { peach.id }
    local function inspect(command, data)
      Fk.currentResponsePattern = data and data[2] or nil
      ClientInstance:setupRequestHandler(Self, command, data)
      local handler = ClientInstance.current_request_handler
      handler.skill_name = BattleRoyal.SKILL
      handler:setupInteraction()
      local skill = Fk.skills[BattleRoyal.SKILL]
      local choices = skill.interaction.spec.choices or {}
      local card = skill:viewAs(Self, { peach.id })
      return {
        mode = O.currentMode(Self),
        choices = table.simpleClone(choices),
        default = skill.interaction.data,
        built = card and card.trueName or nil,
      }
    end
    -- 先建立出牌阶段的杀选择，随后切换到被杀询问闪的窗口，检查不沿用旧选择。
    result.play = inspect("PlayCard")
    result.useJink = inspect("AskForUseCard", { "", "jink", "", true, {} })
    result.responseJink = inspect("AskForResponseCard", { "", "jink", "", true, {} })
    result.responseSlash = inspect("AskForResponseCard", { "", "slash", "", true, {} })
    ClientInstance.current_request_handler = nil
    Fk.currentResponsePattern = nil
  end)

  local function only(entry, expected)
    lu.assertEquals(#entry.choices, 1)
    lu.assertEquals(entry.choices[1], expected)
    lu.assertEquals(entry.default, expected)
    lu.assertEquals(entry.built, Fk.all_card_types[expected].trueName)
  end
  lu.assertEquals(result.play.mode, "use")
  only(result.play, "ziqiao__slash")
  lu.assertEquals(result.useJink.mode, "use")
  only(result.useJink, "ziqiao__jink")
  lu.assertEquals(result.responseJink.mode, "response")
  only(result.responseJink, "ziqiao__jink")
  only(result.responseSlash, "ziqiao__slash")
end

function Testziqiao_only_as:testWoodenOxPileIsHandlyAndConverted()
  local player, target = room().players[1], room().players[2]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  run(function()
    room():handleAddLoseSkills(player, "ziqiao__wooden_ox_skill", nil, false, true)
    player:addToPile("$sa_carriage", peach.id, false, "ziqiao__wooden_ox_skill")
  end)
  lu.assertTrue(table.contains(player:getHandlyIds(true), peach.id))
  lu.assertTrue(O.isForbidden(player, peach))
  lu.assertTrue(hasTarget(O.availableTargets(room(), player, peach.id, "response"), "ziqiao__jink"))

  local use
  FkTest.setNextReplies(player, { {
    card = { skill = BattleRoyal.SKILL, subcards = { peach.id } },
    targets = {},
    interaction_data = "ziqiao__jink",
  } })
  run(function()
    use = room():askToResponse(player, {
      pattern = "jink", skill_name = "ziqiao_test_wooden_ox", cancelable = true,
    })
  end)
  lu.assertNotNil(use)
  lu.assertEquals(use.card.trueName, "jink")
  run(function() room():responseCard(use) end)
  lu.assertFalse(table.contains(player:getHandlyIds(true), peach.id))
end

function Testziqiao_only_as:testAocaiRestrictedTopCardsOfferConversion()
  local player = room().players[1]
  enterBattleRoyal()
  run(function() room():handleAddLoseSkills(player, content.jijiu, nil, false, true) end)
  run(function() room():handleAddLoseSkills(player, "ziqiao__aocai", nil, false, true) end)
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  -- 将傲才要看的顶牌放到牌堆顶。
  run(function()
    table.removeOne(player.player_cards[Player.Hand], peach.id)
    table.insert(room().draw_pile, 1, peach.id)
    room().card_place[peach.id] = Card.DrawPile
  end)
  lu.assertTrue(O.isForbidden(player, peach))

  local respond
  FkTest.setNextReplies(player, {
    { card = { skill = "ziqiao__aocai", subcards = {} }, targets = {} },
    { cards = { peach.id }, choice = "将【桃】当【闪】打出" },
    { "" },
  })
  run(function()
    respond = room():askToResponse(player, {
      pattern = "jink", skill_name = "ziqiao_test_aocai", cancelable = true,
    })
  end)
  lu.assertNotNil(respond)
  lu.assertEquals(respond.card.trueName, "jink")
  lu.assertEquals(respond.card.subcards, { peach.id })
  run(function() room():responseCard(respond) end)
  lu.assertEquals(Fk:getCardById(peach.id).trueName, "peach")
end

function Testziqiao_only_as:testUseOnlyDismantlementThroughRealUseRequest()
  local player, target = room().players[1], room().players[2]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local legalActions
  run(function()
    room():handleAddLoseSkills(player, content.heart, nil, false, true)
    O.addSource(room(), {
      def = "ziqiao_test_heart_dismantlement", holder = player, duration = "game",
    })
    legalActions = O.actionsForCard(room(), player, peach.id, "use", { check_legal = true })
  end)
  local handCount = #target:getCardIds("h")
  -- use 询问必须按 pattern 过滤：当前请求是拆，杀不在候选内。
  lu.assertFalse(O.targetAllowedInRequest(player, "ziqiao__slash", peach.id, "use", "dismantlement"))
  -- 使用窗口不能因为 pattern 非空就把被动【闪】当成可用转换。
  local hasJink, hasSlash = false, false
  for _, action in ipairs(legalActions) do
    if action.target == "ziqiao__jink" then hasJink = true end
    if action.target == "ziqiao__slash" then hasSlash = true end
  end
  lu.assertFalse(hasJink)
  lu.assertTrue(hasSlash)
  local use
  FkTest.setNextReplies(player, { {
    card = { skill = content.heart, subcards = { peach.id } },
    targets = { target.id },
    interaction_data = "ziqiao__dismantlement",
  } })
  run(function()
    use = room():askToUseCard(player, {
      pattern = "dismantlement", skill_name = "ziqiao_test_dismantlement", cancelable = true,
    })
  end)
  lu.assertNotNil(use)
  lu.assertEquals(use.card.trueName, "dismantlement")
  lu.assertTrue(table.contains(use.card.skillNames, content.heart))
  lu.assertFalse(table.contains(use.card.skillNames, BattleRoyal.SKILL))
  run(function() room():useCard(use) end)
  lu.assertEquals(#target:getCardIds("h"), handCount - 1)

  -- 仅 use 权限的来源：use 窗口可用，纯 response 窗口不可用。
  give(player, "ziqiao__jink", Card.Heart, 8)
  run(function()
    O.clearSources(room(), player)
    O.addSource(room(), {
      def = "ziqiao_test_heart_dismantlement", holder = player, duration = "game",
    })
  end)
  lu.assertTrue(O.hasAvailable(player, "use"))
  lu.assertFalse(O.hasAvailable(player, "response"))
end

function Testziqiao_only_as:testSyntaxDoesNotGrantSkillAndEntriesStayWithSource()
  local player = room().players[1]
  lu.assertNil(Fk.skills["ziqiao_only_as"])
  lu.assertFalse(player:hasSkill(BattleRoyal.SKILL, true, true))
  enterBattleRoyal()
  lu.assertTrue(player:hasSkill(BattleRoyal.SKILL, true, true))
  lu.assertEquals(Fk:translate(BattleRoyal.SKILL), "鏖战")
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local asSlash, asDismantlement, asHeart
  run(function()
    room():handleAddLoseSkills(player, content.heart, nil, false, true)
    O.addSource(room(), {
      def = "ziqiao_test_heart_dismantlement", holder = player, duration = "game",
    })
    -- 目标距离要在同一房间的座次上计算，避免混用服务端角色与客户端座次。
    asSlash = O.cardSelectable(player, peach.id, "ziqiao__slash", "battle_royal")
    asDismantlement = O.cardSelectable(player, peach.id, "ziqiao__dismantlement", "battle_royal")
    asHeart = O.cardSelectable(player, peach.id, "ziqiao__dismantlement", "ziqiao_test_heart_dismantlement")
  end)
  -- 用途并存，但各自的转换入口仅能执行自己的效果。
  lu.assertTrue(asSlash)
  lu.assertFalse(asDismantlement)
  lu.assertTrue(asHeart)
  local use
  FkTest.setNextReplies(player, { {
    card = { skill = BattleRoyal.SKILL, subcards = { peach.id } },
    targets = { room().players[2].id }, interaction_data = "ziqiao__dismantlement",
  }, "" })
  run(function()
    use = room():askToUseCard(player, { pattern = "dismantlement", cancelable = true })
  end)
  lu.assertNil(use)
  lu.assertTrue(table.contains(player:getCardIds("h"), peach.id))
end

function Testziqiao_only_as:testJijiuAndLongdanConversionsAreNotBlocked()
  local player, target = room().players[1], room().players[2]
  enterBattleRoyal()
  run(function() room():handleAddLoseSkills(player, content.jijiu, nil, false, true) end)
  run(function() room():handleAddLoseSkills(player, content.longdan, nil, false, true) end)
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)

  -- 急救同名桃转桃：只允许“使用”求桃；走真实 askToUseCard/使用流程并回复体力。
  run(function()
    room():setCurrent(room().players[2])
    room():setPlayerProperty(player, "hp", player.maxHp - 1)
  end)
  lu.assertFalse(Fk.skills[content.jijiu]:enabledAtResponse(player, true))
  lu.assertTrue(Fk.skills[content.jijiu]:enabledAtResponse(player, false))
  local hp = player.hp
  local jijiuUse
  FkTest.setNextReplies(player, { {
    card = { skill = content.jijiu, subcards = { peach.id } },
    targets = { player.id },
  } })
  run(function()
    jijiuUse = room():askToUseCard(player, {
      pattern = "peach", skill_name = "ziqiao_test_jijiu", cancelable = true,
    })
  end)
  lu.assertNotNil(jijiuUse)
  lu.assertEquals(jijiuUse.card.trueName, "peach")
  lu.assertTrue(jijiuUse.card:isConverted())
  run(function() room():useCard(jijiuUse) end)
  lu.assertEquals(player.hp, hp + 1)
  lu.assertFalse(table.contains(player:getCardIds("h"), peach.id))

  -- 龙胆桃转酒：真实使用请求。
  local peach2 = give(player, "ziqiao__peach", Card.Heart, 5)
  local wineUse
  FkTest.setNextReplies(player, { {
    card = { skill = content.longdan, subcards = { peach2.id } },
    targets = { player.id },
  } })
  run(function()
    wineUse = room():askToUseCard(player, {
      pattern = "analeptic", skill_name = "ziqiao_test_longdan", cancelable = true,
    })
  end)
  lu.assertNotNil(wineUse)
  lu.assertEquals(wineUse.card.trueName, "analeptic")
  run(function() room():useCard(wineUse) end)
  lu.assertTrue(player.drank > 0)
end

function Testziqiao_only_as:testClientViewAsBuildsConvertedCardWithoutServerTag()
  local player = room().players[1]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local clientCard
  FkTest.runInClient(function()
    local skill = Fk.skills[BattleRoyal.SKILL]
    skill.interaction.data = "ziqiao__slash"
    clientCard = skill:viewAs(Self, { peach.id })
    skill.interaction.data = nil
  end)
  lu.assertNotNil(clientCard)
  lu.assertEquals(clientCard.name, "ziqiao__slash")
  lu.assertEquals(clientCard.trueName, "slash")
  lu.assertEquals(clientCard.subcards, { peach.id })
  lu.assertNotNil(clientCard:getMark(O.CARD_MARK))
end

function Testziqiao_only_as:testServerConversionIgnoresClientResponseHandler()
  local player = room().players[1]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local idle, selectable, responding, after
  run(function()
    local saved = ClientInstance.current_request_handler
    ClientInstance.current_request_handler = {class = ClientInstance.request_handlers["AskForResponseCard"]}
    idle = O.currentMode(player)
    selectable = O.cardSelectable(player, peach.id, "ziqiao__slash", "battle_royal")
    O.pushRequest(room(), player, "response", "jink")
    responding = O.currentMode(player)
    O.popRequest(room())
    after = O.currentMode(player)
    ClientInstance.current_request_handler = saved
  end)
  lu.assertEquals(idle, "use")
  lu.assertTrue(selectable)
  lu.assertEquals(responding, "response")
  lu.assertEquals(after, "use")
end

function Testziqiao_only_as:testClientRequestHandlerDistinguishesUseAndResponse()
  local player = room().players[1]
  enterBattleRoyal()
  local useMode, responseMode, useHandler, responseHandler
  FkTest.runInClient(function()
    local useClass = ClientInstance.request_handlers["AskForUseCard"]
    local responseClass = ClientInstance.request_handlers["AskForResponseCard"]
    useHandler = setmetatable({ class = useClass, extra_data = {} }, { __index = useClass })
    ClientInstance.current_request_handler = useHandler
    Fk.currentResponsePattern = "dismantlement"
    useMode = O.currentMode(Self)
    responseHandler = setmetatable({ class = responseClass, extra_data = {} },
      { __index = responseClass })
    ClientInstance.current_request_handler = responseHandler
    Fk.currentResponsePattern = "jink"
    responseMode = O.currentMode(Self)
    ClientInstance.current_request_handler = nil
    Fk.currentResponsePattern = nil
  end)
  lu.assertEquals(useHandler.class.name, "ReqUseCard")
  lu.assertEquals(responseHandler.class.name, "ReqResponseCard")
  lu.assertEquals(useMode, "use")
  lu.assertEquals(responseMode, "response")
end

function Testziqiao_only_as:testForgedTargetsPatternsAndExpiredSourcesAreRejected()
  local player = room().players[1]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local skill = Fk.skills[BattleRoyal.SKILL]

  -- 合法目标会在服务端复核后写入 verified。
  local ok = false
  run(function()
    ok = O.validateUse(room(), player, {
      from = player, tos = {}, card = O.buildCard(player, peach.id, "ziqiao__jink", BattleRoyal.SKILL),
    }, { mode = "response", pattern = "jink" })
  end)
  lu.assertTrue(ok)

  -- 伪造目标：鏖战不提供桃当桃。
  local badTarget = false
  run(function()
    local card = O.buildCard(player, peach.id, "ziqiao__peach", BattleRoyal.SKILL)
    badTarget = O.validateUse(room(), player, { from = player, tos = {}, card = card },
      { mode = "use", pattern = "peach" })
  end)
  lu.assertFalse(badTarget)

  -- 伪造请求模式：拆只有使用权限，在响应窗口不得成立。
  local heartUid
  run(function()
    heartUid = O.addSource(room(), {
      def = "ziqiao_test_heart_dismantlement", holder = player, duration = "game",
    })
  end)
  local badMode = false
  run(function()
    local card = O.buildCard(player, peach.id, "ziqiao__dismantlement", BattleRoyal.SKILL)
    badMode = O.validateUse(room(), player, { from = player, tos = {}, card = card },
      { mode = "response", pattern = "dismantlement" })
  end)
  lu.assertFalse(badMode)
  run(function() O.removeSource(room(), heartUid) end)

  -- 伪造底牌：即使人为写入 verified 记录，底牌不匹配鏖战来源也必须失败。
  local blank = give(player, "ziqiao__jink", Card.Spade, 9)
  local forgedSubcard = false
  run(function()
    local card = O.buildCard(player, blank.id, "ziqiao__slash", BattleRoyal.SKILL)
    card:setMark(O.VERIFIED_MARK, { mode = "use", pattern = "slash" })
    forgedSubcard = O.validateUse(room(), player,
      { from = player, tos = {}, card = card }, { mode = "use", pattern = "slash" })
  end)
  lu.assertFalse(forgedSubcard)

  -- 过期来源：移除鏖战来源后，回合来源新增再推进回合，应完全失效。
  run(function() O.clearSources(room(), player) end)
  local uid
  run(function()
    uid = O.addSource(room(), {
      def = "tuxi", holder = player, duration = "turn", cards = { peach.id },
    })
  end)
  run(function() O.advanceTurn(room()) end)
  local expired = false
  run(function()
    local card = O.buildCard(player, peach.id, "ziqiao__slash", BattleRoyal.SKILL)
    expired = O.validateUse(room(), player, { from = player, tos = {}, card = card },
      { mode = "use", pattern = "slash" })
  end)
  lu.assertFalse(expired)
end

function Testziqiao_only_as:testRoundDurationExpiresOnRoundStart()
  local player = room().players[1]
  enterBattleRoyal()
  run(function() O.clearSources(room(), player) end)
  local material = give(player, "ziqiao__jink", Card.Spade, 8)
  run(function()
    O.addSource(room(), {
      def = "tuxi", holder = player, duration = "round", cards = { material.id },
    })
  end)
  lu.assertTrue(hasTarget(O.availableTargets(room(), player, material.id, "use"), "ziqiao__slash"))
  run(function()
    room():setBanner("RoundCount", (room():getBanner("RoundCount") or 0) + 1)
    -- 直接调用真实注册在 fk.RoundStart 上的汉晋 refresh effect，避免 testmode
    -- 的其它 RoundStart 流程产生新的回合请求。
    for _, s in ipairs(room().logic.skill_table[fk.RoundStart] or {}) do
      if s:getSkeleton() ~= nil and s:getSkeleton().name == O.RULE_SKILL then
        s:refresh(fk.RoundStart:new(room(), player, {}), player, player, {})
      end
    end
  end)
  lu.assertFalse(hasTarget(O.availableTargets(room(), player, material.id, "use"), "ziqiao__slash"))
end

function Testziqiao_only_as:testRestrictedAuthorizationIsBoundAndCleared()
  local player = room().players[1]
  enterBattleRoyal()
  local first, second = give(player, "ziqiao__jink", Card.Spade, 6),
    give(player, "ziqiao__jink", Card.Spade, 7)
  run(function()
    O.authorizeCard(room(), player, first.id, "test")
  end)
  lu.assertTrue(O.isAuthorized(room(), player, first.id))
  lu.assertFalse(O.isAuthorized(room(), player, second.id))
  run(function()
    room():moveCardTo(first.id, Card.DiscardPile, nil, fk.ReasonPut, nil, nil, true)
  end)
  lu.assertFalse(O.isAuthorized(room(), player, first.id))
  run(function() O.clearAuthorization(room(), player) end)
  lu.assertFalse(O.isAuthorized(room(), player, first.id))
end

function Testziqiao_only_as:testSkillSourceFollowsGeneralVisibilityAndLoss()
  local player = room().players[1]
  enterBattleRoyal()
  local slash = give(player, "ziqiao__slash", Card.Spade, 4)
  run(function()
    room():changeHero(player, "ziqiao_test__only_as_source_holder", false, false, false, false, false)
    room():setPlayerMark(player, "__heg_general", "ziqiao_test__only_as_source_holder")
    player:revealGeneral(false)
  end)
  local uid
  run(function()
    uid = O.addSource(room(), {
      def = "shuangren",
      holder = player,
      duration = "game",
      skill = "ziqiao_test__only_as_source_skill",
    })
  end)
  lu.assertTrue(hasTarget(O.availableTargets(room(), player, slash.id, "use"), "ziqiao__collateral"))

  local current = room()
  local notices = {}
  local broadcast = current.doBroadcastNotify
  function current:doBroadcastNotify(command, data, players)
    if command == "SetPlayerMark" and data[1] == player.id and data[2] == O.SOURCE_MARK then
      table.insert(notices, data[3])
    end
    return broadcast(self, command, data, players)
  end
  run(function() O.refresh(current) end)
  lu.assertEquals(notices, {})

  -- 暗置时技能暂时失效，但来源保留，重新明置后恢复。
  run(function() player:hideGeneral(false) end)
  lu.assertFalse(hasTarget(O.availableTargets(room(), player, slash.id, "use"), "ziqiao__collateral"))
  local mark = markSources(player)
  for _, rec in ipairs(type(mark) == "table" and mark or {}) do
    lu.assertNotEquals(rec.def, "shuangren")
  end
  run(function() player:revealGeneral(false) end)
  lu.assertTrue(hasTarget(O.availableTargets(room(), player, slash.id, "use"), "ziqiao__collateral"))

  -- 技能被临时无效化时 hasShownSkill 为 false，来源应暂时失效并可恢复。
  local invalidTargets
  run(function()
    room():invalidateSkill(player, "ziqiao_test__only_as_source_skill", "", "test")
    lu.assertFalse(player:hasShownSkill("ziqiao_test__only_as_source_skill"), "来源技能应在真实房间内无效")
    O.refresh(room())
    invalidTargets = O.availableTargets(room(), player, slash.id, "use")
  end)
  lu.assertFalse(hasTarget(invalidTargets, "ziqiao__collateral"))
  run(function()
    room():validateSkill(player, "ziqiao_test__only_as_source_skill", "", "test")
    O.refresh(room())
  end)
  lu.assertTrue(hasTarget(O.availableTargets(room(), player, slash.id, "use"), "ziqiao__collateral"))

  -- 更换武将后来源所属技能不存在，来源应被永久移除。
  run(function()
    room():changeHero(player, "ziqiao_test__wei_1", false, false, false, false, false)
    room():setPlayerMark(player, "__heg_general", "ziqiao_test__wei_1")
    O.refresh(room())
  end)
  lu.assertFalse(hasTarget(O.availableTargets(room(), player, slash.id, "use"), "ziqiao__collateral"))
end

function Testziqiao_only_as:testForgedConvertedCardAndIllegalTargetAreRejected()
  local player, target = room().players[1], room().players[2]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local hp = target.hp

  -- 未经过服务端请求验证的伪造转化牌不能进入 PreCardUse 之后。
  local forged = O.buildCard(player, peach.id, "ziqiao__slash", BattleRoyal.SKILL)
  run(function()
    room():useCard { from = player, tos = { target.id }, card = forged }
  end)
  lu.assertEquals(target.hp, hp)
  lu.assertTrue(table.contains(player:getCardIds("h"), peach.id))

  -- 目标复核：距离外的角色不能成为转化杀的目标。
  local far = room().players[5]
  local outOfRange = false
  run(function()
    O.clearSources(room(), player)
    O.addSource(room(), { def = "battle_royal", holder = player, duration = "game" })
    local card = O.buildCard(player, peach.id, "ziqiao__slash", BattleRoyal.SKILL)
    outOfRange = O.validateUse(room(), player, { from = player, tos = { far.id }, card = card },
      { mode = "use", pattern = "slash" })
  end)
  lu.assertFalse(outOfRange)

  -- 多目标组合复核：单目标【杀】不能借提交多个各自合法的目标来生效多次。
  local multi = false
  run(function()
    local card = O.buildCard(player, peach.id, "ziqiao__slash", BattleRoyal.SKILL)
    multi = O.validateUse(room(), player, {
      from = player, tos = { room().players[2].id, room().players[3].id }, card = card,
    }, { mode = "use", pattern = "slash" })
  end)
  lu.assertFalse(multi)
end

function Testziqiao_only_as:testAocaiUsePathOffersConversionToSlash()
  local player, target = room().players[1], room().players[2]
  enterBattleRoyal()
  run(function() room():handleAddLoseSkills(player, "ziqiao__aocai", nil, false, true) end)
  local peaches = {
    give(player, "ziqiao__peach", Card.Heart, 4),
    give(player, "ziqiao__peach", Card.Heart, 5),
  }
  run(function()
    for i, card in ipairs(peaches) do
      table.removeOne(player.player_cards[Player.Hand], card.id)
      table.insert(room().draw_pile, i, card.id)
      room().card_place[card.id] = Card.DrawPile
    end
  end)
  local hp = target.hp
  local use
  local top = Fk:getCardById(room().draw_pile[1])
  FkTest.setNextReplies(player, {
    { card = { skill = "ziqiao__aocai", subcards = {} }, targets = { target.id } },
    { cards = { top.id }, choice = "将【桃】当【杀】使用" },
    { card = { skill = "virtual_viewas", subcards = {} }, targets = { target.id },
      interaction_data = "ziqiao__slash" },
    { "" },
  })
  run(function()
    use = room():askToUseCard(player, {
      pattern = "slash", skill_name = "ziqiao_test_aocai_use", cancelable = true,
    })
  end)
  lu.assertNotNil(use)
  lu.assertEquals(use.card.trueName, "slash")
  run(function() room():useCard(use) end)
  lu.assertEquals(target.hp, hp - 1)
end

function Testziqiao_only_as:testClientMarkSyncAndAocaiKeepsRestrictedCardSet()
  local player = room().players[1]
  enterBattleRoyal()
  local clientMark
  FkTest.runInClient(function()
    clientMark = Self:getMark(O.SOURCE_MARK)
  end)
  lu.assertTrue(type(clientMark) == "table")

  -- 傲才只允许牌堆顶两张牌；玩家手里的桃不能通过该入口使用。
  local handPeach = give(player, "ziqiao__peach", Card.Heart, 4)
  local topJink = give(player, "ziqiao__jink", Card.Spade, 5)
  local topSlash = give(player, "ziqiao__slash", Card.Spade, 6)
  run(function()
    for _, card in ipairs({ topJink, topSlash }) do
      table.removeOne(player.player_cards[Player.Hand], card.id)
      table.insert(room().draw_pile, 1, card.id)
      room().card_place[card.id] = Card.DrawPile
    end
  end)
  local result
  FkTest.setNextReplies(player, { { cards = { handPeach.id }, choice = "将【桃】当【闪】打出" } })
  run(function()
    result = O.askRestricted(room(), player, {
      cards = { topJink.id, topSlash.id },
      pattern = "jink",
      is_response = true,
      skill_name = "ziqiao__aocai",
      cancelable = true,
    })
  end)
  lu.assertNil(result)
  lu.assertTrue(table.contains(player:getCardIds("h"), handPeach.id))
end

function Testziqiao_only_as:testAocaiDirectResponseConsumesAuthorization()
  local player = room().players[1]
  enterBattleRoyal()
  local jink = give(player, "ziqiao__jink", Card.Spade, 8)
  run(function()
    room():handleAddLoseSkills(player, "ziqiao__aocai", nil, false, true)
    room():moveCardTo(jink.id, Card.DrawPile, nil, fk.ReasonJustMove, "test", nil, false)
    table.removeOne(room().draw_pile, jink.id)
    table.insert(room().draw_pile, 1, jink.id)
  end)
  FkTest.setNextReplies(player, {
    { card = { skill = "ziqiao__aocai", subcards = {} }, targets = {} },
    { cards = { jink.id }, choice = "打出【闪】" },
  })
  local response
  run(function()
    response = room():askToResponse(player, {
      pattern = "jink", skill_name = "test", cancelable = true,
    })
  end)
  lu.assertNotNil(response)
  lu.assertEquals(response.card.id, jink.id)
  run(function() room():responseCard(response) end)
  lu.assertEquals(room():getCardArea(jink.id), Card.DiscardPile)
  lu.assertNil(O.authorizationEntry(room(), player))
end

local AOCAI = "ziqiao__skill_wu042_1"

local function withZhugeke(fn)
  local r = room()
  local owner, attacker = r.players[1], r.players[2]
  local finished = false
  run(function()
    skill_test.installDualGenerals(r, owner, {
      main = "ziqiao_heg__wu042", deputy = "ziqiao_test__wu_2", kingdom = "wu",
    })
    r:setCurrent(attacker)
    fn(r, owner, attacker)
    lu.assertNil(O.authorizationEntry(r, owner))
    finished = true
  end)
  lu.assertTrue(finished)
end

-- 固定观看顺序，在收到面板时用真实 choiceFilter 检查所选牌及用途。
local function aocaiPair(r, owner, names, index, label, enabled)
  local first, second = r:printCard(names[1]).id, r:printCard(names[2]).id
  r:moveCards { ids = {second, first}, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut }
  local cards = { first, second }
  local panel = { seen = false, chosen = cards[index], other = cards[3 - index] }
  FkTest.setRoomBreakpoint(owner, "AskForCardsAndChoice", function(data)
    if panel.seen or data.prompt ~= "#ziqiao__aocai-choose" then return false end
    lu.assertEquals(data.cards, cards)
    lu.assertEquals(data.disabled, enabled and { panel.other } or cards)
    local filter = Fk.skill_skels[data.filter_skel].extra.choiceFilter
    lu.assertEquals(filter({panel.chosen}, label, data.extra_data), enabled)
    lu.assertFalse(filter({panel.other}, label, data.extra_data))
    panel.seen = true
    FkTest.setNextReplies(owner, { enabled and { cards = {panel.chosen}, choice = label }
      or { cards = {}, choice = "OK" } })
    return false
  end)
  return panel
end

function Testziqiao_only_as:testBuchenZhugekeSeesBothTopCardsWhenAskedForJink()
  withZhugeke(function(r, owner, attacker)
    for _, canDodge in ipairs({ true, false }) do
      local panel = aocaiPair(r, owner, { canDodge and "ziqiao__jink" or "ziqiao__peach", "ziqiao__duel" },
        1, "使用【闪】", canDodge)
      FkTest.setNextReplies(owner, { FkTest.ReplyUseSkill(AOCAI, {}, {}) })
      local before, confirmed = owner.hp, false
      skill_test.withSkillRequests(r, "userealcard_skill", {
        askToUseActiveSkill = function(room, who, params, original)
          lu.assertTableContains(params.extra_data.cardIds, panel.chosen, "实际客户端必须能选中牌堆里的闪")
          local reply = clientRoom.confirmSelection(room, who, params, {panel.chosen}, {})
          confirmed = true
          FkTest.setNextReplies(who, {reply})
          return original(room, who, params)
        end,
      }, function()
        r:useCard {from = attacker, tos = {owner}, card = Fk:cloneCard("ziqiao__slash")}
      end)
      lu.assertTrue(panel.seen)
      lu.assertEquals(confirmed, canDodge)
      lu.assertEquals(owner.hp, canDodge and before or before - 1)
      lu.assertEquals(r:getCardArea(panel.chosen), canDodge and Card.DiscardPile or Card.DrawPile)
      lu.assertEquals(r:getCardArea(panel.other), Card.DrawPile)
    end
  end)
end

function Testziqiao_only_as:testBuchenAocaiUsesBattlePeachToDodgeSlash()
  withZhugeke(function(r, owner, attacker)
    BattleRoyal.enter(r)
    local panel = aocaiPair(r, owner, { "ziqiao__peach", "ziqiao__duel" }, 1, "将【桃】当【闪】使用", true)
    local before = owner.hp
    FkTest.setNextReplies(owner, { FkTest.ReplyUseSkill(AOCAI, {}, {}) })
    r:useCard { from = attacker, tos = {owner}, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertTrue(panel.seen)
    lu.assertEquals(owner.hp, before, "鏖战时应能用牌堆顶的桃抵消杀")
    lu.assertEquals(r:getCardArea(panel.chosen), Card.DiscardPile)
    lu.assertEquals(r.draw_pile[1], panel.other)
  end)
end

function Testziqiao_only_as:testBuchenAocaiRespectsNoPassiveUseForJinkAndPeach()
  withZhugeke(function(r, owner)
    BattleRoyal.enter(r)
    local panel = aocaiPair(r, owner, { "ziqiao__peach", "ziqiao__jink" }, 1, "将【桃】当【闪】使用", false)
    local use = O.askRestricted(r, owner, {
      cards = r:getNCards(2), pattern = "jink", skill_name = AOCAI, prompt = "#ziqiao__aocai-choose",
      extra_data = { not_passive = true },
    })
    lu.assertTrue(panel.seen)
    lu.assertNil(use)
    lu.assertEquals(r:getNCards(2), { panel.chosen, panel.other })
  end)
end

local function respondToArchery(battle)
  withZhugeke(function(r, owner, attacker)
    if battle then BattleRoyal.enter(r) end
    local nullification = r:printCard("ziqiao__nullification", Card.Spade, 11)
    r:obtainCard(owner, nullification, false, fk.ReasonJustMove)
    local panel = aocaiPair(r, owner, { "ziqiao__duel", battle and "ziqiao__peach" or "ziqiao__jink" },
      2, battle and "将【桃】当【闪】打出" or "打出【闪】", true)
    -- 先放弃无懈，等到实际询问打出闪时才发动傲才。
    local requests = {}
    FkTest.setRoomBreakpoint(owner, "AskForUseCard", function(data)
      if data[2] == "nullification" then
        table.insert(requests, data[2])
        FkTest.setNextReplies(owner, { "" })
      end
      return false
    end)
    FkTest.setRoomBreakpoint(owner, "AskForResponseCard", function(data)
      if data[2] == "jink" then
        table.insert(requests, data[2])
        FkTest.setNextReplies(owner, { FkTest.ReplyUseSkill(AOCAI, {}, {}) })
      end
      return false
    end)
    local before = owner.hp
    r:useCard { from = attacker, tos = {owner}, card = Fk:cloneCard("ziqiao__archery_attack") }
    lu.assertEquals(requests, { "nullification", "jink" })
    lu.assertTrue(panel.seen)
    lu.assertEquals(owner.hp, before)
    lu.assertTableContains(owner:getCardIds("h"), nullification.id)
    lu.assertEquals(r:getCardArea(panel.chosen), Card.DiscardPile)
    lu.assertEquals(r.draw_pile[1], panel.other)
  end)
end

function Testziqiao_only_as:testBuchenAocaiRespondsToArcheryWithSecondJink()
  respondToArchery(false)
end

function Testziqiao_only_as:testBuchenAocaiRespondsToArcheryWithBattlePeach()
  respondToArchery(true)
end

local function collateralSlash(loseWeapon)
  withZhugeke(function(r, owner, attacker)
    local target = r.players[3]
    local weapon = r:printCard("ziqiao__spear", Card.Spade, 12)
    r:moveCardTo(weapon, Card.PlayerEquip, owner, fk.ReasonPut, "test", nil, true, owner)
    lu.assertEquals(owner:distanceTo(target), 2)
    lu.assertTrue(owner:inMyAttackRange(target))
    local before, confirmed = target.hp, false
    local panel = aocaiPair(r, owner, { "ziqiao__slash", "ziqiao__duel" }, 1, "使用【杀】", not loseWeapon)
    skill_test.withSkillRequests(r, "slash", {
      askToUseCard = function(room, who, params, original)
        lu.assertIs(who, owner)
        lu.assertEquals(params.extra_data.must_targets, { target.id })
        -- 借刀指定次目标后、实际询问杀前失去武器，次目标仍固定。
        if loseWeapon then
          room:moveCardTo(weapon, Card.DiscardPile, nil, fk.ReasonDiscard, "test")
          lu.assertFalse(owner:inMyAttackRange(target))
        end
        FkTest.setNextReplies(who, { FkTest.ReplyUseSkill(AOCAI, {}, {}) })
        return original(room, who, params)
      end,
    }, function()
      skill_test.withSkillRequests(r, "userealcard_skill", {
        askToUseActiveSkill = function(room, who, params, original)
          local reply = clientRoom.confirmSelection(room, who, params, {panel.chosen}, {target})
          confirmed = true
          FkTest.setNextReplies(who, {reply})
          return original(room, who, params)
        end,
      }, function()
        r:useCard { from = attacker, tos = {owner, target}, card = Fk:cloneCard("ziqiao__collateral") }
      end)
    end)
    lu.assertTrue(panel.seen)
    lu.assertEquals(confirmed, not loseWeapon)
    lu.assertEquals(target.hp, loseWeapon and before or before - 1)
    lu.assertEquals(r:getCardArea(panel.chosen), loseWeapon and Card.DrawPile or Card.DiscardPile)
    lu.assertEquals(r:getCardArea(panel.other), Card.DrawPile)
  end)
end

function Testziqiao_only_as:testBuchenAocaiRejectsUnreachableCollateralTarget()
  collateralSlash(true)
end

function Testziqiao_only_as:testBuchenAocaiUsesSlashOnReachableCollateralTarget()
  collateralSlash(false)
end

function Testziqiao_only_as:testAocaiDirectUseConsumesAuthorization()
  local player, target = room().players[1], room().players[2]
  enterBattleRoyal()
  local slash = give(player, "ziqiao__slash", Card.Spade, 8)
  run(function()
    room():handleAddLoseSkills(player, "ziqiao__aocai", nil, false, true)
    room():moveCardTo(slash.id, Card.DrawPile, nil, fk.ReasonJustMove, "test", nil, false)
    table.removeOne(room().draw_pile, slash.id)
    table.insert(room().draw_pile, 1, slash.id)
  end)
  FkTest.setNextReplies(player, {
    { card = { skill = "ziqiao__aocai", subcards = {} }, targets = { target.id } },
    { cards = { slash.id }, choice = "使用【杀】" },
    { card = { skill = "userealcard_skill", subcards = { slash.id } }, targets = { target.id } },
  })
  local use, hp = nil, target.hp
  run(function()
    use = room():askToUseCard(player, {
      pattern = "slash", skill_name = "test", cancelable = true,
    })
  end)
  lu.assertNotNil(use)
  lu.assertEquals(use.card.id, slash.id)
  run(function() room():useCard(use) end)
  lu.assertEquals(target.hp, hp - 1)
  lu.assertNil(O.authorizationEntry(room(), player))
end

function Testziqiao_only_as:testMovedCardCannotReviveRestrictedAuthorization()
  local player = room().players[1]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 8)
  run(function()
    O.authorizeCard(room(), player, peach.id, "test", { mode = "response", pattern = "jink" })
    room():moveCardTo(peach.id, Card.DiscardPile, nil, fk.ReasonJustMove, "test")
    room():obtainCard(player, peach.id, true)
  end)
  lu.assertFalse(O.isAuthorized(room(), player, peach.id))
  lu.assertNil(O.authorizationEntry(room(), player))
end


function Testziqiao_only_as:testClientTurnSourceUsesSyncedMarkAndExpires()
  local player = room().players[1]
  enterBattleRoyal()
  local peach = give(player, "ziqiao__peach", Card.Heart, 4)
  local srv = room()
  local serial
  run(function()
    O.advanceTurn(room())
    serial = O.turnSerial(room())
    O.addSource(room(), { def = "tuxi", holder = player, duration = "turn", cards = { peach.id } })
  end)
  lu.assertTrue(serial > 0, "turn serial 必须非 0")
  local hasTurn, choices, selectable
  FkTest.runInClient(function()
    -- 测试后端不重放增量 mark；按真实同步载荷复制一次服务端公开 mark。
    Self.player_cards[Player.Hand] = { peach.id }
    Self.mark[O.SOURCE_MARK] = player:getMark(O.SOURCE_MARK)
    for _, source in ipairs(O.activeSources(Self)) do
      if source.def == "tuxi" then hasTurn = true end
    end
    ClientInstance:setupRequestHandler(Self, "PlayCard", nil)
    choices = O.interactionChoices(Self, "tuxi")
    selectable = O.cardSelectable(Self, peach.id, "ziqiao__slash", "tuxi")
  end)
  lu.assertTrue(hasTurn, "客户端应看到同步的 turn 来源")
  lu.assertTrue(#choices > 0, "turn 来源应产生交互候选")
  lu.assertTrue(selectable, "turn 来源的牌应可选并生成杀")
  run(function() O.expireTurn(room()) end)
  local stillTurn = false
  FkTest.runInClient(function()
    Self.player_cards[Player.Hand] = { peach.id }
    Self.mark[O.SOURCE_MARK] = player:getMark(O.SOURCE_MARK)
    for _, source in ipairs(O.activeSources(Self)) do
      if source.def == "tuxi" then stillTurn = true end
    end
  end)
  lu.assertFalse(stillTurn, "服务端清理并同步后客户端不得保留过期来源")
end
return { name = "ziqiao_only_as" }
