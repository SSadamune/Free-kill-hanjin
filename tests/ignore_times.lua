local support = __dofile("../../../tests/support/hegemony.lua")
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
Testziqiao_ignore_times = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

local CARD_NAME = "ziqiao__thunder__slash"

local function physical(suit, number)
  return assert(table.find(Fk.cards, function(card)
    return card.name == CARD_NAME and card.suit == suit and card.number == number
  end), "Missing physical HanJin Thunder Slash")
end

local function setSlashHistory(player, n)
  player.cardUsedHistory["slash"] = { n, n, n, n }
end

local function prepare(player, room)
  player.phase = Player.Play
  player.kingdom = "han"
  player.role = "han"
  player.hp = 4
  setSlashHistory(player, 0)
  for index, p in ipairs(room.players) do
    if index > 1 then
      p.kingdom = "wei"
      p.role = "wei"
    end
  end
end

local function give(room, player, card)
  if not table.contains(player:getCardIds("h"), card.id) then
    room:obtainCard(player, card.id, true, fk.ReasonJustMove, player, "test")
  end
  return card
end

local function use(room, player, target, card)
  FkTest.setNextReplies(target, { "" })
  if not card:isVirtual() then return support.playCard(room, player, card, { target }) end
  local data = UseCardData:new { from = player, tos = { target }, card = card, extra_data = {} }
  room:useCard(data)
  return data
end

