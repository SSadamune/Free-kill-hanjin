local support = __dofile("../../../tests/support/hegemony.lua")
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"

Testadaptation_display = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local function room() return FkTest.room end

local function adaptationArg(condition, effect)
  return Fk:translate("ziqiao_condition_" .. condition)
    .. "→" .. Fk:translate("ziqiao_adaptation_" .. effect)
end

local function mountedDisplay()
  for _, list in pairs(room().status_skills) do
    for _, skill in ipairs(list) do
      if skill.skeleton and skill.skeleton.name == "#ziqiao_adaptation_display" then
        return skill
      end
    end
  end
  error("Mounted adaptation display skill not found")
end

local function bySlot(current, slot)
  return table.find(Fk.cards, function(card)
    return (card.extra_data or {}).ziqiao_slot == slot
      and current:getCardArea(card.id) ~= Card.Unknown
  end)
end

local function use(entries)
  local current = room()
  local card = Fk:cloneCard("ziqiao_test__blank_basic")
  if entries then A.setCardEntries(card, entries) end
  return UseCardData:new {
    from = current.players[1], tos = { current.players[2] }, card = card, extra_data = {},
  }
end

local function captureSpecific(fn)
  local current = room()
  local logs = {}
  local original = current.sendLog
  current.sendLog = function(self, log) table.insert(logs, log) end
  local ok, err = pcall(fn)
  current.sendLog = original
  assert(ok, err)
  return table.filter(logs, function(log) return log.type:startsWith("#InvokeSkillZiqiaoAdaptation") end), logs
end

local function clearHands(current, player)
  for _, other in ipairs(current.players) do
    if other == player then
      local ids = other:getCardIds("h")
      if #ids > 0 then current:throwCard(ids, "test", other, other) end
    elseif #other:getCardIds("h") > 0 then
      current:throwCard(other:getCardIds("h"), "test", other, other)
    end
  end
end

local function giveType(current, player, cardType)
  local id = assert(table.find(current.draw_pile, function(id) return Fk:getCardById(id).type == cardType end))
  current:obtainCard(player, id, true, fk.ReasonJustMove, player, "test")
  return id
end

function Testadaptation_display:testPhysicalCardsExposeTheirOwnSlotMarks()
  local current = room()
  local canqu = assert(bySlot(current, "standard1/S/10"))
  local gujun = assert(bySlot(current, "shibei/S/4"))
  lu.assertEquals(canqu.name, "ziqiao__slash")
  lu.assertEquals(gujun.name, "ziqiao__slash")
  -- Move both same-name cards into a hand; the hand move is what publishes the
  -- marks to their owner (draw-pile cards are intentionally not stamped).
  local canquMark, gujunMark, secondMark, canquKey, canquSeen, gujunCanqu, gujunSeen
  FkTest.runInRoom(function()
    current:obtainCard(current.players[1], canqu.id, true, fk.ReasonJustMove, current.players[1], "test")
    current:obtainCard(current.players[1], gujun.id, true, fk.ReasonJustMove, current.players[1], "test")
    canquKey = A.markKey(1, "canqu")
    canquMark = canqu:getMark(canquKey)
    gujunMark = gujun:getMark(A.markKey(1, "gujun"))
    secondMark = canqu:getMark(A.markKey(2, "canqu"))
    canquSeen = canqu:getMark(canquKey) ~= 0
    gujunCanqu = gujun:getMark(A.markKey(1, "canqu"))
    gujunSeen = gujun:getMark(A.markKey(1, "gujun")) ~= 0
  end)

  lu.assertEquals(canquMark, { "·", "ziqiao_adaptation_add_target" })
  lu.assertEquals(gujunMark, { "·", "ziqiao_adaptation_add_target" })
  -- Same card name at different physical positions must not share entries:
  -- the condition lives in the mark key, not in the value.
  lu.assertTrue(canquSeen)
  lu.assertEquals(gujunCanqu, 0)
  lu.assertTrue(gujunSeen)
  lu.assertEquals(secondMark, 0)

  -- These are the raw values the client receives and translates into a row.
  lu.assertEquals(Fk:translate(canquKey), "残躯")
  lu.assertEquals(Fk:translate(canquMark[1]), "·")
  lu.assertEquals(Fk:translate(canquMark[2]), "目标+1")
  -- Mirrors LtkLuaUtil.setMark's Array branch and CardItem's `${name} ${value}`.
  local row = table.concat({
    Fk:translate(canquKey), Fk:translate(canquMark[1]), Fk:translate(canquMark[2]),
  }, " ")
  lu.assertEquals(row, "残躯 · 目标+1")
  lu.assertNil(row:find("应变", 1, true))
  lu.assertNil(row:find(":", 1, true))
  for condition, label in pairs({
    fujia = "富甲", canqu = "残躯", zhuzhan = "助战", kongchao = "空巢", gujun = "孤军",
  }) do
    lu.assertEquals(Fk:translate(A.markKey(1, condition)), label)
  end
  local roundtrip = cbor.decode(cbor.encode(canquMark))
  lu.assertEquals(roundtrip, canquMark)
