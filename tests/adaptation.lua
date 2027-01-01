local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local client_room = __dofile("../../../tests/support/client_room.lua")
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local H = require "packages.hegemony.util"
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
Testziqiao_adaptation = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function use(entries)
  local room = FkTest.room
  local card = Fk:cloneCard("ziqiao_test__blank_basic")
  A.setCardEntries(card, entries)
  return UseCardData:new { from = room.players[1], tos = { room.players[2] }, card = card, extra_data = {} }
end

function Testziqiao_adaptation:testChoiceRequestsKeepTheirNativePresentation()
  local client = ZiqiaoClient:new(ClientInstance.client)
  FkTest.runInRoom(function()
    local function expectPresentation(command, request, presentation)
      local events = {}
      client.client = { notifyUI = function(_, name, data) table.insert(events, { name, data }) end }
      client:notifyUI(command, request)
      lu.assertEquals(events, {
        { "ZiqiaoPromptSkipOffer", false },
        { presentation, request },
      })
    end

    local long = { "这是一段超过按钮适合显示长度的完整选项说明文字", "Cancel" }
    local choiceRequest = { long, long, { 1, 1 }, true, "test", "", true, true }
    expectPresentation("AskForChoices", choiceRequest, "AskForChoices")

    local compact = { { "attack", "Cancel" }, { "attack", "draw", "Cancel" },
      { 1, 1 }, true, "ziqiao__skill_jin010_1", "", false, true }
    expectPresentation("AskForChoices", compact, "ZiqiaoSingleChoice")

    local multiple = { compact[1], compact[2], { 1, 2 }, true, "test", "", false, false }
    expectPresentation("AskForChoices", multiple, "AskForChoices")

    local many = { "1", "2", "3", "4", "5", "6", "7" }
    local optionRequest = { many, many, { 1, 1 }, true, "test", "", true }
    expectPresentation("AskForOptions", optionRequest, "AskForOptions")
  end)
end

function Testziqiao_adaptation:testVirtualCardWithExplicitConditionsIsAnAdaptationCard()
  local data = use({ { condition = "zhuzhan", effect = "execute_both" } })
  lu.assertTrue(data.card:isVirtual())
  lu.assertTrue(A.isAdaptationCard(data.card, data))
  lu.assertFalse(A.isAdaptationCard(Fk:cloneCard("ziqiao_test__blank_basic")))
end

function Testziqiao_adaptation:testRichIncludesTiesAndCanquRequiresExactlyOneHp()
  local data = use({})
  lu.assertTrue(A.snapshot(FkTest.room, data).fujia)
  data.from.hp = 1
  lu.assertTrue(A.snapshot(FkTest.room, data).canqu)
  data.from.hp = 2
  lu.assertFalse(A.snapshot(FkTest.room, data).canqu)
end

function Testziqiao_adaptation:testGujunRequiresKnownKingdomAndNoOtherLivingMember()
  local data = use({})
  lu.assertFalse(A.snapshot(FkTest.room, data).gujun)
  data.from.kingdom = "han"
  lu.assertTrue(A.snapshot(FkTest.room, data).gujun)
  FkTest.room.players[3].kingdom = "han"
  lu.assertFalse(A.snapshot(FkTest.room, data).gujun)
end