function Testziqiao_ignore_times:testFormalPackKeepsSevenThunderSlashPositionsWithGujunOnSpadeNineAndTen()
  local cards = table.filter(Fk.cards, function(card) return card.name == CARD_NAME end)
  lu.assertEquals(#cards, 7)
  local nine, ten = physical(Card.Spade, 9), physical(Card.Spade, 10)
  lu.assertIsTrue(nine.package == Fk.packages.ziqiao_cards)
  lu.assertIsTrue(ten.package == Fk.packages.ziqiao_cards)
  lu.assertEquals(nine.extensionName or nine.package.extensionName, "ziqiao_hanjin")
  lu.assertNotEquals(nine.id, ten.id)
  for _, card in ipairs({ nine, ten }) do
    lu.assertEquals(card.trueName, "slash")
    lu.assertEquals(card.type, Card.TypeBasic)
    lu.assertEquals(card.damage_type, fk.ThunderDamage)
    lu.assertEquals(card.skill.name, "ziqiao__thunder_slash_skill")
    lu.assertNotEquals(card.skill.name, "slash_skill")
    lu.assertNotEquals(card.skill.name, "thunder__slash_skill")
    lu.assertTrue(A.isAdaptationCard(card))
    local entries = A.getEntries(card)
    lu.assertEquals(#entries, 1)
    lu.assertEquals(entries[1].condition, "gujun")
    lu.assertEquals(entries[1].effect, "ignore_times")
  end
  -- The other printed positions share the identity and thunder resolution but
  -- do not inherit 孤军.
  for _, slot in ipairs({ { Card.Club, 5 }, { Card.Club, 6 }, { Card.Club, 7 },
    { Card.Club, 8 }, { Card.Spade, 11 } }) do
    local card = physical(slot[1], slot[2])
    lu.assertEquals(card.damage_type, fk.ThunderDamage)
    lu.assertEquals(card.skill.name, "ziqiao__thunder_slash_skill")
    lu.assertFalse(A.isAdaptationCard(card))
    lu.assertEquals(#A.getEntries(card), 0)
  end
  local specs = table.filter(Fk.packages.ziqiao_cards.card_specs, function(spec)
    return spec[1] == CARD_NAME
  end)
  lu.assertEquals(#specs, 7)
  local specKeys = {}
  for _, spec in ipairs(specs) do
    lu.assertEquals(spec[1], CARD_NAME)
    specKeys[tostring(spec[2]) .. "/" .. tostring(spec[3])] = true
  end
  for _, suit in ipairs({ Card.Spade, Card.Club }) do
    local numbers = suit == Card.Spade and { 9, 10, 11 } or { 5, 6, 7, 8 }
    for _, number in ipairs(numbers) do
      lu.assertTrue(specKeys[tostring(suit) .. "/" .. tostring(number)],
        "Missing Thunder Slash spec " .. suit .. "/" .. number)
    end
  end
  -- All seven printed cards enter this room's actual deck; none is printed on demand.
  local room = FkTest.room
  local inRoom = {}
  local function scan(ids) for _, id in ipairs(ids) do inRoom[id] = true end end
  scan(room.draw_pile)
  for _, p in ipairs(room.players) do scan(p:getCardIds("he")) end
  for _, card in ipairs(cards) do lu.assertTrue(inRoom[card.id], "Thunder Slash outside the deck") end
end

function Testziqiao_ignore_times:testSelectionAndTargetingOnlyExemptTheLimitWithoutSideEffects()
  local room = FkTest.room
  local player, adjacent, distant = room.players[1], room.players[2], room.players[4]
  local card = physical(Card.Spade, 9)
  local events = 0
  local skel = fk.CreateSkill { name = "#ziqiao_test_ignore_times_selection_observer" }
  skel:addEffect(A.Triggered, {
    global = true,
    can_refresh = function(self, event, target, player, data) return target == player end,
    on_refresh = function() events = events + 1 end,
  })
  FkTest.runInRoom(function()
    prepare(player, room)
    give(room, player, card)
    setSlashHistory(player, 1)
    room:addSkill(skel:createSkill())
    local hand = player:getHandcardNum()
    lu.assertTrue(player:canUse(card))
    lu.assertTrue(player:canUseTo(card, adjacent))
    lu.assertNotIsTrue(player:canUseTo(card, distant))
    local targets = card:getAvailableTargets(player)
    lu.assertTrue(table.contains(targets, adjacent))
    lu.assertFalse(table.contains(targets, distant))
    -- Query only. No lock, token, effect, draw, discard or success event.
    lu.assertEquals(player:getHandcardNum(), hand)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 1)
    lu.assertEquals(events, 0)
  end)
end

function Testziqiao_ignore_times:testGujunRequiresKnownKingdomAndNoLivingSameKingdomPlayer()
  local room = FkTest.room
  local player = room.players[1]
  local card = physical(Card.Spade, 9)
  FkTest.runInRoom(function()
    prepare(player, room)
    give(room, player, card)
    setSlashHistory(player, 1)
    lu.assertTrue(player:canUse(card))
    player.kingdom = "unknown"
    lu.assertNotIsTrue(player:canUse(card))
    player.kingdom = "han"
    room.players[3].kingdom = "han"
    room.players[3].role = "han"
    lu.assertNotIsTrue(player:canUse(card))
    room.players[3].kingdom = "wei"
    room.players[3].role = "wei"
    lu.assertTrue(player:canUse(card))
  end)
end

local slashNames = { "ziqiao__slash", "ziqiao__fire__slash", "ziqiao__ice__slash", CARD_NAME }
local ignoreEntry = { condition = "gujun", effect = "ignore_times" }

local function checkGrantedSlashes(previous)
  local room = FkTest.room
  local p, target, distant = room.players[1], room.players[2], room.players[4]
  local finished = false
  FkTest.runInRoom(function()
    prepare(p, room)
    room:setCurrent(p)
    for _, name in ipairs(slashNames) do
      setSlashHistory(p, previous)
      room:setPlayerProperty(target, "hp", 4)
      local card = give(room, p, room:printCard(name, Card.Heart, 6))
      local skill, extra = card:getSkill(p), {}
      if previous > 0 then lu.assertNotIsTrue(p:canUse(card, extra), name) end
      A.setCardEntries(card, { ignoreEntry })
      lu.assertTrue(p:canUse(card, extra), name)
      lu.assertTrue(p:canUseTo(card, target, extra), name)
      lu.assertTrue(skill:targetFilter(p, target, {}, {}, card, extra), name)
      lu.assertNotIsTrue(skill:targetFilter(p, distant, {}, {}, card, extra), name)
      lu.assertNil(extra.bypass_times)
      local data = use(room, p, target, card)
      lu.assertEquals(A.getResult(data).triggered_count, 1, name)
      lu.assertEquals(A.getResult(data).effects.ignore_times, 1, name)
      lu.assertEquals(p:usedCardTimes("slash", Player.HistoryPhase), previous, name)
      lu.assertEquals(target.hp, 3, name)
    end
    finished = true
  end)
  lu.assertTrue(finished)
end

function Testziqiao_ignore_times:testGrantedSlashesBeforeLimit()
  checkGrantedSlashes(0)
end

function Testziqiao_ignore_times:testGrantedSlashesAfterLimit()
  checkGrantedSlashes(1)
end

function Testziqiao_ignore_times:testConvertedSlashOnlyUsesExplicitEntriesAndAssignedTokens()
  local room = FkTest.room
  local p, target = room.players[1], room.players[2]
  local finished = false
  FkTest.runInRoom(function()
    prepare(p, room)
    setSlashHistory(p, 1)
    local a, b = give(room, p, physical(Card.Spade, 9)), give(room, p, physical(Card.Club, 5))
    local card = Fk.skills.ziqiao__spear_skill:viewAs(p, { a.id, b.id })
    local skill = card:getSkill(p)
    lu.assertFalse(A.isAdaptationCard(card))
    lu.assertNotIsTrue(p:canUse(card))
    local data = { from = p, card = card, tos = { target }, extra_data = {} }
    A.addEntry(data, ignoreEntry)
    lu.assertTrue(p:canUse(card, data.extra_data))
    lu.assertTrue(skill:targetFilter(p, target, {}, card.subcards, card, data.extra_data))
    lu.assertNotIsTrue(p:canUse(card))
    p.kingdom = "unknown"
    lu.assertNotIsTrue(p:canUse(card, data.extra_data))
    A.grantIgnore(data, "test_source", "use:1")
    lu.assertTrue(p:canUseTo(card, target, data.extra_data))
    lu.assertNil(data.extra_data.bypass_times)
    lu.assertNotIsTrue(data.extra_data.ziqiao_adaptation_ignores[1].spent)
    finished = true
  end)
  lu.assertTrue(finished)
end

function Testziqiao_ignore_times:testBaolieOnlyBypassesForEligibleTargetsAndGujunStillLocksOnce()
  local T = __dofile("../../../tests/support/skill_test.lua")
  local room = FkTest.room
  local p, target, low = room.players[1], room.players[4], room.players[2]
  local finished = false
  FkTest.runInRoom(function()
    T.installBlankGenerals(room, {"wei","wei","shu","wu","han","jin","qun","qun"})
    T.installDualGenerals(room, p, {main="ziqiao_heg__shuwei041", deputy="ziqiao_test__wei_2", kingdom="wei"})
    room:setCurrent(p)
    p.phase, p.hp = Player.Play, 3
    for _, other in ipairs(room:getOtherPlayers(p)) do room:setPlayerProperty(other, "hp", 2) end
    setSlashHistory(p, 1)
    local plain = give(room, p, physical(Card.Club, 8))
    local nine = give(room, p, physical(Card.Spade, 9))
    lu.assertNotIsTrue(p:canUse(plain))
    lu.assertNotIsTrue(p:canUse(nine))
    room:setPlayerProperty(target, "hp", 3)
    for _, name in ipairs(slashNames) do
      local card = Fk:cloneCard(name)
      A.setCardEntries(card, { ignoreEntry })
      lu.assertTrue(p:canUseTo(card, target), name)
      lu.assertNotIsTrue(p:canUseTo(card, low), name)
      lu.assertNotIsTrue(card.skill:targetFilter(p, low, {}, {}, card), name)
    end
    for i, card in ipairs({plain, nine}) do
      room:setPlayerProperty(target, "hp", 3)
      lu.assertTrue(p:canUse(card))
      lu.assertTrue(p:canUseTo(card, target))
      lu.assertNotIsTrue(p:canUseTo(card, low))
      lu.assertTrue(card.skill:targetFilter(p, target, {}, {}, card))
      lu.assertNotIsTrue(card.skill:targetFilter(p, low, {}, {}, card))
      lu.assertEquals(p:usedCardTimes("slash", Player.HistoryPhase), i)
      local data = use(room, p, target, card)
      lu.assertEquals(target.hp, 2)
      lu.assertEquals(p:usedCardTimes("slash", Player.HistoryPhase), i + 1)
      if card == nine then lu.assertFalse(A.getResult(data).triggered) end
    end
    room:setPlayerProperty(low, "kingdom", "shu")
    room:setPlayerProperty(low, "role", "shu")
    room:setPlayerProperty(target, "hp", 3)
    local ten = give(room, p, physical(Card.Spade, 10))
    lu.assertTrue(p:canUseTo(ten, target))
    local data = use(room, p, target, ten)
    lu.assertEquals(A.getResult(data).triggered_count, 1)
    lu.assertEquals(A.getResult(data).effects.ignore_times, 1)
    lu.assertEquals(p:usedCardTimes("slash", Player.HistoryPhase), 3)
    finished = true
  end)
  lu.assertTrue(finished)
end

function Testziqiao_ignore_times:testFullLimitUseUnderGujunDoesNotCountButStillDealsThunderDamage()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local card = physical(Card.Spade, 9)
  local damageType
  local skel = fk.CreateSkill { name = "#ziqiao_test_ignore_times_damage_observer" }
  skel:addEffect(fk.DamageInflicted, {
    global = true,
    can_refresh = function(self, event, target, player, data)
      return target == player and data.card and data.card.name == CARD_NAME
    end,
    on_refresh = function(self, event, target, player, data) damageType = data.damageType end,
  })
  FkTest.runInRoom(function() room:addSkill(skel:createSkill()) end)
  local data
  local hp = target.hp
  FkTest.runInRoom(function()
    prepare(player, room)
    give(room, player, card)
    setSlashHistory(player, 1)
    data = use(room, player, target, card)
  end)
  lu.assertEquals(target.hp, hp - 1)
  lu.assertEquals(damageType, fk.ThunderDamage)
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 1)
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryTurn), 1)
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryRound), 1)
  lu.assertTrue(A.getResult(data).triggered)
  lu.assertEquals(A.getResult(data).triggered_count, 1)
  lu.assertEquals(A.getResult(data).effects.ignore_times, 1)
  lu.assertTrue(A.getResult(data).entries[1].triggered)
  lu.assertTrue(A.getResult(data).entries[1].satisfied)
