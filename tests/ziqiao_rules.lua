local support = __dofile("../../../tests/support/hegemony.lua")
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Session = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.session"
local Ascension = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
Testziqiao_rules = { setup = support.initZiqiaoRoom, tearDown = support.clearRoom }

function Testziqiao_rules:testModeAndRealSelection()
  local room = FkTest.room
  lu.assertEquals(room:getSettings("gameMode"), "ziqiao_heg_mode")
  lu.assertFalse(table.contains(Fk.game_mode_disabled.ziqiao_heg_mode, "ziqiao_generals"))
  lu.assertEquals(#room:getBanner("all_kingdoms"), 4)
  lu.assertEquals(#room:getBanner("ziqiao_banned_kingdoms"), 2) -- Six independent test factions.
  for _, p in ipairs(room.players) do
    local a, b = p:getMark("__heg_general"), p:getMark("__heg_deputy")
    lu.assertTrue(#Guest.pairKingdoms(room, a, b) > 0)
    lu.assertEquals(#p:getCardIds("h"), 4)
    lu.assertFalse(table.contains(room.general_pile, a))
    lu.assertFalse(table.contains(room.general_pile, b))
  end
end

function Testziqiao_rules:testBannedGeneralsCannotReenterViaSameNameConversion()
  local room = FkTest.room
  local wild = 0
  FkTest.runInRoom(function()
    for _, name in ipairs(room.general_pile) do
      -- A pile entry may be a guest resolved to this game's allowed set even
      -- though its printed affiliation is banned.
      local entry = Guest.factionsOf(room, name)
      lu.assertNotNil(entry)
      if entry.wild then
        wild = wild + 1
      else
        lu.assertTrue(table.find(entry.kingdoms, function(k)
          return table.contains(room:getBanner("all_kingdoms"), k)
        end) ~= nil)
      end
    end
    for _, name in ipairs(room:getTag("ziqiao_excluded_generals")) do lu.assertFalse(Fk:canUseGeneral(name)) end
  end)
  for _, p in ipairs(room.players) do
    if Fk.generals[p:getMark("__heg_general")].kingdom == "wild" then wild = wild + 1 end
  end
  lu.assertTrue(wild <= 4)
end

function Testziqiao_rules:testBannedEquipmentRestoresMatchingOrdinaryCard()
  local room = FkTest.room
  local original = table.find(Fk.cards, function(card) return card.name == "ziqiao_test__dragon_phoenix" end)
  local ordinary = table.find(Fk.cards, function(card)
    return card.name == "ziqiao_test__double_swords" and card.suit == original.suit and card.number == original.number
  end)
  local result, void
  FkTest.runInRoom(function()
    result, void = Cards.apply(room, { original.id }, { ordinary.id }, { "shu" })
  end)
  lu.assertEquals(result, { ordinary.id })
  lu.assertEquals(void, { original.id })
end

local function testCard(name)
  return assert(table.find(Fk.cards, function(card) return card.name == "ziqiao_test__" .. name end))
end

function Testziqiao_rules:testHanSwordIsAddedWithoutReplacingAnOrdinaryCard()
  local sword, ordinary = testCard("chixiao_sword"), testCard("blank_basic")
  local kept = Cards.apply(FkTest.room, { sword.id, ordinary.id }, {}, {})
  lu.assertEquals(kept, { sword.id, ordinary.id })
  local banned, void = Cards.apply(FkTest.room, { sword.id, ordinary.id }, {}, { "han" })
  lu.assertEquals(banned, { ordinary.id })
  lu.assertEquals(void, { sword.id })
end

function Testziqiao_rules:testJinMountReplacesJueyingAndRestoresItWhenBanned()
  local mount, ordinary = testCard("linxiao_yuyu"), testCard("jueying")
  local active, void = Cards.apply(FkTest.room, { mount.id, ordinary.id }, {}, {})
  lu.assertEquals(active, { mount.id })
  lu.assertEquals(void, { ordinary.id })
  local banned, excluded = Cards.apply(FkTest.room, { mount.id, ordinary.id }, {}, { "jin" })
  lu.assertEquals(banned, { ordinary.id })
  lu.assertEquals(excluded, { mount.id })
end

function Testziqiao_rules:testFactionTricksStayOutsideTheDefaultDeckEvenWhenAllowed()
  local trick = testCard("faction_trick")
  local removed = Cards.apply(FkTest.room, { trick.id }, {}, { "wei" })
  lu.assertEquals(removed, {})
  local stillRemoved = Cards.apply(FkTest.room, { trick.id }, {}, { "shu" })
  lu.assertEquals(stillRemoved, {})
  -- Only a special effect explicitly adding the trick may put it back.
  local included = Cards.apply(FkTest.room, { trick.id }, {}, { "shu" },
    { include_tricks = { trick.name } })
  lu.assertEquals(included, { trick.id })
  local banned = Cards.apply(FkTest.room, { trick.id }, {}, { "wei" },
    { include_tricks = { trick.name } })
  lu.assertEquals(banned, {})
end

function Testziqiao_rules:testMissingOrdinaryCopyIsPrintedWithTheOriginalSuitAndRank()
  local special = testCard("linxiao_yuyu")
  local result, void
  FkTest.runInRoom(function()
    result, void = Cards.apply(FkTest.room, { special.id }, {}, { "jin" })
  end)
  local replacement = Fk:getCardById(result[1])
  lu.assertEquals(replacement.name, "ziqiao_test__jueying")
  lu.assertEquals(replacement.suit, special.suit)
  lu.assertEquals(replacement.number, special.number)
  lu.assertEquals(replacement.package.extensionName, "ziqiao_hanjin")
  lu.assertFalse(table.contains(void, replacement.id))
end

function Testziqiao_rules:testWildCountUIHasDefaultFourAndPreservesZero()
  local W = require "ui_emu.preferences"
  local mode = Fk.game_modes.ziqiao_heg_mode
  local function value(settings)
    for _, group in ipairs(W.toQmlData(mode.ui_settings, { _mode = settings })) do
      for _, field in ipairs(group._children) do
        lu.assertNotEquals(field._settingsKey, "notBanToFourKingdoms")
        if field._settingsKey == "ziqiao_wild_count" then return field.value end
      end
    end
    error("Missing wild count setting")
  end
  lu.assertEquals(value({}), 4)
  lu.assertEquals(value({ ziqiao_wild_count = 0 }), 0)
end

function Testziqiao_rules:testCandidateUIHasKingdomSwitchesAndFixedLimitRange()
  local W = require "ui_emu.preferences"
  local mode = Fk.game_modes.ziqiao_free_mode
  local function rows(settings)
    local result = {}
    for _, group in ipairs(W.toQmlData(mode.ui_settings, { _mode = settings })) do
      for _, field in ipairs(group._children) do
        if field._settingsKey then result[field._settingsKey] = field end
      end
    end
    return result
  end
  local default = rows({})
  local offers = default.ziqiao_offer_count
  lu.assertEquals({ offers.from, offers.to, offers.value }, { 5, 12, 7 })
  local raised = rows { ziqiao_kingdom_limit = 6, ziqiao_offer_count = 5 }
  lu.assertEquals(raised.ziqiao_offer_count.value, 7)
  local lowered = rows { ziqiao_kingdom_limit = 2, ziqiao_offer_count = 3 }
  lu.assertEquals(lowered.ziqiao_offer_count.from, 3)
  lu.assertEquals(lowered.ziqiao_offer_count.value, 3)
  lu.assertEquals(rows({ ziqiao_offer_count = 13 }).ziqiao_offer_count.value, 12)
  local group = default.ziqiao_candidate_summary
  lu.assertEquals(#group._children, #Ban.kingdoms)
  lu.assertEquals(group.value, "魏、蜀、吴、群、汉、晋")
  lu.assertEquals(default.generalTimeout.to, 300)
  lu.assertEquals(default.generalTimeout.value, 90)
  lu.assertEquals(default.ziqiao_wild_count.to, 12)
  lu.assertEquals(default[Ban.limitKey].value, 4)
  lu.assertEquals(default[Ban.limitKey].from, 2)
  lu.assertEquals(default[Ban.limitKey].to, 8)
  local custom = rows { ziqiao_candidate_wei = false, ziqiao_kingdom_limit = 3 }
  lu.assertEquals(custom.ziqiao_candidate_summary.value, "蜀、吴、群、汉、晋")
  lu.assertEquals(custom[Ban.limitKey].value, 3)
  lu.assertEquals(custom[Ban.limitKey].to, 8)
  lu.assertEquals(table.map(group._children, function(row) return row.title end),
    { "魏势力", "蜀势力", "吴势力", "群势力", "汉势力", "晋势力" })
end

function Testziqiao_rules:testOnlyIndependentContentEntersGame()
  local room = FkTest.room
  for _, name in ipairs(room.general_pile) do lu.assertEquals(Fk.generals[name].package.extensionName, "ziqiao_hanjin") end
  for _, p in ipairs(room.players) do
    for _, key in ipairs({ "__heg_general", "__heg_deputy" }) do
      lu.assertEquals(Fk.generals[p:getMark(key)].package.extensionName, "ziqiao_hanjin")
    end
  end
  local ids = table.simpleClone(room.draw_pile)
  for _, p in ipairs(room.players) do table.insertTable(ids, p:getCardIds("h")) end
  local allowed = room:getBanner("all_kingdoms")
  for _, id in ipairs(ids) do
    local card = Fk:getCardById(id)
    lu.assertEquals(card.package.extensionName, "ziqiao_hanjin")
    local spec = Cards.equipment[card.name]
    if spec then
      lu.assertTrue(table.find(spec.kingdoms, function(kingdom)
        return table.contains(allowed, kingdom)
      end) ~= nil)
    end
    local kingdom = Cards.tricks[card.name]
    if kingdom then lu.assertTrue(kingdom == "wild" or table.contains(allowed, kingdom)) end
  end
end

function Testziqiao_rules:testCollectionAndFreeModeSettingsAreDistinct()
  local W = require "ui_emu.preferences"
  local modes = Fk.game_modes
  local function preferences(mode, seatCompensation, deferKingdom, policy)
    local groups, rows = {}, {}
    local config = { _mode = {
      ziqiao_faction_ban_enabled = false, ziqiao_guest_replacement = false,
      ziqiao_late_seat_compensation = seatCompensation,
      ziqiao_defer_kingdom = deferKingdom,
      [Modes.declarationSetting] = policy,
    } }
    local data = W.toQmlData(mode.ui_settings, config)
    lu.assertStrContains(data[1]._qml.url, "/ModeIntro.qml")
    lu.assertEquals(data[1].description, Fk:translate(":" .. mode.name))
    lu.assertEquals(data[2].title, mode.name == "ziqiao_free_mode" and "ziqiao_basic_rules" or "ziqiao_rule_settings")
    for _, group in ipairs(data) do
      if group.title then groups[group.title] = group._children end
      for _, item in ipairs(group._children) do rows[item._settingsKey] = item end
    end
    local candidates = rows.ziqiao_candidate_summary._children
    lu.assertEquals(table.find(candidates, function(row)
      return row._settingsKey == "ziqiao_candidate_han"
    end).title, "汉势力")
    lu.assertEquals(table.find(candidates, function(row)
      return row._settingsKey == "ziqiao_candidate_jin"
    end).title, "晋势力")
    lu.assertFalse(rows.ziqiao_guest_replacement.value)
    lu.assertEquals(rows.ziqiao_guest_replacement._qml.name, "SwitchRow")
    lu.assertEquals(Fk:translate(rows.ziqiao_guest_replacement.subTitle), "禁用客将替换规则")
    return groups, rows
  end
  local collectionGroups, collection = preferences(modes.ziqiao_heg_mode)
  local freeGroups, free = preferences(modes.ziqiao_free_mode)
  for _, group in ipairs({ "hegemony_additional_rule", "hegemony_special_rule" }) do
    lu.assertNil(collectionGroups[group])
    lu.assertNil(freeGroups[group])
  end
  lu.assertEquals(Fk:translate("ziqiao_basic_rules"), "基础规则")
  lu.assertEquals(Fk:translate("ziqiao_additional_rules"), "附加规则")
  lu.assertEquals(table.map(freeGroups.ziqiao_additional_rules, function(item) return item._settingsKey end), {
    "watchNextDeputy", "enterBattleRoyalOnFirstShuffle", "revealAllOnStart", "ziqiao_wolves", Modes.sameConvertSetting,
  })
  lu.assertEquals(table.map(collection.ziqiao_candidate_summary._children, function(item)
    return item._settingsKey
  end), { "ziqiao_candidate_han", "ziqiao_candidate_jin" })
  lu.assertNil(collection.ziqiao_wolves)
  lu.assertEquals(Fk:translate("ziqiao_heg_mode"), "汉晋大合集")
  lu.assertEquals(Fk:translate("ziqiao_free_mode"), "平行全时空")
  lu.assertEquals(Fk:translate("ziqiao_locked_mode"), "锁定势力国战")
  lu.assertTrue(collection[Ascension.lordSetting].value)
  lu.assertEquals(Fk:translate(collection[Ascension.lordSetting].subTitle), "启用君主升变规则")
  lu.assertEquals(free[Ascension.lordSetting].value, Ascension.lordByBanScheme)
  lu.assertTrue(free[Ascension.lordSetting].showChoiceInHelp)
  lu.assertEquals(free[Ascension.lordSetting].model,
    { Ascension.lordEnabled, Ascension.lordFirstOnly, Ascension.lordDisabled, Ascension.lordByBanScheme })
  lu.assertEquals(Fk:translate(Ascension.lordFirstOnly), "仅开启初代君主")
  lu.assertEquals(Fk:translate("help: " .. Ascension.lordFirstOnly), "每势力仅编号最小的君主可升变")
  lu.assertEquals(Fk:translate("help: " .. Ascension.lordByBanScheme), "哪些武将能君主升变取决于房主的「禁将方案」设置")
  local declaration = free[Modes.declarationSetting]
  lu.assertEquals(Fk:translate(declaration.title), "声明势力")
  lu.assertEquals(declaration.model, { Modes.afterSelection, Modes.whenNeeded, Modes.assignedKingdom })
  lu.assertTrue(declaration.showChoiceInHelp)
  lu.assertEquals(declaration.value, Modes.whenNeeded)
  lu.assertNil(collection[Modes.declarationSetting])
  local _, immediate = preferences(modes.ziqiao_free_mode, nil, false)
  lu.assertEquals(immediate[Modes.declarationSetting].value, Modes.afterSelection)
  local _, assigned = preferences(modes.ziqiao_free_mode, nil, true, Modes.assignedKingdom)
  lu.assertEquals(assigned[Modes.declarationSetting].value, Modes.assignedKingdom)
  lu.assertNil(collection.ziqiao_late_seat_compensation)
  lu.assertNil(collection.ziqiao_kingdom_limit)
  lu.assertFalse(collection.ziqiao_faction_ban_enabled.value)
  lu.assertEquals(collection.ziqiao_faction_ban_enabled._qml.name, "SwitchRow")
  lu.assertEquals(Fk:translate(collection.ziqiao_faction_ban_enabled.subTitle), "不进行势力禁用")
  lu.assertNotNil(free.ziqiao_wolves)
  lu.assertNotNil(free.ziqiao_kingdom_limit)
  local compensation = free.ziqiao_late_seat_compensation
  lu.assertStrContains(compensation._qml.url, "/ModeChoiceRow.qml")
  lu.assertEquals(compensation.model, { "ziqiao_late_seat_none", "ziqiao_late_seat_luck_card", "ziqiao_late_seat_dianhou" })
  lu.assertEquals(compensation.value, "ziqiao_late_seat_none")
  lu.assertEquals(Fk:translate(compensation.subTitle), "座次号不小于7的玩家，在开局时获得额外补偿")
  local _, saved = preferences(modes.ziqiao_free_mode, "ziqiao_late_seat_luck_card")
  lu.assertEquals(saved.ziqiao_late_seat_compensation.value, "ziqiao_late_seat_luck_card")
  local _, savedDianhou = preferences(modes.ziqiao_free_mode, "ziqiao_late_seat_dianhou")
  lu.assertEquals(savedDianhou.ziqiao_late_seat_compensation.value, "ziqiao_late_seat_dianhou")
  lu.assertEquals(Fk:translate("help: ziqiao_late_seat_luck_card"),
    "7 人及以上的对局中，7 号位及之后的玩家各额外获得 1 次手气卡。")
  lu.assertEquals(Fk:translate("help: ziqiao_late_seat_dianhou"),
    "7 人及以上的对局中，7 号位及之后的玩家各额外获得 1 枚殿后标记。")
  for name, pack in pairs(Fk.packages) do
    -- The ascension fixture is registered only for its collection-mode suites.
    if not pack._ascension_content then
      lu.assertEquals(table.contains(Fk.game_mode_disabled.ziqiao_heg_mode, name),
        table.contains(Fk.game_mode_disabled.ziqiao_free_mode, name), name)
    end
  end
end

function Testziqiao_rules:testHanjinGameSettingsExcludeUnusedRoomSummaryRows()
  local function rows(mode, isBoardGame, sameConvert)
    local settings = {
      gameMode = mode, timeout = 40,
      _mode = { ziqiao_offer_count = 5, generalTimeout = 45, [Modes.sameConvertSetting] = sameConvert },
      _game = { generalNum = 3, generalTimeout = 10, timeoutAsGeneralTimeout = true,
        luckTime = 3, enableDeputy = true, enableFreeAssign = true },
    }
    local result = {}
    for _, group in ipairs(GetUIDataOfSettings(mode, settings, isBoardGame)) do
      if group._qml.url and group._qml.url:endsWith("/GameProperties.qml") then
        if isBoardGame then
          lu.assertEquals(group.title, "Properties")
        else
          lu.assertTrue(group.selectionSettings)
          lu.assertEquals(#group._children, 2)
          lu.assertTrue(group._children[1].editable)
          lu.assertTrue(group._children[2].editable)
        end
      end
      for _, row in ipairs(group._children) do result[row._settingsKey] = row end
    end
    return result
  end

  for _, mode in ipairs(Modes.names) do
    local game, modeSettings = rows(mode, true), rows(mode, false)
    for _, key in ipairs({ "generalNum", "generalTimeout", "timeoutAsGeneralTimeout", "enableDeputy" }) do
      lu.assertNil(game[key], mode .. ": " .. key)
    end
    lu.assertEquals(game.luckTime ~= nil, mode == "ziqiao_free_mode", mode)
    lu.assertNil(game.enableFreeAssign, mode)
    lu.assertEquals(game[Modes.debugSetting] ~= nil, not Modes.isLocked(mode), mode)
    if not Modes.isLocked(mode) then
      lu.assertFalse(game[Modes.debugSetting].value == true)
      lu.assertEquals(Fk:translate(game[Modes.debugSetting].title), "调试模式")
    end
    lu.assertNil(game.disableSameConvert, mode)
    lu.assertNil(game[Modes.sameConvertSetting], mode)
    lu.assertNotNil(game.enableObserverViewCard, mode)
    lu.assertNotNil(modeSettings.ziqiao_offer_count, mode)
    lu.assertEquals(modeSettings.generalTimeout.value, 45, mode)
    lu.assertEquals(modeSettings[Ascension.lordSetting] ~= nil, not Modes.isLocked(mode), mode)
    lu.assertEquals(modeSettings[Modes.sameConvertSetting] ~= nil, mode == Modes.free, mode)
  end
  local sameConvert = rows(Modes.free, false)[Modes.sameConvertSetting]
  lu.assertEquals(sameConvert._qml.name, "SwitchRow")
  lu.assertEquals(Fk:translate(sameConvert.title), "开启同名替换")
  lu.assertFalse(sameConvert.value)
  lu.assertTrue(rows(Modes.free, false, true)[Modes.sameConvertSetting].value)

  local upstream = rows("new_heg_mode", true)
  lu.assertNotNil(upstream.generalNum)
  lu.assertNotNil(upstream.generalTimeout)
  lu.assertNotNil(upstream.enableDeputy)
  lu.assertNotNil(upstream.luckTime)
  lu.assertNotNil(upstream.enableFreeAssign)
  lu.assertNotNil(upstream.disableSameConvert)
end

function Testziqiao_rules:testClientSameNameConversionReadsOnlyTheFreeModeSwitch()
  local client = Fk:getBoardGame(Modes.free).client_klass:new(ClientInstance.client)
  for _, mode in ipairs(Modes.names) do
    client.settings = { gameMode = mode, _game = { disableSameConvert = false } }
    lu.assertTrue(client:getSettings("disableSameConvert"), mode)
    client.settings._mode = { [Modes.sameConvertSetting] = true }
    client.settings._game.disableSameConvert = true
    lu.assertEquals(client:getSettings("disableSameConvert"), mode ~= Modes.free, mode)
  end
  client.settings.gameMode = "new_heg_mode"
  lu.assertTrue(client:getSettings("disableSameConvert"))
  client.settings._game.disableSameConvert = false
  lu.assertFalse(client:getSettings("disableSameConvert"))
end

function Testziqiao_rules:testRoomSummaryOmitsSettingsThatCannotApply()
  local mode = "ziqiao_free_mode"
  local previousClient = ClientInstance
  local room = Fk:getBoardGame(mode).client_klass:new(previousClient.client)
  room.settings = { gameMode = mode, disabledPack = {}, _game = {}, _mode = {
    ziqiao_wild_count = 4, ziqiao_late_seat_compensation = "ziqiao_late_seat_luck_card",
    watchNextDeputy = true, revealAllOnStart = true,
  } }
  local function rows(config)
    local keys = {}
    for _, group in ipairs(GetUIDataOfSettings(mode, config, false)) do
      for _, row in ipairs(group._children) do keys[row._settingsKey] = true end
    end
    return keys
  end

  ClientInstance = room
  local ok, err = pcall(function()
    room.capacity = 4
    local summary = rows(room.settings)
    lu.assertNil(summary.ziqiao_wild_count)
    lu.assertNil(summary[Ascension.lordSetting])
    lu.assertNil(summary.ziqiao_late_seat_compensation)
    lu.assertNil(summary.watchNextDeputy)
    lu.assertTrue(summary.revealAllOnStart)
    lu.assertTrue(summary.ziqiao_offer_count)
    lu.assertTrue(summary.generalTimeout)

    room.capacity = 5
    summary = rows(room.settings)
    lu.assertTrue(summary.ziqiao_wild_count)
    lu.assertTrue(summary[Ascension.lordSetting])
    lu.assertNil(summary.ziqiao_late_seat_compensation)

    room.capacity = 7
    room.settings._mode.revealAllOnStart = false
    summary = rows(room.settings)
    lu.assertTrue(summary.ziqiao_wild_count)
    lu.assertTrue(summary.ziqiao_late_seat_compensation)
    lu.assertTrue(summary.watchNextDeputy)

    local editor = rows { _mode = room.settings._mode }
    lu.assertTrue(editor.ziqiao_wild_count)
    lu.assertTrue(editor.ziqiao_late_seat_compensation)
    lu.assertTrue(editor.watchNextDeputy)
  end)
  ClientInstance = previousClient
  assert(ok, err)
end

function Testziqiao_rules:testCollectionUsesModeSettingsInSelectionRequest()
  local function selectionRequest(modeTimeout)
    support.clearRoom()
    local captured
    local original = Request.ask
    Request.ask = function(self, ...)
      if self.command == "CustomDialog" and self.focus_text == "AskForGeneral" then
        local props = self.data[self.players[1].id].component.model.prop
        captured = { self.timeout, #props.generals, props.choiceNum }
      end
      return original(self, ...)
    end
    local ok, result = pcall(support.createRoom, {
      mode = "ziqiao_heg_mode", realSelection = true,
      settings = {
        _game = { generalTimeout = 35, timeoutAsGeneralTimeout = true, generalNum = 3, enableDeputy = false },
        _mode = { generalTimeout = modeTimeout, ziqiao_offer_count = 6 },
      },
    })
    Request.ask = original
    assert(ok, result)
    lu.assertEquals(result.settings._game.generalTimeout, 35)
    return captured
  end

  lu.assertEquals(selectionRequest(nil), { 90, 6, 2 })
  lu.assertEquals(selectionRequest(150), { 150, 6, 2 })
end

function Testziqiao_rules:testFinishedGameRecordsResultInItsNativeRoom()
  local room = FkTest.room
  local p = room.players[1]
  FkTest.runInRoom(function()
    p:revealGeneral(false)
    p:revealGeneral(true)
    room:gameOver({ p })
  end)
  local saved = json.decode(room.room:getSessionData()).ziqiao_faction_ban_v1
  lu.assertNotNil(saved)
  lu.assertEquals(saved.banned, room:getBanner("ziqiao_banned_kingdoms"))
  if table.contains(Ban.kingdoms, p.kingdom) then lu.assertEquals(saved.winners, {p.kingdom}) end
  local other = FkTest.createFakeRoom({1,2,3,4,5,6,7,8})
  lu.assertNil(other._session_data)
end

function Testziqiao_rules:testHistoryConsumedSoAbortedGamesDoNotReuseOldResults()
  local room = FkTest.room
  Session.finish(room, {})
  local previous = Session.consume(room)
  lu.assertEquals(previous.banned, room:getBanner("ziqiao_banned_kingdoms"))
  lu.assertNil(Session.consume(room))
end

for _, skel in ipairs(Fk.packages.ziqiao_generals.skill_skels) do
  for index, callback in ipairs(skel.tests) do
    Testziqiao_rules["testSkill_" .. skel.name .. "_" .. index] = function()
      callback(FkTest.room, FkTest.room.players[1])
    end
  end
end

return { name = "ziqiao_rules" }