function Testziqiao_adaptation:testIndependentWildsUsePublicSeatIdentity()
  local room = FkTest.room
  local first, second = room.players[1], room.players[2]
  FkTest.runInRoom(function()
    skill_test.installBlankGenerals(room, { "wei", "wei", "shu", "shu", "wu", "wu", "qun", "qun" })
    for _, player in ipairs({ first, second }) do
      player.kingdom = "wild"
      player.role = "wild"
      player.role_shown = false
    end
    lu.assertTrue(H.compareKingdomWith(first, second, true))
    lu.assertFalse(H.compareKingdomWith(first, second))
    lu.assertEquals(H.getKingdomPlayersNum(room)[H.getKingdom(first)], 1)
    lu.assertTrue(A.conditionSatisfied(room, first, "gujun"))

    first.role, second.role = "heg_qin", "heg_qin"
    lu.assertTrue(H.compareKingdomWith(first, second, true), "未公开身份不能合并两名野心家")
    client_room.run(room, function(clients, client)
      clients[1].role, clients[2].role = "hidden", "hidden"
      lu.assertTrue(H.compareKingdomWith(clients[1], clients[2], true))
      lu.assertTrue(A.conditionSatisfied(client, clients[1], "gujun"))
    end)
    first.role_shown, second.role_shown = true, true
    lu.assertTrue(H.compareKingdomWith(first, second))
    lu.assertEquals(H.getSameKingdomPlayersNum(room, first), 2)
    lu.assertFalse(A.conditionSatisfied(room, first, "gujun"))
  end)
end

function Testziqiao_adaptation:testSatisfiedNonTargetEffectsAreForcedAndIndependent()
  local data = use({ {condition="fujia",effect="damage"}, {condition="canqu",effect="damage"} })
  data.from.hp = 1
  FkTest.runInRoom(function() A.prepare(FkTest.room, data); A.resolve(FkTest.room, data) end)
  lu.assertEquals(data.additionalDamage, 2)
  lu.assertEquals(A.getResult(data).triggered_count, 2)
end

function Testziqiao_adaptation:testSingleIgnoreCannotEnableTwoFailedConditions()
  local data = use({ {id="one",condition="canqu",effect="damage"}, {id="two",condition="kongchao",effect="damage"} })
  A.grantIgnore(data, "test_source", "one")
  FkTest.runInRoom(function() A.prepare(FkTest.room, data); A.resolve(FkTest.room, data) end)
  lu.assertEquals(data.additionalDamage, 1)
  lu.assertEquals(A.getResult(data).triggered_count, 1)
end

function Testziqiao_adaptation:testTwoIgnoreSourcesCanEnableTwoEntries()
  local data = use({ {id="one",condition="canqu",effect="damage"}, {id="two",condition="kongchao",effect="damage"} })
  A.grantIgnore(data, "first_source", "one")
  A.grantIgnore(data, "second_source", "two")
  FkTest.runInRoom(function() A.prepare(FkTest.room, data); A.resolve(FkTest.room, data) end)
  lu.assertEquals(data.additionalDamage, 2)
end