end

function Testziqiao_ignore_times:testUnderTheLimitGujunUseAlsoDoesNotCount()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local card = physical(Card.Spade, 10)
  local data
  FkTest.runInRoom(function()
    prepare(player, room)
    give(room, player, card)
    setSlashHistory(player, 0)
    data = use(room, player, target, card)
  end)
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 0)
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryTurn), 0)
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryRound), 0)
  lu.assertEquals(A.getResult(data).triggered_count, 1)
end

function Testziqiao_ignore_times:testWithoutGujunFullLimitIsUnavailableAndNormalUseCounts()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local card = physical(Card.Spade, 9)
  local data
  FkTest.runInRoom(function()
    prepare(player, room)
    player.kingdom = "unknown"
    give(room, player, card)
    setSlashHistory(player, 1)
    lu.assertNotIsTrue(player:canUse(card))
    lu.assertNotIsTrue(player:canUseTo(card, target))
    setSlashHistory(player, 0)
    data = use(room, player, target, card)
  end)
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 1)
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryTurn), 1)
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryRound), 1)
  lu.assertFalse(A.getResult(data).triggered)
  lu.assertNil(A.getResult(data).effects.ignore_times)
end

function Testziqiao_ignore_times:testGujunLostAfterOneExemptUseMakesTheNextUseCountAndThenBlock()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local nine, ten = physical(Card.Spade, 9), physical(Card.Spade, 10)
  local first, second
  FkTest.runInRoom(function()
    prepare(player, room)
    give(room, player, nine)
    give(room, player, ten)
    setSlashHistory(player, 0)
    first = use(room, player, target, nine)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 0)
    -- A living same-kingdom player ends 孤军; the next use is not exempt.
    room.players[3].kingdom = "han"
    room.players[3].role = "han"
    lu.assertTrue(player:canUse(ten))
    second = use(room, player, target, ten)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 1)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryTurn), 1)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryRound), 1)
    -- Now the ordinary limit is full and 孤军 is gone, so no further use.
    lu.assertNotIsTrue(player:canUse(nine))
  end)
  lu.assertTrue(A.getResult(first).triggered)
  lu.assertFalse(A.getResult(second).triggered)