end

function Testadaptation_display:testMultipleEntriesAndVirtualCardsUseExplicitMetadata()
  local current = room()
  local card
  FkTest.runInRoom(function()
    card = current:printCard("ziqiao_test__blank_basic", Card.Heart, 5)
    A.setCardEntries(card, {
      { condition = "gujun", effect = "ignore_times" },
      { condition = "kongchao", effect = "draw" },
    })
    A.stampCard(current, card)
  end)
  lu.assertEquals(card:getMark(A.markKey(1, "gujun")),
    { "·", "ziqiao_adaptation_ignore_times" })
  lu.assertEquals(card:getMark(A.markKey(2, "kongchao")),
    { "·", "ziqiao_adaptation_draw" })

  local tips = assert(A.cardTips(card))
  lu.assertEquals(#tips, 2)
  lu.assertEquals(tips[1], { content = "孤军·无视次数", type = "normal" })
  lu.assertEquals(tips[2], { content = "空巢·摸一张牌", type = "normal" })

  local virtual = Fk:cloneCard("ziqiao__slash")
  lu.assertNil(A.cardTips(virtual))
  A.setCardEntries(virtual, { { condition = "fujia", effect = "damage" } })
  lu.assertEquals(A.cardTips(virtual)[1].content, "富甲·伤害+1")

  local material = Fk:cloneCard("ziqiao__slash")
  material:addSubcard(card.id)
  lu.assertNil(A.cardTips(material))
end

function Testadaptation_display:testStampSyncClearsReducedAndLostMarks()
  local current = room()
  local card
  local initialStamped, initialSecond
  FkTest.runInRoom(function()
    card = current:printCard("ziqiao_test__blank_basic", Card.Heart, 4)
    A.setCardEntries(card, {
      { condition = "gujun", effect = "ignore_times" },
      { condition = "kongchao", effect = "draw" },
    })
    A.stampCard(current, card)
    initialStamped = A.cardStamped(card)
    initialSecond = card:getMark(A.markKey(2, "kongchao"))
  end)
  lu.assertTrue(initialStamped)
  lu.assertNotEquals(initialSecond, 0)

  -- Two entries reduced to one: the old second mark must not survive.
  local reducedStamped
  FkTest.runInRoom(function()
    A.setCardEntries(card, { { condition = "gujun", effect = "ignore_times" } })
    reducedStamped = A.cardStamped(card)
  end)
  lu.assertFalse(reducedStamped)
  local afterFirst, afterSecond, afterStamped
  FkTest.runInRoom(function()
    A.stampMoved(current, { { toArea = Player.Hand, to = current.players[1],
      moveInfo = { { cardId = card.id } } } })
    afterFirst = card:getMark(A.markKey(1, "gujun"))
    afterSecond = card:getMark(A.markKey(2, "kongchao"))
    afterStamped = A.cardStamped(card)
  end)
  lu.assertEquals(afterSecond, 0)
  lu.assertEquals(afterFirst, { "·", "ziqiao_adaptation_ignore_times" })
  lu.assertTrue(afterStamped)

  -- Entries removed entirely: old marks must be cleared rather than skipped.
  local hasMarksAfterClear, clearedStamped
  FkTest.runInRoom(function()
    A.setCardEntries(card, {})
    A.stampMoved(current, { { toArea = Player.Hand, to = current.players[1],
      moveInfo = { { cardId = card.id } } } })
    hasMarksAfterClear = A.hasDisplayMarks(card)
    clearedStamped = A.cardStamped(card)
  end)
  lu.assertFalse(hasMarksAfterClear)
  lu.assertTrue(clearedStamped)

  -- Moving a card with neither adaptation data nor old marks must broadcast nothing.
  local broadcasts = 0
  local original = current.doBroadcastNotify
  FkTest.runInRoom(function()
    local plain = current:printCard("ziqiao_test__blank_basic", Card.Heart, 3)
    current.doBroadcastNotify = function(self, command, data, players)
      if command == "SetCardMark" then broadcasts = broadcasts + 1 end
      return original(self, command, data, players)
    end
    A.stampMoved(current, { { toArea = Player.Hand, to = current.players[1],
      moveInfo = { { cardId = plain.id } } } })
    current.doBroadcastNotify = original
  end)
  lu.assertEquals(broadcasts, 0)
end

function Testadaptation_display:testDrawPileCardsAreNotStampedAndHandAudienceIsOwnerOnly()
  local current = room()
  local card
  for _, candidate in ipairs(Fk.cards) do
    if (candidate.extra_data or {}).ziqiao_slot and A.isAdaptationCard(candidate)
      and current:getCardArea(candidate.id) == Card.DrawPile then
      card = candidate
      break
    end
  end
  lu.assertNotNil(card)
  -- GamePrepared must not publish marks for face-down draw-pile cards.
  local unmarked
  FkTest.runInRoom(function() unmarked = A.hasDisplayMarks(card) end)
  lu.assertFalse(unmarked)

  local recipients, hasMarks
  local original = current.doBroadcastNotify
  FkTest.runInRoom(function()
    current.doBroadcastNotify = function(self, command, data, players)
      if command == "SetCardMark" then recipients = players end
      return original(self, command, data, players)
    end
    A.stampMoved(current, { { toArea = Player.Hand, to = current.players[1],
      moveInfo = { { cardId = card.id } } } })
    current.doBroadcastNotify = original
    hasMarks = A.hasDisplayMarks(card)
  end)
  lu.assertNotNil(recipients)
  lu.assertEquals(#recipients, 1)
  lu.assertEquals(recipients[1].id, current.players[1].id)
  lu.assertTrue(hasMarks)
end

function Testadaptation_display:testInitialHandHookStampsOnlyTheOwner()
  local current = room()
  local player = current.players[1]
  local card
  for _, candidate in ipairs(Fk.cards) do
    if (candidate.extra_data or {}).ziqiao_slot and A.isAdaptationCard(candidate)
      and current:getCardArea(candidate.id) == Card.DrawPile then
      card = candidate
      break
    end
  end
  lu.assertNotNil(card)
  local recipients, hasMarks
  local original = current.doBroadcastNotify
  FkTest.runInRoom(function()
    current.doBroadcastNotify = function(self, command, data, players)
      if command == "SetCardMark" then recipients = players end
      return original(self, command, data, players)
    end
    current.logic:trigger(fk.AfterDrawInitialCards, player,
      DrawInitialData:new { cards = { card.id } })
    current.doBroadcastNotify = original
    hasMarks = A.hasDisplayMarks(card)
  end)
  lu.assertNotNil(recipients)
  lu.assertEquals(#recipients, 1)
  lu.assertEquals(recipients[1].id, player.id)
  lu.assertTrue(hasMarks)
end

function Testadaptation_display:testPublicMoveNotifiesAllPlayers()
  local current = room()
  local player = current.players[1]
  local card
  FkTest.runInRoom(function()
    card = current:printCard("ziqiao_test__blank_basic", Card.Heart, 6)
    A.setCardEntries(card, { { condition = "gujun", effect = "damage" } })
  end)
  local seen, broadcastToAll, hasMarks
  local original = current.doBroadcastNotify
  FkTest.runInRoom(function()
    current.doBroadcastNotify = function(self, command, data, players)
      if command == "SetCardMark" then
        seen = true
        broadcastToAll = players == nil
      end
      return original(self, command, data, players)
    end
    A.stampMoved(current, { { toArea = Card.Processing, to = player,
      moveInfo = { { cardId = card.id } } } })
    current.doBroadcastNotify = original
    hasMarks = A.hasDisplayMarks(card)
  end)
  lu.assertTrue(seen)
  lu.assertTrue(broadcastToAll)
  lu.assertTrue(hasMarks)
end

function Testadaptation_display:testMountedCardTipUsesTheCurrentViewAsResult()
  local current = room()
  local display = mountedDisplay()
  local material = assert(bySlot(current, "standard1/S/10"))
  local materialTips = assert(A.cardTips(material))
  lu.assertEquals(materialTips[1].content, "残躯·目标+1")

  local virtual = Fk:cloneCard("ziqiao_test__blank_basic")
  A.setCardEntries(virtual, { { condition = "gujun", effect = "damage" } })
  local resultTips = display:getCardTip(current.players[1], material.id,
    { material.id }, {}, virtual, true, {})
  lu.assertEquals(#resultTips, 1)
  lu.assertEquals(resultTips[1].content, "孤军·伤害+1")

  -- The result card is authoritative even when it has no adaptation entry:
  -- the material's entries must not leak onto it.
  local bare = Fk:cloneCard("ziqiao_test__blank_basic")
  lu.assertNil(display:getCardTip(current.players[1], material.id,
    { material.id }, {}, bare, true, {}))

  -- With no result card, an ordinary physical card keeps its own tips.
  local ownTips = display:getCardTip(current.players[1], material.id, {}, {}, nil, true, {})
  lu.assertEquals(#ownTips, 1)
  lu.assertEquals(ownTips[1].content, "残躯·目标+1")
end

function Testadaptation_display:testRealClientCardTipPathUsesTheResultCard()
  local current = room()
  local material = assert(bySlot(current, "standard1/S/10"))
  local virtual = Fk:cloneCard("ziqiao_test__blank_basic")
  A.setCardEntries(virtual, { { condition = "gujun", effect = "damage" } })
  local bare = Fk:cloneCard("ziqiao_test__blank_basic")
  local ClientUtil = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
  local handlerClass = ClientInstance.request_handlers["AskForUseActiveSkill"]
  local oldHandler = ClientInstance.current_request_handler

  local function request(selectedCard, selected)
    local handler = {
      pendings = selected or {}, selected_targets = {}, selected_card = selectedCard,
      skill_name = nil, extra_data = {},
      scene = { items = { CardItem = { [material.id] = { enabled = true } } } },
    }
    function handler:isInstanceOf(class) return class == handlerClass end
    ClientInstance.current_request_handler = handler
    local ok, tips = pcall(function() return ClientUtil:getCardTip(material.id) end)
    ClientInstance.current_request_handler = oldHandler
    assert(ok, tips)
    return tips
  end

  local virtualTips = request(virtual, { material.id })
  lu.assertEquals(#table.filter(virtualTips, function(tip) return tip.content == "孤军·伤害+1" end), 1)

  local bareTips = request(bare, { material.id })
  lu.assertEquals(#table.filter(bareTips, function(tip) return tip.content == "残躯·目标+1" end), 0)

  local physicalTips = request(material, { material.id })
  lu.assertEquals(#table.filter(physicalTips, function(tip) return tip.content == "残躯·目标+1" end), 1)
end

function Testadaptation_display:testRealClientCardTipOnlyShowsForSelectedCard()
  local current = room()
  local selectedCard = assert(bySlot(current, "standard1/S/10"))
  local otherCard = assert(bySlot(current, "shibei/S/4"))
  local thirdCard = assert(table.find(current.players[1]:getCardIds("h"), function(id)
    return id ~= selectedCard.id and id ~= otherCard.id
  end))
  local ClientUtil = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
  local handlerClass = ClientInstance.request_handlers["AskForUseActiveSkill"]
  local oldHandler = ClientInstance.current_request_handler
  local handler = {
    pendings = { selectedCard.id }, selected_targets = {}, selected_card = selectedCard,
    skill_name = nil, extra_data = {},
    scene = { items = { CardItem = {
      [selectedCard.id] = { enabled = true },
      [otherCard.id] = { enabled = true },
      [thirdCard] = { enabled = true },
    } } },
  }
  function handler:isInstanceOf(class) return class == handlerClass end
  ClientInstance.current_request_handler = handler
  local selectedTips = ClientUtil:getCardTip(selectedCard.id)
  local otherTips = ClientUtil:getCardTip(otherCard.id)
  local thirdTips = ClientUtil:getCardTip(thirdCard)
  handler.selected_card = nil
  handler.pendings = {}
  local clearedTips = ClientUtil:getCardTip(selectedCard.id)
  ClientInstance.current_request_handler = oldHandler

  local expected = "残躯·目标+1"
  lu.assertEquals(#table.filter(selectedTips, function(tip) return tip.content == expected end), 1)
  lu.assertEquals(#table.filter(otherTips, function(tip) return tip.content == expected end), 0)
  lu.assertEquals(#table.filter(thirdTips, function(tip) return tip.content == expected end), 0)
  lu.assertEquals(#table.filter(clearedTips, function(tip) return tip.content == expected end), 0)
end

function Testadaptation_display:testEveryConditionNamesItsOwnTrigger()
  local current = room()
  local from, helper = current.players[1], current.players[3]
  local function run(condition, prepare)
    local data = use { { condition = condition, effect = "damage" } }
    local specific
    FkTest.runInRoom(function()
      if prepare then prepare(data) end
      specific = captureSpecific(function()
        A.prepare(current, data)
        A.resolve(current, data)
      end)
    end)
    lu.assertEquals(#specific, 1, condition)
    lu.assertEquals(specific[1].arg, adaptationArg(condition, "damage"))
    return data
  end

  run("fujia", function() clearHands(current, from) end)
  run("canqu", function() from.hp = 1 end)
  run("kongchao", function()
    local ids = from:getCardIds("h")
    if #ids > 0 then current:throwCard(ids, "test", from, from) end
  end)
  run("gujun", function()
    from.kingdom = "han"
    from.role = "han"
    for index = 2, #current.players do
      current.players[index].kingdom = "shu"
      current.players[index].role = "shu"
    end
  end)
  run("zhuzhan", function()
    local id = giveType(current, helper, Card.TypeBasic)
    FkTest.setNextReplies(helper, { FkTest.ReplyDiscard({ id }) })
  end)
end

function Testadaptation_display:testVirtualJinkKeepsItsNameInTheClientLog()
  local current = room()
  local from = current.players[1]
  from.hp = 1
  local card = Fk:cloneCard("ziqiao__jink")
  A.setCardEntries(card, { { condition = "canqu", effect = "draw" } })
  local data = UseCardData:new { from = from, tos = {}, card = card, extra_data = {} }
  local logs
  FkTest.runInRoom(function()
    logs = captureSpecific(function()
      A.prepare(current, data)
      A.resolve(current, data)
    end)
  end)
  lu.assertEquals(#logs, 1)
  local rendered = ClientInstance:parseMsg(cbor.decode(cbor.encode(logs[1])))
  lu.assertStrContains(rendered, Fk:translate(card.name))
  lu.assertStrContains(rendered, adaptationArg("canqu", "draw"))
end

function Testadaptation_display:testMultipleEntriesShowInResolutionOrder()
  local current = room()
  local from = current.players[1]
  from.hp = 1
  local data = use {
    { condition = "canqu", effect = "damage" },
    { condition = "kongchao", effect = "damage" },
  }
  local specific
  FkTest.runInRoom(function()
    local ids = from:getCardIds("h")
    if #ids > 0 then current:throwCard(ids, "test", from, from) end
    specific = captureSpecific(function()
      A.prepare(current, data)
      A.resolve(current, data)
    end)
  end)
  lu.assertEquals(table.map(specific, function(log) return log.arg end), {
    adaptationArg("canqu", "damage"), adaptationArg("kongchao", "damage"),
  })
end

function Testadaptation_display:testReentrantResolutionShowsEachSuccessfulEntryOnce()
  local current = room()
  local from = current.players[1]
  from.hp = 1
  local data = use {
    { condition = "canqu", effect = "damage" },
    { condition = "canqu", effect = "damage" },
  }
  local skel = fk.CreateSkill { name = "#ziqiao_test_adaptation_display_reentrant" }
  skel:addEffect(A.Triggered, {
    global = true,
    can_refresh = function(self, event, target, player) return target == player end,
    on_refresh = function(self, event, target, player, result)
      A.resolve(current, result.use)
    end,
  })
  local specific
  FkTest.runInRoom(function()
    current:addSkill(skel:createSkill())
    specific = captureSpecific(function()
      A.prepare(current, data)
      A.resolve(current, data)
    end)
  end)
  lu.assertEquals(#specific, 2)
  lu.assertEquals(A.getResult(data).triggered_count, 2)
end

function Testadaptation_display:testFujiaNamesOnlyTheRemovedTargetInTheTriggerLog()
  local current = room()
  local from, kept, removed = current.players[1], current.players[2], current.players[3]
  local card = Fk:cloneCard("ziqiao__savage_assault")
  A.setCardEntries(card, { { condition = "fujia", effect = "remove_target" } })
  local data = UseCardData:new {
    from = from, tos = { kept, removed }, subTos = { {}, {} }, card = card, extra_data = {},
  }
  local original, specific = current.askToChoosePlayers
  FkTest.runInRoom(function()
    clearHands(current, from)
    current.askToChoosePlayers = function() return { removed } end
    specific = captureSpecific(function()
      A.prepare(current, data)
      A.resolve(current, data)
    end)
  end)
  current.askToChoosePlayers = original
  lu.assertEquals(#data.tos, 1)
  lu.assertEquals(data.tos[1].id, kept.id)
  lu.assertEquals(#specific, 1)
  lu.assertEquals(specific[1].type, "#InvokeSkillZiqiaoAdaptationRemoveTarget")
  lu.assertEquals(specific[1].arg, adaptationArg("fujia", "remove_target"))
  lu.assertEquals(specific[1].to, { removed.id })
  lu.assertStrContains(Fk:translate(specific[1].type), "%to")
end

function Testadaptation_display:testFailedOrCancelledEntriesShowNoTrigger()
  local current = room()
  local from = current.players[1]
  local declined = use { { condition = "fujia", effect = "remove_target" } }
  local original = current.askToChoosePlayers
  local specific
  FkTest.runInRoom(function()
    clearHands(current, from)
    current.askToChoosePlayers = function() return {} end
    specific = captureSpecific(function()
      A.prepare(current, declined)
      A.resolve(current, declined)
    end)
  end)
  current.askToChoosePlayers = original
  lu.assertEquals(#specific, 0)
  lu.assertFalse(A.getResult(declined).triggered)

  local impossible = use { { condition = "canqu", effect = "damage" } }
  from.hp = 4
  FkTest.runInRoom(function()
    specific = captureSpecific(function()
      A.prepare(current, impossible)
      A.resolve(current, impossible)
    end)
  end)
  lu.assertEquals(#specific, 0)
  lu.assertFalse(A.getResult(impossible).triggered)

  local unsupported = use { { condition = "zhuzhan", effect = "damage" } }
  FkTest.runInRoom(function()
    specific = captureSpecific(function()
      A.prepare(current, unsupported)
      A.resolve(current, unsupported)
    end)
  end)
  lu.assertEquals(#specific, 0)
  lu.assertFalse(A.getResult(unsupported).triggered)
end

function Testadaptation_display:testIgnoreTokenKeepsTheOriginalConditionName()
  local current = room()
  local from = current.players[1]
  from.hp = 4
  local data = use { { condition = "canqu", effect = "damage" } }
  A.grantIgnore(data, "test_source")
  local specific
  FkTest.runInRoom(function()
    specific = captureSpecific(function()
      A.prepare(current, data)
      A.resolve(current, data)
    end)
  end)
  lu.assertEquals(#specific, 1)
  lu.assertEquals(specific[1].arg, adaptationArg("canqu", "damage"))
  lu.assertEquals(A.getResult(data).entries[1].ignored_by, "test_source")
end

function Testadaptation_display:testUseOnlyAddedEntryNamesItsCondition()
  local current = room()
  local from = current.players[1]
  from.hp = 1
  local data = use(nil)
  A.addEntry(data, { condition = "canqu", effect = "damage" })
  local specific
  FkTest.runInRoom(function()
    specific = captureSpecific(function()
      A.prepare(current, data)
      A.resolve(current, data)
    end)
  end)
  lu.assertEquals(#specific, 1)
  lu.assertEquals(specific[1].arg, adaptationArg("canqu", "damage"))
  lu.assertTrue(A.getResult(data).triggered)
end

local function physical(suit, number)
  return assert(table.find(Fk.cards, function(card)
    return card.name == "ziqiao__thunder__slash" and card.suit == suit and card.number == number
  end))
end

local function give(current, player, card)
  if not table.contains(player:getCardIds("h"), card.id) then
    current:obtainCard(player, card.id, true, fk.ReasonJustMove, player, "test")
  end
  return card
end

local function realUse(kingdom)
  local current = room()
  local from, target = current.players[1], current.players[2]
  local card = physical(Card.Spade, 9)
  from.phase = Player.Play
  from.kingdom = kingdom
  from.role = kingdom
  from.hp = 4
  from.cardUsedHistory["slash"] = { 0, 0, 0, 0 }
  for index = 2, #current.players do
    current.players[index].kingdom = "wei"
    current.players[index].role = "wei"
  end
  local data = UseCardData:new { from = from, tos = { target }, card = card, extra_data = {} }
  FkTest.setNextReplies(target, { "" })
  local specific, logs
  FkTest.runInRoom(function()
    give(current, from, card)
    specific, logs = captureSpecific(function() current:useCard(data) end)
  end)
  return data, specific, logs
end

function Testadaptation_display:testRealUseShowsOneConcreteConditionAndNoGenericText()
  local data, specific, logs = realUse("han")
  lu.assertEquals(#specific, 1)
  lu.assertEquals(specific[1].arg, adaptationArg("gujun", A.getResult(data).entries[1].effect))
  lu.assertEquals(#table.filter(logs, function(log)
    return log.type:startsWith("#InvokeSkill")
  end), 1)
  lu.assertTrue(A.getResult(data).triggered)
end

function Testadaptation_display:testPreparedUseWithoutSuccessShowsNoTriggerText()
  local data, specific, logs = realUse("unknown")
  lu.assertEquals(#specific, 0)
  lu.assertEquals(#table.filter(logs, function(log)
    return log.type:startsWith("#InvokeSkill")
  end), 0)
  lu.assertFalse(A.getResult(data).triggered)
end

return { name = "adaptation_display" }