function Testziqiao_adaptation:testUnspecifiedIgnoreMakesExactlyOneSelection()
  local room = FkTest.room
  local data = use({ {condition="canqu",effect="damage"}, {condition="kongchao",effect="damage"} })
  A.grantIgnore(data, "test_source")
  local asked = 0
  local original = room.askToChoice
  room.askToChoice = function(self, player, params)
    asked = asked + 1
    lu.assertEquals(#params.choices, 2)
    lu.assertStrContains(params.choices[1], "ziqiao_condition_")
    lu.assertStrContains(params.choices[1], "ziqiao_adaptation_")
    lu.assertFalse(params.cancelable)
    return params.choices[2]
  end
  FkTest.runInRoom(function() A.prepare(room, data); A.resolve(room, data) end)
  room.askToChoice = original
  lu.assertEquals(asked, 1)
  lu.assertEquals(data.additionalDamage, 1)
  lu.assertFalse(A.getResult(data).entries[1].triggered)
  lu.assertTrue(A.getResult(data).entries[2].triggered)
end

function Testziqiao_adaptation:testIgnoresDoNotLeakToAnotherUseOfTheSameCard()
  local room = FkTest.room
  local first = use({ {condition="canqu",effect="damage"} })
  A.grantIgnore(first, "only_this_use")
  local second = UseCardData:new { from = first.from, tos = first.tos, card = first.card, extra_data = {} }
  FkTest.runInRoom(function()
    A.prepare(room, first); A.resolve(room, first)
    A.prepare(room, second); A.resolve(room, second)
  end)
  lu.assertEquals(first.additionalDamage, 1)
  lu.assertNil(second.additionalDamage)
  lu.assertFalse(A.getResult(second).triggered)
end

function Testziqiao_adaptation:testDeclinedTargetChangeIsNotTriggered()
  local room = FkTest.room
  local data = use({ {condition="fujia",effect="remove_target"} })
  local events = 0
  local skel = fk.CreateSkill { name = "#ziqiao_test_adaptation_observer" }
  skel:addEffect(A.Triggered, {
    global = true, can_refresh = function(self, event, target, player) return target == player end,
    on_refresh = function() events = events + 1 end,
  })
  local original = room.askToChoosePlayers
  room.askToChoosePlayers = function() return {} end
  FkTest.runInRoom(function() room:addSkill(skel:createSkill()); A.prepare(room, data); A.resolve(room, data) end)
  room.askToChoosePlayers = original
  lu.assertFalse(A.getResult(data).triggered)
  lu.assertEquals(events, 0)
  lu.assertEquals(#data.tos, 1)
end

function Testziqiao_adaptation:testAcceptedTargetChangeTriggersExactlyOnce()
  local room = FkTest.room
  local data = use({ {condition="fujia",effect="remove_target"} })
  local events = 0
  local skel = fk.CreateSkill { name = "#ziqiao_test_adaptation_accepted_observer" }
  skel:addEffect(A.Triggered, {
    global = true, can_refresh = function(self, event, target, player) return target == player end,
    on_refresh = function() events = events + 1 end,
  })
  local target = data.tos[1]
  local asked = 0
  skill_test.withSkillRequests(room, "choose_players_skill", {
    askToUseActiveSkill = function(self, player, params, original)
      lu.assertEquals(params.extra_data.skillName, "#ziqiao_adaptation_rule")
      asked = asked + 1
      local reply = client_room.confirmSelection(room, player, params, {}, { target }, function(handler)
        lu.assertEquals(handler.selected_targets, { target.id })
        lu.assertTrue(handler:feasible())
      end)
      FkTest.setNextReplies(player, { reply })
      return original(self, player, params)
    end,
  }, function()
    FkTest.runInRoom(function()
      room:addSkill(skel:createSkill())
      A.prepare(room, data); A.resolve(room, data); A.resolve(room, data)
    end)
  end)
  lu.assertEquals(asked, 1)
  lu.assertEquals(A.getResult(data).triggered_count, 1)
  lu.assertEquals(events, 1)
  lu.assertEquals(#data.tos, 0)
end

function Testziqiao_adaptation:testSequentialConditionsSeeThePreviousDraw()
  local room = FkTest.room
  local data = use({ {condition="kongchao",effect="draw"}, {condition="kongchao",effect="damage"} })
  FkTest.runInRoom(function()
    room:throwCard(data.from:getCardIds("h"), "test", data.from, data.from)
    A.prepare(room, data); A.resolve(room, data)
  end)
  lu.assertEquals(data.from:getHandcardNum(), 1)
  lu.assertNil(data.additionalDamage)
  lu.assertEquals(A.getResult(data).triggered_count, 1)
  lu.assertEquals(A.getResult(data).condition_timing, "sequential")
end

function Testziqiao_adaptation:testSnapshotPolicyCanStillBeEnabledForFutureRules()
  local Config = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.config"
  local room = FkTest.room
  local data = use({ {condition="kongchao",effect="draw"}, {condition="kongchao",effect="damage"} })
  local previous = Config.adaptation_condition_timing
  Config.adaptation_condition_timing = "snapshot"
  FkTest.runInRoom(function()
    room:throwCard(data.from:getCardIds("h"), "test", data.from, data.from)
    A.prepare(room, data)
  end)
  Config.adaptation_condition_timing = previous
  -- The policy is fixed for this use even if configuration changes before resolution.
  FkTest.runInRoom(function() A.resolve(room, data) end)
  lu.assertEquals(data.additionalDamage, 1)
  lu.assertEquals(A.getResult(data).triggered_count, 2)
  lu.assertEquals(A.getResult(data).condition_timing, "snapshot")
end

function Testziqiao_adaptation:testIgnoreCanCoverAConditionThatOnlyFailsAfterAnEarlierEffect()
  local room = FkTest.room
  local data = use({ {condition="kongchao",effect="draw"}, {condition="kongchao",effect="damage"} })
  A.grantIgnore(data, "late_failure")
  FkTest.runInRoom(function()
    room:throwCard(data.from:getCardIds("h"), "test", data.from, data.from)
    A.prepare(room, data); A.resolve(room, data)
  end)
  lu.assertEquals(data.additionalDamage, 1)
  lu.assertEquals(A.getResult(data).entries[2].ignored_by, "late_failure")
end

function Testziqiao_adaptation:testLaterConditionCanBecomeSatisfiedAfterAnEarlierEffect()
  local room = FkTest.room
  local data = use({ {condition="canqu",effect="draw"}, {condition="fujia",effect="damage"} })
  data.from.hp = 1
  FkTest.runInRoom(function()
    local id = assert(table.find(room.draw_pile, function(id) return Fk:getCardById(id).type == Card.TypeBasic end))
    room:obtainCard(room.players[3], id, true, fk.ReasonJustMove, room.players[3], "test")
    lu.assertFalse(A.snapshot(room, data).fujia)
    A.prepare(room, data); A.resolve(room, data)
  end)
  lu.assertEquals(data.additionalDamage, 1)
  lu.assertEquals(A.getResult(data).triggered_count, 2)
end

function Testziqiao_adaptation:testReentrantListenersCannotResolveTheNextEntryTooEarly()
  local room = FkTest.room
  local data = use({ {id="first",condition="canqu",effect="damage"}, {id="second",condition="canqu",effect="damage"} })
  data.from.hp = 1
  local skel = fk.CreateSkill { name = "#ziqiao_test_adaptation_reentrant_observer" }
  skel:addEffect(A.Triggered, {
    global = true, can_refresh = function(self, event, target, player, result)
      return target == player and result.entry.id == "first"
    end,
    on_refresh = function(self, event, target, player, result)
      A.resolve(room, result.use)
      player.hp = 2
    end,
  })
  FkTest.runInRoom(function()
    room:addSkill(skel:createSkill())
    A.prepare(room, data); A.resolve(room, data)
  end)
  lu.assertEquals(data.additionalDamage, 1)
  lu.assertFalse(A.getResult(data).entries[2].satisfied)
end

local function giveType(room, player, cardType)
  local id = assert(table.find(room.draw_pile, function(id) return Fk:getCardById(id).type == cardType end))
  room:obtainCard(player, id, true, fk.ReasonJustMove, player, "test")
  return id
end

function Testziqiao_adaptation:testSupportAsksSimultaneouslyAndOnlyOneHelperDiscards()
  local room = FkTest.room
  local data = use({ {condition="zhuzhan",effect="execute_both"} })
  local first, second = room.players[3], room.players[4]
  local a, b
  FkTest.runInRoom(function()
    a = giveType(room, first, Card.TypeBasic)
    b = giveType(room, second, Card.TypeBasic)
    FkTest.setNextReplies(first, { FkTest.ReplyDiscard({a}) })
    FkTest.setNextReplies(second, { FkTest.ReplyDiscard({b}) })
    A.prepare(room, data); A.resolve(room, data)
  end)
  local request = room.last_request
  lu.assertEquals(request.n, 1)
  lu.assertEquals(#request.winners, 1)
  lu.assertFalse(table.contains(request.players, data.from))
  lu.assertFalse(table.contains(request.players, data.tos[1]))
  local discarded = (not table.contains(first:getCardIds("h"), a) and 1 or 0)
    + (not table.contains(second:getCardIds("h"), b) and 1 or 0)
  lu.assertEquals(discarded, 1)
  lu.assertTrue(A.hasEffect(data, "execute_both"))
  lu.assertNil(data.additionalEffect) -- Both options does not mean repeat the card.
end

function Testziqiao_adaptation:testInvalidSupportReplyCannotWinTheRace()
  local room = FkTest.room
  local data = use({ {condition="zhuzhan",effect="damage"} })
  local helper, invalid = room.players[3], room.players[8]
  local id, wrongCard
  FkTest.runInRoom(function()
    id = giveType(room, helper, Card.TypeBasic)
    room:moveCardTo(invalid:getCardIds("h"), Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
    wrongCard = giveType(room, invalid, Card.TypeTrick)
    FkTest.setNextReplies(helper, { FkTest.ReplyDiscard({id}) })
    FkTest.setNextReplies(invalid, { FkTest.ReplyDiscard({wrongCard}) })
    A.prepare(room, data); A.resolve(room, data)
  end)
  lu.assertTrue(table.contains(room.last_request.players, invalid))
  lu.assertTrue(table.contains(invalid:getCardIds("h"), wrongCard))
  lu.assertEquals(room.last_request.winners[1].id, helper.id)
  lu.assertEquals(data.additionalDamage, 1)
end

function Testziqiao_adaptation:testNoSupportMeansNoEffect()
  local data = use({ {condition="zhuzhan",effect="damage"} })
  FkTest.runInRoom(function() A.prepare(FkTest.room, data); A.resolve(FkTest.room, data) end)
  lu.assertNil(data.additionalDamage)
  lu.assertFalse(A.getResult(data).triggered)
end

function Testziqiao_adaptation:testOnlyThePaidSupportEntryExcludesItsHelper()
  local room = FkTest.room
  local player, target, helper, other = room.players[1], room.players[2], room.players[8], room.players[3]
  FkTest.runInRoom(function() skill_test.installBlankGenerals(room, "jin") end)
  for _, example in ipairs({
    { name = "ziqiao__slash", cost = "ziqiao__jink", requests = {} },
    { name = "ziqiao__fire_attack", cost = "ziqiao__duel", requests = { false } },
    { name = "ziqiao__fire_attack", cost = "ziqiao__duel", requests = { false, true }, independent = true },
  }) do
    local data, cost
    FkTest.runInRoom(function()
      for _, who in ipairs(room.players) do
        room:moveCardTo(who:getCardIds("h"), Card.DiscardPile, nil, fk.ReasonJustMove, "test", nil, false)
      end
      local card = Fk:cloneCard(example.name)
      local entries = { { condition = "zhuzhan", effect = "add_target" } }
      if example.independent then table.insert(entries, { condition = "fujia", effect = "add_target" }) end
      A.setCardEntries(card, entries)
      data = UseCardData:new { from = player, tos = { target }, card = card, extra_data = {} }
      cost = room:printCard(example.cost, Card.Spade, 7)
      room:obtainCard(helper, cost, false, fk.ReasonJustMove)
      if example.name == "ziqiao__fire_attack" then
        for _, who in ipairs({ player, helper, other }) do
          room:obtainCard(who, room:printCard("ziqiao__jink", Card.Heart, 9), false, fk.ReasonJustMove)
        end
      end
    end)
    local requests = {}
    FkTest.setNextReplies(helper, { FkTest.ReplyDiscard({ cost.id }) })
    skill_test.withSkillRequests(room, "#ziqiao_adaptation_rule", {
      askToChoosePlayers = function(self, who, params)
        table.insert(requests, table.contains(params.targets, helper))
        return { helper }
      end,
    }, function()
      FkTest.runInRoom(function() A.prepare(room, data); A.resolve(room, data) end)
    end)
    local result = A.getResult(data)
    lu.assertEquals(requests, example.requests)
    lu.assertEquals(result.entries[1].support.player, helper.id)
    lu.assertFalse(result.entries[1].triggered)
    lu.assertEquals(table.contains(data.tos, helper), example.independent == true)
  end
end

function Testziqiao_adaptation:testEachSupportEntryRequiresItsOwnDiscard()
  local room = FkTest.room
  local data = use({ {condition="zhuzhan",effect="damage"}, {condition="zhuzhan",effect="damage"} })
  local helper = room.players[3]
  local a, b
  FkTest.runInRoom(function()
    a = giveType(room, helper, Card.TypeBasic)
    b = giveType(room, helper, Card.TypeBasic)
    FkTest.setNextReplies(helper, { FkTest.ReplyDiscard({a}), FkTest.ReplyDiscard({b}) })
    A.prepare(room, data); A.resolve(room, data)
  end)
  lu.assertEquals(data.additionalDamage, 2)
  lu.assertFalse(table.contains(helper:getCardIds("h"), a))
  lu.assertFalse(table.contains(helper:getCardIds("h"), b))
end

function Testziqiao_adaptation:testIgnoringSupportDoesNotAskOrChargeAHelper()
  local room = FkTest.room
  local data = use({ {id="support",condition="zhuzhan",effect="damage"} })
  A.grantIgnore(data, "test_source", "support")
  local previousRequest = room.last_request
  FkTest.runInRoom(function() A.prepare(room, data); A.resolve(room, data) end)
  lu.assertTrue(room.last_request == previousRequest)
  lu.assertEquals(data.additionalDamage, 1)
end

function Testziqiao_adaptation:testDecliningTargetDoesNotSuppressAnotherMandatoryEntry()
  local room = FkTest.room
  local data = use({ {condition="fujia",effect="remove_target"}, {condition="fujia",effect="damage"} })
  local original = room.askToChoosePlayers
  room.askToChoosePlayers = function() return {} end
  FkTest.runInRoom(function() A.prepare(room, data); A.resolve(room, data) end)
  room.askToChoosePlayers = original
  lu.assertEquals(data.additionalDamage, 1)
  lu.assertEquals(A.getResult(data).triggered_count, 1)
end

function Testziqiao_adaptation:testAConditionOnMaterialDoesNotImplicitlyTransferToAViewAsCard()
  local room = FkTest.room
  local material, virtual
  FkTest.runInRoom(function()
    material = room:printCard("ziqiao_test__blank_basic", Card.Heart, 5)
    A.setCardEntries(material, {{condition="fujia",effect="damage"}})
    virtual = Fk:cloneCard("ziqiao_test__blank_basic")
    virtual:addSubcard(material.id)
  end)
  lu.assertTrue(A.isAdaptationCard(material))
  lu.assertFalse(A.isAdaptationCard(virtual))
end

function Testziqiao_adaptation:testUseOnlyEntriesAreRecognizedWithoutChangingTheCard()
  local data = use({})
  A.addEntry(data, {condition="fujia",effect="damage"})
  lu.assertTrue(A.isAdaptationCard(data.card, data))
  lu.assertFalse(A.isAdaptationCard(data.card))
  FkTest.runInRoom(function() A.prepare(FkTest.room, data); A.resolve(FkTest.room, data) end)
  lu.assertEquals(data.additionalDamage, 1)
end

function Testziqiao_adaptation:testActualCardUseDetectsLastHandcardAfterItLeavesHand()
  local room = FkTest.room
  local data = use({ {condition="kongchao",effect="draw"} })
  FkTest.runInRoom(function()
    local ids = data.from:getCardIds("h")
    local material = table.remove(ids, 1)
    room:throwCard(ids, "test", data.from, data.from)
    data.card:addSubcard(material)
    room:useCard(data)
  end)
  lu.assertEquals(A.getResult(data).triggered_count, 1)
  lu.assertEquals(data.from:getHandcardNum(), 1)
end

function Testziqiao_adaptation:testRespondingWithoutUsingDoesNotTriggerAdaptation()
  local room = FkTest.room
  local data = use({ {condition="fujia",effect="draw"} })
  local count = data.from:getHandcardNum()
  FkTest.runInRoom(function() room:responseCard({ from = data.from, card = data.card }) end)
  lu.assertEquals(data.from:getHandcardNum(), count)
  lu.assertNil(A.getResult(data))
end

return { name = "ziqiao_adaptation" }