end

local function lateStateChange(room, player, kingdom)
  local skel = fk.CreateSkill { name = "#ziqiao_test_ignore_times_late_state_change" }
  skel:addEffect(fk.PreCardUse, {
    global = true, priority = -200,
    can_trigger = function(self, event, target, p, data)
      return target == p and p == player and data.card.name == CARD_NAME
    end,
    on_cost = Util.TrueFunc,
    on_use = function() player.kingdom = kingdom end,
  })
  local skill = skel:createSkill()
  Fk.skills[skill.name] = skill
  room:addSkill(skill)
end

function Testziqiao_ignore_times:testLockedGujunSurvivesAStateLossBeforeResolution()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local card = physical(Card.Spade, 9)
  local data
  FkTest.runInRoom(function()
    prepare(player, room)
    give(room, player, card)
    setSlashHistory(player, 1)
    lateStateChange(room, player, "unknown")
    data = use(room, player, target, card)
  end)
  -- The condition was locked before count even though the state changed later.
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 1)
  lu.assertTrue(A.getResult(data).entries[1].locked)
  lu.assertTrue(A.getResult(data).entries[1].triggered)
end

function Testziqiao_ignore_times:testLockedMissingGujunCannotBeRetroactivelyEnabled()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local card = physical(Card.Spade, 10)
  local data
  FkTest.runInRoom(function()
    prepare(player, room)
    player.kingdom = "unknown"
    give(room, player, card)
    setSlashHistory(player, 1)
    lateStateChange(room, player, "han")
    data = use(room, player, target, card)
  end)
  -- Gaining 孤军 during PreCardUse is too late to exempt this use or trigger it.
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 2)
  lu.assertTrue(A.getResult(data).entries[1].locked)
  lu.assertFalse(A.getResult(data).entries[1].triggered)
end

function Testziqiao_ignore_times:testDistanceIsStillEnforcedWhenTimesAreBypassed()
  local room = FkTest.room
  local player, adjacent, distant = room.players[1], room.players[2], room.players[4]
  local card = physical(Card.Spade, 9)
  FkTest.runInRoom(function()
    prepare(player, room)
    give(room, player, card)
    setSlashHistory(player, 1)
    lu.assertTrue(player:canUseTo(card, adjacent))
    lu.assertNotIsTrue(player:canUseTo(card, distant))
    local targets = card:getAvailableTargets(player)
    lu.assertTrue(table.contains(targets, adjacent))
    lu.assertFalse(table.contains(targets, distant))
  end)
end

function Testziqiao_ignore_times:testPaoxiaoOnlyBypassesLimitAndStillCounts()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local card = physical(Card.Spade, 9)
  local data
  FkTest.runInRoom(function()
    prepare(player, room)
    player.kingdom = "unknown" -- no 孤军: only the state skill may help
    give(room, player, card)
    setSlashHistory(player, 1)
    player:addSkill("paoxiao")
    lu.assertTrue(player:canUse(card))
    data = use(room, player, target, card)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 2)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryTurn), 2)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryRound), 2)
    player:loseSkill("paoxiao")
    lu.assertFalse(player:hasSkill("paoxiao"))
    lu.assertNotIsTrue(player:canUse(card))
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 2)
  end)
  lu.assertFalse(A.getResult(data).triggered)
end

function Testziqiao_ignore_times:testCrossbowOnlyBypassesLimitAndStillCounts()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local card = physical(Card.Spade, 10)
  local data
  FkTest.runInRoom(function()
    prepare(player, room)
    player.kingdom = "unknown"
    give(room, player, card)
    setSlashHistory(player, 1)
    player:addSkill("#crossbow_skill")
    lu.assertTrue(player:canUse(card))
    data = use(room, player, target, card)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 2)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryTurn), 2)
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryRound), 2)
    player:loseSkill("#crossbow_skill")
    lu.assertNotIsTrue(player:canUse(card))
    lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 2)
  end)
  lu.assertFalse(A.getResult(data).triggered)
end

function Testziqiao_ignore_times:testOriginalAdaptationOrderEmitsOneIgnoreTimesSuccessEvent()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local card = Fk:cloneCard(CARD_NAME)
  A.setCardEntries(card, {
    { id = "ignore", condition = "gujun", effect = "ignore_times" },
    { id = "draw", condition = "canqu", effect = "draw" },
  })
  local seen = {}
  local skel = fk.CreateSkill { name = "#ziqiao_test_ignore_times_order_observer" }
  skel:addEffect(A.Triggered, {
    global = true,
    can_refresh = function(self, event, target, player, data) return target == player end,
    on_refresh = function(self, event, target, player, data)
      table.insert(seen, data.entry.effect)
      -- Reentrant resolution must not send a second success event.
      if data.entry.effect == "ignore_times" then A.resolve(room, data.use) end
    end,
  })
  local data
  local hand
  FkTest.runInRoom(function()
    prepare(player, room)
    player.hp = 1
    setSlashHistory(player, 1)
    room:addSkill(skel:createSkill())
    hand = player:getHandcardNum()
    data = use(room, player, target, card)
  end)
  lu.assertEquals(seen, { "ignore_times", "draw" })
  lu.assertEquals(player:usedCardTimes("slash", Player.HistoryPhase), 1)
  lu.assertEquals(player:getHandcardNum(), hand + 1)
  lu.assertEquals(A.getResult(data).triggered_count, 2)
  lu.assertEquals(A.getResult(data).effects.ignore_times, 1)
end

function Testziqiao_ignore_times:testOtherEntriesKeepOneTokenOneEntryRule()
  local room = FkTest.room
  local player, target = room.players[1], room.players[2]
  local card = Fk:cloneCard(CARD_NAME)
  A.setCardEntries(card, {
    { id = "ignore", condition = "gujun", effect = "ignore_times" },
    { id = "damage", condition = "canqu", effect = "damage" },
  })
  local seen = {}
  local skel = fk.CreateSkill { name = "#ziqiao_test_ignore_times_token_observer" }
  skel:addEffect(A.Triggered, {
    global = true,
    can_refresh = function(self, event, target, player, data) return target == player end,
    on_refresh = function(self, event, target, player, data) table.insert(seen, data.entry.effect) end,
  })
  local data
  FkTest.runInRoom(function()
    prepare(player, room)
    player.kingdom = "unknown"
    player.hp = 2
    setSlashHistory(player, 1)
    room:addSkill(skel:createSkill())
    data = UseCardData:new { from = player, tos = { target }, card = card, extra_data = {} }
    A.grantIgnore(data, "test_source")
    FkTest.setNextReplies(target, { "" })
    room:useCard(data)
  end)
  lu.assertEquals(seen, { "damage" })
  lu.assertEquals(data.additionalDamage, 1)
  lu.assertFalse(A.getResult(data).entries[1].triggered)
  lu.assertTrue(A.getResult(data).entries[1].locked)
  lu.assertEquals(A.getResult(data).entries[2].ignored_by, "test_source")
end

return { name = "ziqiao_ignore_times" }
