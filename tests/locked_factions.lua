local support = __dofile("../../../tests/support/hegemony.lua")
local SkillTest = __dofile("../../../tests/support/skill_test.lua")
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local FaqRules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local H = require "packages.hegemony.util"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local Privileges = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.landlord_privileges"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Instances = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local ClientRoom = __dofile("../../../tests/support/client_room.lua")
local Hidden = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hidden_targets"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local PairHp = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local LtkUI = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"

Testlocked_factions = { tearDown = support.clearRoom }

function Testlocked_factions:testFreeModeDrawsCountsBeforeSeatsAndKeepsDraftThroughRotation()
  local Deferred = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom"
  local Draft = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.draft"
  local enabled = { "wei", "shu", "wu" }
  local draws, before, assigned, owner = 0, {}, {}, nil
  local room = support.createRoom {
    mode = Modes.free, realSelection = true,
    settings = { ziqiao_debug_mode = true, _mode = {
      [Modes.declarationSetting] = Modes.assignedKingdom, [Ban.candidateKey] = enabled,
      [Ban.limitKey] = 3, ziqiao_wild_count = 5, ziqiao_offer_count = 5,
    } },
    configure = function(r)
      local make, pick, shuffle, notify = r.makeGeneralPile, r.tableRandomPick, r.shuffleTable, r.notifyMoveFocus
      function r:makeGeneralPile()
        make(self)
        -- 只取这五张原版，避免其他套件登记的多势力效忠版改变候选张数。
        self.general_pile = table.filter(self.general_pile, function(name)
          local k = name:match("^ziqiao_test__([a-z]+)_%d+$")
          return name == Hermit.ys001 or name == Hermit.ys006 or table.contains(enabled, k)
            or name:match("^ziqiao_test__wild_[1-5]$")
        end)
      end
      function r:tableRandomPick(list, n)
        if not n and draws < 8 and table.contains(list, "shu") and table.contains(list, "wu") then
          draws = draws + 1
          lu.assertItemsEquals(list, draws <= 4 and enabled or { "shu", "wu" })
          return draws <= 4 and "wei" or draws <= 7 and "shu" or "wu"
        end
        return pick(self, list, n)
      end
      function r:shuffleTable(list)
        if #list == 8 and Ban.isKnown(list[1]) then
          lu.assertEquals(draws, 8)
          lu.assertEquals(list, { "wei", "wei", "wei", "wei", "shu", "shu", "shu", "wu" })
          list[1], list[8] = list[8], list[1]
          return
        elseif Hermit.code(list[1]) and type(list[#list]) == "number" then
          lu.assertFalse(table.contains(list, Hermit.ys006))
          -- 蜀有三人，不能发专属野心家，十张蜀将仅够各三张。南华老仙落在第六席。
          local slot = #list - 17
          list[1], list[slot] = list[slot], list[1]
          return
        end
        shuffle(self, list)
      end
      function r:notifyMoveFocus(players, command, timeout)
        local req = self.current_request
        if command == "AskForGeneral" and req and req.command == "CustomDialog" then
          self.notifyMoveFocus = notify
          owner = self.players[6]
          local seats = { "wu", "wei", "wei", "wei", "shu", "shu", "shu", "wei" }
          lu.assertItemsEquals(self.ziqiaoDraftWildFactions, { "wei", "wu" })
          for seat, p in ipairs(self.players) do
            assigned[p] = seats[seat]
            before[p] = req.data[p.id].component.model.prop.generals
          end
          lu.assertTrue(Draft.update(owner, { "yinshi", "ys001" }))
          for _, p in ipairs(self.players) do
            local prop = req.data[p.id].component.model.prop
            lu.assertEquals(prop.prompt, Selection.prompt(self, nil, assigned[p], p.seat))
            lu.assertEquals(prop.generals, before[p])
            lu.assertEquals(#prop.generals, 3)
            local extra = prop.extraData
            lu.assertEquals(extra.yinshi.prompt, prop.prompt)
            lu.assertTrue(extra.locked)
            lu.assertFalse(extra.freeAssign)
            lu.assertEquals(extra.guests, {})
            local reply = req.default_reply[p.id]
            for _, name in ipairs(prop.generals) do
              if extra.wild[name] then
                lu.assertNotEquals(assigned[p], "shu")
                local deputy = assert(table.find(prop.generals, function(g) return not extra.wild[g] end))
                reply = { name, deputy }
                local rule = Fk.choose_general_rule.ziqiao_heg_pair
                lu.assertTrue(rule.feasible(reply, prop.generals, extra))
                lu.assertFalse(rule.feasible({ deputy, name }, prop.generals, extra))
                lu.assertFalse(rule.card_filter("ziqiao_test__shu_1", { name }, prop.generals, extra))
                lu.assertFalse(Selection.canPair(self, name, "ziqiao_test__shu_1", assigned[p], p))
                lu.assertFalse(Selection.canPair(self, name, "ziqiao_test__shu_1", "shu", p))
                lu.assertNil(Selection.replacements(self, {}, { 1 }, p, "shu", true, { name }))
              elseif name ~= Hermit.ys001 then
                lu.assertTrue(table.contains(Guest.factionsOf(self, name, p).kingdoms, assigned[p]))
              end
            end
            FkTest.setNextReplies(p, { reply })
          end
        end
        return notify(self, players, command, timeout)
      end
    end,
  }
  lu.assertEquals(draws, 8)
  lu.assertNil(room.ziqiaoDraftWildFactions)
  lu.assertItemsEquals(room:getBanner("all_kingdoms"), enabled)
  lu.assertIs(room.players[1], owner)
  lu.assertEquals(room:getTag("ziqiao_selection_fallbacks"), {})
  local wild = 0
  for _, p in ipairs(room.players) do
    lu.assertEquals(p:getMark("__heg_init_kingdom"), assigned[p])
    lu.assertNil(Deferred.options(room, p))
    lu.assertEquals(Fk.generals[p:getMark("__heg_deputy")].kingdom, assigned[p])
    if p:getMark("__heg_wild") == 1 then wild = wild + 1 end
  end
  lu.assertTrue(wild > 0)
  FkTest.runInRoom(function()
    for _, p in ipairs(room.players) do
      p:revealGeneral(true, true)
      lu.assertEquals(p.kingdom, assigned[p])
    end
    local main = assert(table.find(room.players, function(p) return p:getMark("__heg_wild") == 1 end))
    main:revealGeneral(false, true)
    lu.assertEquals(main.kingdom, "wild")
  end)
end

function Testlocked_factions:testFreeModeTiedLargestAndInsufficientCapacity()
  __dofile("../../../tests/support/ziqiao_content.lua")
  local settings = { gameMode = Modes.free, [Modes.declarationSetting] = Modes.assignedKingdom,
    [Ban.candidateKey] = { "wei", "shu", "wu", "qun" }, [Ban.limitKey] = 2 }
  local mode = Fk.game_modes[Modes.free]
  lu.assertTrue(mode:feasible { playerNum = 8, _mode = settings })
  lu.assertFalse(mode:feasible { playerNum = 10, _mode = settings })
  settings[Ban.limitKey] = 4
  lu.assertTrue(mode:feasible { playerNum = 10, _mode = settings })
  local room = {
    players = {}, getSettings = function(_, key) return settings[key] end,
    shuffleTable = function() end, tableRandomPick = function(_, available) return available[1] end,
  }
  local kept = { "ziqiao_test__wild_1", "ziqiao_test__wild_2" }
  for _, k in ipairs(settings[Ban.candidateKey]) do
    for i = 1, 8 do table.insert(kept, "ziqiao_test__" .. k .. "_" .. i) end
  end
  for i = 1, 10 do room.players[i] = {} end
  lu.assertNil(Locked.deal(room, { allowed = { "wei", "shu" }, kept = kept }, 2))
  local plan = { allowed = settings[Ban.candidateKey], kept = kept }
  -- 十人局依次填满魏、蜀，吴两人。没有独苗或唯一最大势力。
  local offers, assigned = Locked.deal(room, plan, 2)
  lu.assertEquals(room.ziqiaoDraftWildFactions, {})
  for i, p in ipairs(room.players) do
    lu.assertEquals(assigned[p], i <= 4 and "wei" or i <= 8 and "shu" or "wu")
    for _, name in ipairs(offers[p]) do lu.assertEquals(Fk.generals[name].kingdom, assigned[p]) end
  end
  -- 九人局四、四、一，只有独苗吴可获专属野心家。
  table.remove(room.players)
  offers = Locked.deal(room, plan, 2)
  lu.assertEquals(room.ziqiaoDraftWildFactions, { "wu" })
  lu.assertTrue(table.contains(offers[room.players[9]], "ziqiao_test__wild_1"))
end

local function startRoom(count, alternate, modeSettings, previous, blankDraft, mode, timeout)
  local ids = {}
  for id = 1, count do table.insert(ids, id) end
  -- The engine test client starts in an eight-seat lobby.
  for id = count + 1, 8 do ClientInstance:removePlayer({ id }) end
  local propsById, defaults = {}, {}
  local function replyToDraft(request)
    for _, player in ipairs(request.players) do
      propsById[player.id] = request.data[player.id].component.model.prop
      defaults[player.id] = request.default_reply[player.id]
    end
    if timeout then return end
    local first = request.players[1]
    local function faction(player)
      return propsById[player.id].prompt:match(":::([^:]+):seat#%d+$")
    end
    local otherFaction = table.find(request.players, function(player)
      return faction(player) ~= faction(first)
    end)
    -- A reply with two real cards from another faction must still be rejected.
    for _, player in ipairs(request.players) do
      local choice = player == first and defaults[otherFaction.id] or defaults[player.id]
      FkTest.setNextReplies(player, { choice })
    end
  end
  local room = support.createRoom {
    mode = mode or Modes.locked,
    backend = FkTest.createFakeRoom(ids),
    realSelection = true,
    settings = {
      enableFreeAssign = true, ziqiao_debug_mode = true,
      luckTime = 5,
      _mode = modeSettings or { generalTimeout = 1 },
    },
    configure = function(current)
      -- Queue replies before the opening draft sends packets, within this room only.
      local notify = current.notifyMoveFocus
      function current:notifyMoveFocus(players, command, timeout)
        local request = self.current_request
        if command == "AskForGeneral" and request and request.command == "CustomDialog" then
          self.notifyMoveFocus = notify
          replyToDraft(request)
        end
        return notify(self, players, command, timeout)
      end
      if previous then current:setSessionData { ziqiao_faction_ban_v1 = previous } end
      if blankDraft then
        local makePile = current.makeGeneralPile
        function current:makeGeneralPile()
          makePile(self)
          -- Opening-hand assertions measure the mode's base draw, with no skill altering it.
          self.general_pile = table.filter(self.general_pile, function(name)
            return name:match("^ziqiao_test__[a-z]+_%d+$") ~= nil
          end)
        end
      end
      local shuffle = current.shuffleTable
      function current:shuffleTable(list)
        if #list == 4 and Ban.isKnown(list[1]) and Ban.isKnown(list[4]) then
          if alternate then list[2], list[3] = list[3], list[2] end
        else
          return shuffle(self, list)
        end
      end
    end,
  }
  lu.assertFalse(room:getSettings("enableFreeAssign"))
  lu.assertEquals(#room:getBanner("all_kingdoms"), 2)
  local kingdoms = room:getBanner("ziqiao_candidate_kingdoms")
  lu.assertEquals(#room:getBanner("ziqiao_banned_kingdoms"), #kingdoms - 2)
  local dealt = {}
  local baseOffers = math.max(2, math.min(modeSettings and modeSettings.ziqiao_offer_count or 5, 6))
  local extraOffers = room:getSettings(Locked.extraOffersKey)
  if type(extraOffers) ~= "number" then extraOffers = extraOffers == false and 0 or 2 end
  for _, player in ipairs(room.players) do
    local props = assert(propsById[player.id])
    lu.assertEquals(props.choiceNum, 2)
    local landlord = count == 3 and player.seat == 1
    lu.assertEquals(#props.generals, baseOffers + (landlord and extraOffers or 0))
    local assigned = player:getMark("__heg_init_kingdom")
    local promptKey, faction, seat = props.prompt:match("^(.-):::([^:]+):(seat#%d+)$")
    lu.assertEquals(seat, "seat#" .. player.seat)
    lu.assertEquals(faction, Ban.kingdomLabel(assigned))
    local title = Fk:translate(promptKey, "zh_CN"):gsub("%%arg2", Fk:translate(seat, "zh_CN"))
      :gsub("%%arg", faction)
    local seatName = ({ "一号位", "二号位", "三号位", "四号位" })[player.seat]
    local identity = landlord and "地主" or "农民"
    local expectedTitle = count == 3 and (identity .. "（" .. seatName .. "）") or seatName
    lu.assertEquals(title, "你是" .. expectedTitle .. "，势力为" .. faction .. "，请选择主将与副将")
    lu.assertNil(props.extraData.farmerRetinue)
    lu.assertFalse(props.extraData.freeAssign)
    lu.assertEquals(props.extraData.guests, {})
    lu.assertEquals(props.extraData.guestIllustrations, Guest.replacementEnabled(room))
    lu.assertTrue(props.convertDisabled)
    local rule = Fk.choose_general_rule.ziqiao_heg_pair
    lu.assertTrue(rule.feasible(defaults[player.id], props.generals, props.extraData))
    lu.assertEquals(player.general, "anjiang")
    lu.assertEquals(player.deputyGeneral, "anjiang")
    local public = modeSettings and modeSettings[Locked.openingKingdomKey] == true
      and (mode == Modes.landlord or mode == Modes.twoVsTwo)
    local client = ClientInstance:getPlayerById(player.id)
    lu.assertEquals(player.kingdom, public and assigned or "unknown")
    lu.assertEquals(client.kingdom, player.kingdom)
    lu.assertEquals(client.general, "anjiang")
    lu.assertEquals(client.deputyGeneral, "anjiang")
    for _, name in ipairs(props.generals) do
      lu.assertNil(Hermit.code(name))
      lu.assertTrue(table.contains(Guest.factionsOf(room, name).kingdoms, assigned))
      lu.assertNil(dealt[name])
      dealt[name] = true
    end
    local main, deputy = PairHp.actual_main(player), PairHp.actual_deputy(player)
    lu.assertTrue(Selection.canPair(room, main, deputy, assigned, player))
    if timeout then lu.assertEquals({ main, deputy }, defaults[player.id]) end
    lu.assertTrue(table.contains(props.generals, main))
    lu.assertTrue(table.contains(props.generals, deputy))
    lu.assertFalse(table.contains(room.general_pile, main))
    lu.assertFalse(table.contains(room.general_pile, deputy))
  end
  if not timeout then lu.assertEquals(room:getTag("ziqiao_selection_fallbacks"), { room.players[1].id }) end
  return room
end

function Testlocked_factions:testFinishedLockedGamesWriteNativeWinAndLoss()
  for _, count in ipairs({ 3, 4 }) do
    local mode = count == 3 and Modes.landlord or Modes.twoVsTwo
    local room = startRoom(count, nil, nil, nil, nil, mode)
    local records = {}
    function room.room:updatePlayerWinRate(id, mode, _, result)
      lu.assertEquals(mode, room:getSettings("gameMode"))
      lu.assertNil(records[id], "The same player was counted twice")
      records[id] = result
    end

    FkTest.runInRoom(function()
      room.start_time = os.time()
      lu.assertFalse(room:shouldUpdateWinRate())
      room.start_time = os.time() - 60
      room:setTag("ziqiao_locked_start_rejected", true)
      lu.assertFalse(room:shouldUpdateWinRate())
      room:setTag("ziqiao_locked_start_rejected", nil)
      room:gameOver({ room.players[1] })
    end)

    for seat, player in ipairs(room.players) do
      lu.assertEquals(records[player.id], seat == 1 and 1 or 2)
    end
    support.clearRoom()
  end
end

function Testlocked_factions:testLobbyListsLockedModesWithTheirOwnCapacity()
  local modes = Fk.game_modes
  local W = require "ui_emu.preferences"
  local function settings(count, rule)
    return { playerNum = count, _mode = { [Locked.ruleKey] = rule } }
  end

  local function modeName(mode) return mode.name end
  lu.assertEquals(table.map(Fk.packages.ziqiao_mode.game_modes, modeName), { Modes.collection, Modes.free })
  lu.assertEquals(table.map(Fk.packages.ziqiao_locked_modes.game_modes, modeName), Modes.lockedModes)
  lu.assertTrue(modes[Modes.landlord]:feasible(settings(3, Modes.twoVsTwo)))
  lu.assertFalse(modes[Modes.landlord]:feasible(settings(4, Modes.twoVsTwo)))
  lu.assertTrue(modes[Modes.twoVsTwo]:feasible(settings(4)))
  lu.assertFalse(modes[Modes.twoVsTwo]:feasible(settings(3)))
  lu.assertTrue(modes[Modes.humanVsAI]:feasible(settings(2)))
  lu.assertTrue(modes[Modes.humanVsAI]:feasible(settings(10)))
  lu.assertFalse(modes[Modes.humanVsAI]:feasible(settings(11)))
  lu.assertTrue(modes[Modes.locked]:feasible(settings(4)))
  lu.assertTrue(modes[Modes.locked]:feasible(settings(10, Modes.humanVsAI)))
  for _, name in ipairs(Modes.lockedModes) do
    local data = W.toQmlData(modes[name].ui_settings, settings(3))
    local switches = {}
    lu.assertEquals(data[1].description, Fk:translate(":" .. name))
    for _, group in ipairs(data) do
      for _, row in ipairs(group._children) do
        if row._settingsKey then switches[row._settingsKey] = row end
        lu.assertNotEquals(row._settingsKey, Locked.ruleKey)
        lu.assertNotEquals(row._settingsKey, Ban.enabledKey)
        if name ~= Modes.humanVsAI then
          lu.assertNotEquals(row._settingsKey, Locked.hostilityKey)
          lu.assertNotEquals(row._settingsKey, FaqRules.seatLuckSetting)
        end
        if name ~= Modes.landlord then
          lu.assertNotEquals(row._settingsKey, Locked.extraOffersKey)
          lu.assertNotEquals(row._settingsKey, Locked.skillsKey)
          lu.assertNotEquals(row._settingsKey, Locked.wildMarkKey)
        end
      end
    end
    for _, key in ipairs({ Locked.extraSkillKey, Locked.retinueKey, Locked.shareHandKey, Locked.dianhouKey }) do
      if name == Modes.landlord then lu.assertFalse(switches[key].value) else lu.assertNil(switches[key]) end
    end
    if name == Modes.landlord then
      for key, title in pairs({
        [Locked.wildMarkKey] = "获得一枚野心家标记",
        [Locked.dianhouKey] = "获得一枚殿后标记",
        [Locked.shareHandKey] = "互通手牌",
      }) do
        lu.assertEquals(Fk:translate(switches[key].title), title)
        lu.assertNil(switches[key].subTitle)
      end
    end
  end
end

function Testlocked_factions:testOpeningKingdomSettings()
  local W = require "ui_emu.preferences"
  local key = Locked.openingKingdomKey
  for _, name in ipairs(Modes.names) do
    for _, enabled in ipairs({ false, true }) do
      local settings = { _mode = enabled and { [key] = true } or {} }
      local row
      for _, group in ipairs(W.toQmlData(Fk.game_modes[name].ui_settings, settings)) do
        for _, item in ipairs(group._children) do
          if item._settingsKey == key then row = item end
        end
      end
      if name == Modes.landlord or name == Modes.twoVsTwo then
        lu.assertEquals(Fk:translate(row.title), "开局确定势力")
        lu.assertEquals(Fk:translate(row.subTitle), "选将结束后，所有角色同时确定并公开势力，主副将仍保持暗置。")
        lu.assertEquals(row.value, enabled)
      else
        lu.assertNil(row)
      end
    end
  end
end

function Testlocked_factions:testHumanVsAISettings()
  local W = require "ui_emu.preferences"
  local function rows(mode, settings)
    local result = {}
    for _, group in ipairs(W.toQmlData(Fk.game_modes[mode].ui_settings, { _mode = settings or {} })) do
      for _, row in ipairs(group._children) do
        if row._settingsKey then result[row._settingsKey] = row end
      end
    end
    return result
  end
  local defaults = rows(Modes.humanVsAI)
  local free = rows(Modes.free)
  lu.assertNil(free[Locked.hostilityKey])
  lu.assertNil(rows(Modes.collection)[Locked.hostilityKey])
  lu.assertEquals(defaults[FaqRules.seatLuckSetting].model, free[FaqRules.seatLuckSetting].model)
  lu.assertEquals(defaults[FaqRules.seatLuckSetting].value, FaqRules.seatLuckNone)
  local hostility = defaults[Locked.hostilityKey]
  lu.assertEquals(Fk:translate(hostility.title), "AI对人仇恨度")
  lu.assertEquals(Fk:translate(hostility.value), "略微针对")
  lu.assertEquals(table.map(hostility.model, function(key) return Fk:translate(key) end),
    { "不痛不痒", "略微针对", "仇视人类", "智械危机" })
  local saved = rows(Modes.humanVsAI, {
    [Locked.hostilityKey] = "ziqiao_hostility_crisis", [FaqRules.seatLuckSetting] = FaqRules.seatDianhou,
  })
  lu.assertEquals(saved[Locked.hostilityKey].value, "ziqiao_hostility_crisis")
  lu.assertEquals(saved[FaqRules.seatLuckSetting].value, FaqRules.seatDianhou)
end

function Testlocked_factions:testCreationChecksTheActiveBanSchemeAndHidesWildCount()
  __dofile("../../../tests/support/ziqiao_content.lua")
  local mode = Fk.game_modes[Modes.twoVsTwo]
  local W = require "ui_emu.preferences"
  local scheme = { banPkg = {} }
  for name in pairs(Fk.packages) do scheme.banPkg[name] = {} end
  local options = { playerNum = 4, ziqiaoLockedBanScheme = scheme,
    _mode = { [Guest.settingKey] = false } }

  local shortlist = {}
  scheme.banPkg.ziqiao_test_content = shortlist
  for _, kingdom in ipairs({ "wei", "shu" }) do
    for i = 1, 3 do table.insert(shortlist, ("ziqiao_test__%s_%d"):format(kingdom, i)) end
  end
  lu.assertFalse(mode:feasible(options))
  table.insert(shortlist, "ziqiao_test__wei_4")
  table.insert(shortlist, "ziqiao_test__shu_4")
  lu.assertTrue(mode:feasible(options))
  scheme.normalPkg = { ziqiao_test_content = { "ziqiao_test__shu_4" } }
  lu.assertFalse(mode:feasible(options))

  for _, group in ipairs(W.toQmlData(mode.ui_settings, options)) do
    for _, row in ipairs(group._children) do
      lu.assertNotEquals(row._settingsKey, "ziqiao_wild_count")
    end
  end
end

function Testlocked_factions:testOfferLimitsAndSavedLandlordBonuses()
  local W = require "ui_emu.preferences"
  local key = Locked.extraOffersKey
  local function rows(mode, settings)
    local result = {}
    for _, group in ipairs(W.toQmlData(Fk.game_modes[mode].ui_settings, { _mode = settings })) do
      for _, row in ipairs(group._children) do
        if row._settingsKey then result[row._settingsKey] = row end
      end
    end
    return result
  end
  for _, name in ipairs(Modes.names) do
    local row = rows(name, {}).ziqiao_offer_count
    lu.assertEquals({ row.to, row.value }, Modes.isLocked(name) and {6, 5} or {12, 7})
  end
  local bonus = rows(Modes.landlord, {})[key]
  lu.assertEquals({ bonus.from, bonus.to, bonus.value, bonus.editable }, { 0, 3, 2, true })
  for _, pair in ipairs({ {false, 0}, {true, 2}, {-1, 0}, {0, 0}, {1, 1}, {3, 3}, {4, 3} }) do
    lu.assertEquals(rows(Modes.landlord, { [key] = pair[1] })[key].value, pair[2])
  end
  startRoom(3, nil, { generalTimeout = 1, ziqiao_offer_count = 6, [key] = 3,
    [Locked.extraSkillKey] = true }, nil, false, Modes.landlord, true)
end

function Testlocked_factions:testDraftKeepsEqualFarmerOffersAndTwoExtraLandlordOffers()
  __dofile("../../../tests/support/ziqiao_content.lua")
  local players = { {}, {}, {} }
  local room = {
    players = players,
    getSettings = function(_, key)
      if key == "gameMode" then return Modes.landlord end
      if key == Guest.settingKey then return false end
    end,
    shuffleTable = function() end,
  }
  local function plan(cardsPerFaction)
    local kept = {}
    for _, kingdom in ipairs({ "wei", "shu" }) do
      for i = 1, cardsPerFaction do
        table.insert(kept, ("ziqiao_test__%s_%d"):format(kingdom, i))
      end
    end
    return { kept = kept, allowed = { "wei", "shu" }, candidates = { "wei", "shu" },
      banned = {}, excluded = {} }
  end

  local offers, assigned, count = Locked.deal(room, plan(5), 5)
  lu.assertEquals(count, 2)
  lu.assertEquals({ #offers[players[1]], #offers[players[2]], #offers[players[3]] }, { 4, 2, 2 })
  lu.assertEquals(assigned[players[2]], assigned[players[3]])
  lu.assertNotEquals(assigned[players[1]], assigned[players[2]])
  lu.assertNil(Locked.deal(room, plan(3), 5))

  local tight = plan(4)
  table.removeOne(tight.kept, "ziqiao_test__wei_3")
  table.removeOne(tight.kept, "ziqiao_test__wei_4")
  lu.assertFalse(Locked.canDeal(tight, 3, false, false, Modes.landlord, true))
  lu.assertTrue(Locked.canDeal(tight, 3, false, false, Modes.landlord, false))
  lu.assertTrue(Locked.canDeal(tight, 3, false, false, Modes.landlord, 0))
  lu.assertFalse(Locked.canDeal(tight, 3, false, false, Modes.landlord, 1))
  lu.assertTrue(Locked.canDeal(plan(5), 3, false, false, Modes.landlord, 3))
  lu.assertFalse(Locked.canDeal(plan(4), 3, false, false, Modes.landlord, 3))
end

function Testlocked_factions:testServerRejectsRuleThatDoesNotMatchActualSeats()
  for id = 4, 8 do ClientInstance:removePlayer({ id }) end
  local room, message
  local ok, errorMessage = pcall(support.createRoom, {
    mode = Modes.locked,
    backend = FkTest.createFakeRoom({ 1, 2, 3 }),
    realSelection = true,
    settings = { _mode = { [Locked.ruleKey] = Modes.twoVsTwo } },
    configure = function(current)
      room = current
      local original = room.sendLog
      function current:sendLog(log, ...)
        if log.type == "#ZiqiaoLockedWrongPlayerCount" then message = log end
        return original(self, log, ...)
      end
    end,
  })
  lu.assertFalse(ok)
  lu.assertStrContains(errorMessage, "National-war setup did not reach the test loop")
  lu.assertNotNil(message)
  lu.assertTrue(room.game_finished)
  lu.assertNil(room:getTag("ziqiao_test_ready"))
end

function Testlocked_factions:testThreePlayerSeatsAndLandlordSkills()
  local room = startRoom(3, nil, nil, nil, true, Modes.landlord)
  local first, second, third = table.unpack(room.players)
  lu.assertEquals(first:getMark(Locked.extraSkillKey), 0)
  lu.assertEquals(#Instances.instances(second), 0)
  lu.assertFalse(room:hasSkill("#ziqiao_farmer_share_hand"))
  lu.assertEquals(Hidden.side(second.ai, first), "enemy")
  lu.assertEquals(Hidden.side(second.ai, third), "friend")
  lu.assertEquals(Hidden.side(first.ai, third), "enemy")
  lu.assertEquals(second:getMark("__heg_kingdom"), third:getMark("__heg_kingdom"))
  lu.assertNotEquals(first:getMark("__heg_kingdom"), second:getMark("__heg_kingdom"))
  for _, player in ipairs(room.players) do
    local landlord = player == first
    lu.assertEquals(player:hasSkill("m_feiyang"), landlord)
    lu.assertEquals(player:hasSkill("m_bahu"), landlord)
    lu.assertEquals(player:getMark("@!!wild"), 0)
    local maxHp = PairHp.max_hp(PairHp.actual_main(player), PairHp.actual_deputy(player), room)
    lu.assertEquals(player.maxHp, maxHp + (landlord and 1 or 0))
    lu.assertEquals(player.hp, player.maxHp)
    lu.assertEquals(player:getHandcardNum(), 4)
  end

  FkTest.runInRoom(function()
    second:revealGeneral(false)
    lu.assertTrue(H.compareExpectedKingdomWith(third, second))
    third:revealGeneral(true)
    lu.assertEquals(second.kingdom, third.kingdom)
    lu.assertTrue(H.compareKingdomWith(second, third))
    lu.assertNotEquals(second.kingdom, "wild")

    room:setCurrent(first)
    first.phase = Player.Start
    room.logic:trigger(fk.EventPhaseStart, first, PhaseData:new { who = first, phase = Player.Start })
    lu.assertEquals(first:getHandcardNum(), 5)

    local slash = Fk:cloneCard("ziqiao__slash")
    first.phase = Player.Play
    first:addCardUseHistory(slash.trueName)
    lu.assertTrue(slash.skill:withinTimesLimit(first, Player.HistoryPhase, slash))

    local judge = room:printCard("ziqiao__indulgence", Card.Heart, 6).id
    room:moveCardTo(judge, Card.PlayerJudge, first, fk.ReasonJustMove)
    local hand = first:getCardIds("h")
    FkTest.setNextReplies(first, { FkTest.ReplyUseSkill("discard_skill", {}, { hand[1], hand[2] }) })
    first.phase = Player.Judge
    room.logic:trigger(fk.EventPhaseStart, first, PhaseData:new { who = first, phase = Player.Judge })
    lu.assertEquals(first:getHandcardNum(), 3)
    lu.assertEquals(room:getCardArea(judge), Card.DiscardPile)
  end)
end

local function privilegeRoom(reply, landlordPair, offer)
  offer = offer or "ziqiao_heg__wu010"
  local prefix = "ziqiao_test__" .. Fk.generals[offer].kingdom .. "_"
  local pair = landlordPair or { prefix .. "1", prefix .. "2" }
  for id = 4, 8 do ClientInstance:removePlayer({ id }) end
  local props = {}
  local room = support.createRoom {
    mode = Modes.landlord, backend = FkTest.createFakeRoom({ 1, 2, 3 }), realSelection = true,
    settings = { disabledGenerals = { "ziqiao_heg__retinue_huweijun" },
      _mode = { generalTimeout = 1, ziqiao_offer_count = 3, [Locked.extraOffersKey] = false,
        [Locked.extraSkillKey] = true, [Locked.retinueKey] = true, [Locked.shareHandKey] = true,
        [Guest.settingKey] = false } },
    configure = function(current)
      -- 唯一的原生客户端坐二号位，接收同伴的起手牌通知，地主可独立托管。
      local shuffle = current.shuffleTable
      function current:shuffleTable(list)
        shuffle(self, list)
        if list == self.players then
          local client = self:getPlayerById(ClientInstance.client:getSelf():getId())
          local seat = table.indexOf(list, client)
          list[2], list[seat] = client, list[2]
        end
      end
      function current:makeGeneralPile()
        self.general_pile = { prefix .. "1", prefix .. "2", offer,
          "ziqiao_test__wei_1", "ziqiao_test__wei_2", "ziqiao_test__wei_3",
          "ziqiao_test__wei_4", "ziqiao_test__wei_5", "ziqiao_test__wei_6" }
      end
      local pick = current.tableRandomPick
      function current:tableRandomPick(pool, count)
        if table.contains(pool, "ziqiao_test__retinue_alpha") then
          lu.assertTrue(table.contains(pool, "ziqiao_heg__retinue_hubaoqi"))
          lu.assertFalse(table.contains(pool, "ziqiao_heg__retinue_xiliang_jingqi"))
          for _, name in ipairs(pool) do
            lu.assertFalse(Commander.isLimitedRetinue(name))
            lu.assertNotEquals(name, "ziqiao_heg__retinue_huweijun")
          end
          return { "ziqiao_test__retinue_alpha" }
        end
        return pick(self, pool, count)
      end
      local notify = current.notifyMoveFocus
      function current:notifyMoveFocus(players, command, timeout)
        local req = self.current_request
        lu.assertNotEquals(command, Locked.extraSkillKey)
        if req and req.command == "CustomDialog" and command == "AskForGeneral" then
          for _, p in ipairs(req.players) do
            props[p.seat] = req.data[p.id].component.model.prop
            if p.seat ~= 1 then
              lu.assertEquals(req.data[p.id].component.url, Selection.redraw_url)
              lu.assertFalse(props[p.seat].extraData.guestIllustrations)
              lu.assertEquals(props[p.seat].extraData.farmerRetinue, "ziqiao_test__retinue_alpha")
              lu.assertFalse(table.contains(props[p.seat].generals, "ziqiao_test__retinue_alpha"))
              lu.assertTrue(props[p.seat].prompt:startsWith("#ZiqiaoChooseFarmerRetinue:::"))
              FkTest.setNextReplies(p, { req.default_reply[p.id] })
            elseif reply then
              lu.assertEquals(req.data[p.id].component.url, Selection.redraw_url)
              FkTest.setNextReplies(p, { reply == "__cancel" and pair or { generals = pair, extraSkill = reply } })
            else
              p.serverplayer:setState(fk.Player_Robot)
            end
          end
        end
        return notify(self, players, command, timeout)
      end
    end,
  }
  if offer == "ziqiao_heg__wu010" then
    lu.assertEquals(props[1].extraData.skillChoices[offer],
      { "ziqiao__skill_wu010_1", "ziqiao__skill_wu010_2", "ziqiao__skill_wu010_3" })
  end
  lu.assertNil(props[1].extraData.farmerRetinue)
  lu.assertNil(props[2].extraData.skillChoices)
  lu.assertNil(props[3].extraData.skillChoices)
  for seat = 1, 3 do
    lu.assertEquals(props[seat].prompt:find("额外兵种：测试翼从·甲", 1, true) ~= nil, seat ~= 1)
  end
  return room, props[1].extraData.skillChoices[offer]
end

function Testlocked_factions:testLandlordSkillEligibility()
  local function eligible(code, index)
    return table.contains(Privileges.eligibleSkills("ziqiao_heg__" .. code), "ziqiao__skill_" .. code .. "_" .. index)
  end
  lu.assertTrue(eligible("jin021", 2)) -- 追诛：轮次技
  lu.assertTrue(eligible("han016", 2)) -- 限定技
  lu.assertTrue(eligible("shu017", 2)) -- 惜别：变更实际副将
  lu.assertTrue(eligible("shu021", 1)) -- 闺秀：另有结束阶段时机
  for _, code in ipairs({ "wei002", "jin009" }) do
    lu.assertFalse(table.contains(Privileges.eligibleSkills("ziqiao_heg__" .. code), "ziqiao__skill_wei002_3"))
  end
  lu.assertEquals(Privileges.eligibleSkills("ziqiao_heg__shuxxx"), { "ziqiao__skill_shuxxx_1" })
  lu.assertFalse(eligible("han004", 1)) -- 滔乱
  lu.assertFalse(eligible("jin045", 2)) -- 飞渡
  lu.assertFalse(eligible("shu021", 2)) -- 勇决
  lu.assertFalse(eligible("jin027", 2)) -- 祸埋：延后移除
  lu.assertFalse(eligible("jin040", 2)) -- 凌夺
  lu.assertFalse(eligible("shuwei052", 1)) -- 谏疏
end

-- 第三槽只提供技能。对应武将牌不在场，不能让实际主副将代为交换。
local function withLandlordSkill(code, index, requests, run)
  local name, id = "ziqiao_heg__" .. code, "ziqiao__skill_" .. code .. "_" .. index
  local room, choices = privilegeRoom({ general = name, skill = id }, nil, name)
  local p, a, b = table.unpack(room.players)
  lu.assertTrue(table.contains(choices, id))
  lu.assertTrue(p:hasSkill(id))
  requests.askToChoice = function() error("第三槽技能不应询问交换武将") end
  SkillTest.withSkillRequests(room, id, requests, function()
    FkTest.runInRoom(function()
      room.current, p.phase = p, Player.Play
      for _, who in ipairs(room.players) do who:revealGeneral(false) end
      run(room, p, a, b, id)
    end)
  end)
end

function Testlocked_factions:testLandlordJishi()
  withLandlordSkill("qun001", 1, {}, function(room, p, target, _, id)
    for _, who in ipairs(room.players) do who:throwAllCards("h") end
    local red = room:printCard("ziqiao__jink", Card.Heart, 3)
    room:obtainCard(p, red, false, fk.ReasonJustMove)
    lu.assertNil(require("packages.ziqiao_hanjin.pkg.ziqiao_generals.util.qun_dying").sourcePosition(p, id))
    room:setPlayerProperty(target, "hp", 0)
    FkTest.setNextReplies(p, { { card = { skill = id, subcards = { red.id } }, targets = { target.id } } })
    room:enterDying { who = target }
    lu.assertEquals(target.hp, 1)
    lu.assertEquals(room:getCardArea(red.id), Card.DiscardPile)
  end)
end

function Testlocked_factions:testLandlordJingchu()
  withLandlordSkill("han047", 2, {
    askToChoosePlayers = function(room) return { room.players[2] } end,
    askToCards = function(_, p) return { p:getCardIds("h")[1] } end,
  }, function(room, p, removed, other)
    local before, theirs = p:getHandcardNum(), other:getHandcardNum()
    room.logic:trigger(fk.CardUseFinished, p, { from = p, card = Fk:cloneCard("ziqiao__slash"), tos = {} })
    lu.assertTrue(removed:isRemoved())
    lu.assertEquals(p:getHandcardNum(), before + 1)
    lu.assertEquals(other:getHandcardNum(), theirs + 1)
  end)
end

function Testlocked_factions:testLandlordTieji()
  withLandlordSkill("wu027", 1, {}, function(room, p, a, b, id)
    a:throwAllCards("h")
    b:throwAllCards("h")
    local hp1, hp2, hand = a.hp, b.hp, p:getCardIds("h")
    room:handleUseCardReply(p, FkTest.ReplyUseSkill(id, { a, b }, { hand[1], hand[2] }))
    lu.assertEquals({ a.hp, b.hp }, { hp1 - 1, hp2 - 1 })
  end)
end

function Testlocked_factions:testLandlordRoundSkill()
  local name, id = "ziqiao_heg__wu100", "ziqiao__skill_wu100_1"
  local room, choices = privilegeRoom({ general = name, skill = id }, nil, name)
  lu.assertEquals(choices, { id })
  local landlord, second, third = table.unpack(room.players)
  local views = 0
  SkillTest.withSkillRequests(room, id, {
    askToSkillInvoke = Util.TrueFunc,
    viewCards = function(_, who, params)
      views = views + 1
      lu.assertIs(who, landlord)
      lu.assertEquals(params.cards, second:getCardIds("h"))
    end,
  }, function()
    FkTest.runInRoom(function()
      for _, p in ipairs({ second, third }) do
        room.current, p.phase = p, Player.Play
        room.logic:trigger(fk.EventPhaseStart, p, PhaseData:new { who = p, phase = Player.Play })
      end
    end)
  end)
  lu.assertEquals(views, 1)
end

function Testlocked_factions:testLandlordDeputySkill()
  local room = privilegeRoom({ general = "ziqiao_heg__wu010", skill = "ziqiao__skill_wu010_3" })
  local p = room.players[1]
  FkTest.runInRoom(function()
    room.current, p.phase, p.hp = p, Player.Start, 1
    room.logic:trigger(fk.EventPhaseStart, p, PhaseData:new { who = p, phase = Player.Start })
    lu.assertTrue(p:hasSkill("ziqiao__skill_wu009_1"))
    lu.assertTrue(p:hasSkill("ziqiao__skill_wu005_1"))
    lu.assertEquals(PairHp.actual_deputy(p), "ziqiao_test__wu_2")
  end)
end

function Testlocked_factions:testLandlordChengzhi()
  local name, id = "ziqiao_heg__shu012", "ziqiao__skill_shu012_3"
  local room, choices = privilegeRoom({ general = name, skill = id }, nil, name)
  lu.assertEquals(choices, { "ziqiao__skill_shu012_1", id })
  local p = room.players[1]
  local guanxing, seen = "ziqiao__skill_shu004_1", 0
  SkillTest.withSkillRequests(room, guanxing, {
    askToSkillInvoke = Util.TrueFunc,
    askToGuanxing = function(_, who, params)
      seen = #params.cards
      return { top = params.cards, bottom = {} }
    end,
  }, function()
    FkTest.runInRoom(function()
      room.current, p.phase = p, Player.Start
      lu.assertTrue(p:hasShownSkill(guanxing .. "_chengzhi"))
      lu.assertNil(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange").skillOwner(p, guanxing .. "_chengzhi"))
      room.logic:trigger(fk.EventPhaseStart, p, PhaseData:new { who = p, phase = Player.Start })
      lu.assertEquals(p.deputyGeneral, "anjiang")
    end)
  end)
  lu.assertEquals(seen, 3)
end

local function checkLandlordGudu(extra, lethal)
  local name, id = "ziqiao_heg__han019", "ziqiao__skill_han019_2"
  local reply = extra and { general = name, skill = id } or "__cancel"
  local pair = { extra and "ziqiao_test__han_1" or name, "ziqiao_test__han_2" }
  local room, choices = privilegeRoom(reply, pair, name)
  lu.assertTrue(table.contains(choices, id))
  local p, target = table.unpack(room.players)
  SkillTest.withSkillRequests(room, id, { askToSkillInvoke = Util.TrueFunc }, function()
    FkTest.runInRoom(function()
      room.current, target.hp = p, lethal and 1 or 2
      if not extra then p:revealGeneral(false) end
      if lethal then
        for _, who in ipairs(room.players) do who:throwAllCards("h") end
      end
      room:recover { who = target, num = 1, recoverBy = target, skillName = "test" }
      lu.assertEquals(target.hp, lethal and 1 or 2)
      lu.assertTrue(p:hasSkill(id))
      local pending = table.find(Status.forPlayer(target), function(s) return s.id == "ziqiao_gudu_pending-turn" end)
      lu.assertStrContains(pending.description, extra and "地主失去额外技能〖蛊毒〗" or "移除发动〖蛊毒〗的武将牌")
      room.logic:trigger(fk.TurnEnd, p, TurnData:new(p, "game_rule", { Player.Start }))
      if lethal then
        lu.assertTrue(target.dead)
        lu.assertTrue(p:hasSkill(id))
        lu.assertEquals(p:getTableMark(Locked.extraSkillKey).skill, id)
      else
        lu.assertEquals(target.hp, 1)
        lu.assertFalse(p:hasSkill(id, true, true))
        lu.assertEquals(p:getMark(Locked.extraSkillKey), 0)
        lu.assertNil(table.find(Status.forPlayer(p), function(s) return s.action == "derivedSkills" end))
      end
      if extra then lu.assertEquals(PairHp.actual_main(p), pair[1])
      else lu.assertNotEquals(PairHp.actual_main(p), name) end
      lu.assertEquals(PairHp.actual_deputy(p), pair[2])
    end)
  end)
end

function Testlocked_factions:testLandlordGudu()
  checkLandlordGudu(true, false)
end

function Testlocked_factions:testLandlordKeepsGuduOnDeath()
  checkLandlordGudu(true, true)
end

function Testlocked_factions:testLandlordPrintedGuduStillRemovesGeneral()
  checkLandlordGudu(false, false)
end

function Testlocked_factions:testLandlordExtraSkillAndFarmerRetinue()
  local room = privilegeRoom({ general = "ziqiao_heg__wu010", skill = "ziqiao__skill_wu010_2" })
  local first, second, third = table.unpack(room.players)
  lu.assertEquals(PairHp.actual_main(first), "ziqiao_test__wu_1")
  lu.assertEquals(PairHp.actual_deputy(first), "ziqiao_test__wu_2")
  lu.assertFalse(table.contains(room.general_pile, "ziqiao_heg__wu010"))
  lu.assertTrue(first:hasSkill("ziqiao__skill_wu010_2"))
  lu.assertFalse(first:hasSkill("ziqiao__skill_wu010_1"))
  lu.assertEquals(#Instances.instances(first), 0)
  -- 陶谦原印为汉，客籍有蜀，另一名统领贺齐为吴。
  local danyang = "ziqiao_heg__retinue_danyang_qingjin"
  lu.assertTrue(table.contains(Guest.guestKingdoms("ziqiao_heg__han055"), "shu"))
  lu.assertTrue(table.contains(Privileges.retinuePool(room, "han"), danyang))
  lu.assertTrue(table.contains(Privileges.retinuePool(room, "wu"), danyang))
  lu.assertFalse(table.contains(Privileges.retinuePool(room, "shu"), danyang))
  for _, p in ipairs({ second, third }) do
    lu.assertEquals(#Instances.instances(p), 1)
    lu.assertEquals(Instances.instances(p)[1].general, "ziqiao_test__retinue_alpha")
    lu.assertTrue(p:hasSkill("ziqiao_test__retinue_skill_a"))
    lu.assertFalse(Commander.hasSoldier(p))
  end
  FkTest.runInRoom(function()
    ClientRoom.run(room, function(players)
      local troop = LtkUI:getGeneralDetail("ziqiao_heg__retinue_suwei_zhongjun")
      lu.assertEquals(troop.skill[1].name, "ziqiao__retinue_skill_suwei_zhongjun")
      lu.assertStrContains(troop.skill[1].description, "其他势力角色回合结束时")
      for i, p in ipairs(players) do
        local state = table.find(Status.forPlayer(p, false), function(s) return s.action == "derivedSkills" end)
        local source = i == 1 and "地主特权·额外技能" or "农民特权·额外兵种"
        lu.assertStrContains(state.skills[1].heading, source)
      end
    end)
    room:setPlayerMark(second, "__heg_general", "ziqiao_test__commander_alpha")
    second:revealGeneral(false)
    third:revealGeneral(false)
    Commander.refreshAvailability(room)
    lu.assertTrue(#Commander.abilitySources(third) > 0)
  end)
end

function Testlocked_factions:testLandlordInvalidSkillReturnsCard()
  local room = privilegeRoom({ general = "ziqiao_heg__wu005", skill = "ziqiao__skill_wu005_2" }, nil, "ziqiao_heg__wu005")
  lu.assertEquals(room.players[1]:getMark(Locked.extraSkillKey), 0)
  lu.assertTrue(table.contains(room.general_pile, "ziqiao_heg__wu005"))
end

function Testlocked_factions:testLandlordCannotReuseMainForExtraSkill()
  local room = privilegeRoom({ general = "ziqiao_heg__wu010", skill = "ziqiao__skill_wu010_1" },
    { "ziqiao_heg__wu010", "ziqiao_test__wu_2" })
  local landlord = room.players[1]
  lu.assertEquals(PairHp.actual_main(landlord), "ziqiao_heg__wu010")
  lu.assertEquals(landlord:getMark(Locked.extraSkillKey), 0)
end

function Testlocked_factions:testLandlordDeclinesExtraSkill()
  local room = privilegeRoom("__cancel")
  lu.assertEquals(room.players[1]:getMark(Locked.extraSkillKey), 0)
  lu.assertTrue(table.contains(room.general_pile, "ziqiao_heg__wu010"))
  lu.assertEquals(#Instances.instances(room.players[2]), 1)
end

function Testlocked_factions:testFarmerHandVisibilityAndRobotExtraSkill()
  local room = privilegeRoom()
  local first, second, third = table.unpack(room.players)
  lu.assertTrue(first:hasSkill("ziqiao__skill_wu010_1"))
  FkTest.runInRoom(function()
    local id = third:getCardIds("h")[1]
    lu.assertItemsEquals(second.card_tracker:getPlayerKnownCards(third, Player.Hand).known_cards, third:getCardIds("h"))
    lu.assertEquals(first.card_tracker:getPlayerKnownCards(third, Player.Hand).known_cards, {})
    local client = ClientInstance:getPlayerById(second.id)
    lu.assertItemsEquals(client.card_tracker:getPlayerKnownCards(third, Player.Hand).known_cards, third:getCardIds("h"))
    lu.assertTrue(second:cardVisible(id))
    lu.assertTrue(third:cardVisible(second:getCardIds("h")[1], nil, true))
    lu.assertFalse(first:cardVisible(id))
    lu.assertFalse(second:cardVisible(first:getCardIds("h")[1]))
    ClientRoom.run(room, function(players, client)
      lu.assertTrue(players[2]:cardVisible(id))
      lu.assertFalse(players[1]:cardVisible(id))
      client.observing = true
      lu.assertFalse(players[2]:cardVisible(id))
    end)
    room:moveCardTo(id, Card.PlayerHand, first, fk.ReasonGive, "", nil, false, third)
    lu.assertFalse(second:cardVisible(id))
    room:moveCardTo(id, Card.PlayerHand, third, fk.ReasonGive, "", nil, false, first)
    lu.assertTrue(second:cardVisible(id))
    lu.assertItemsEquals(second.card_tracker:getPlayerKnownCards(third, Player.Hand).known_cards, third:getCardIds("h"))
  end)
end

function Testlocked_factions:testOptionalLandlordPrivilegesAndWildMarkUse()
  local options = { generalTimeout = 1, [Locked.extraOffersKey] = false,
    [Locked.skillsKey] = false, [Locked.wildMarkKey] = true, [Ban.enabledKey] = true }
  local room = startRoom(3, nil, options, { version = 1, winners = { "wei" }, banned = { "han" } },
    true, Modes.landlord)
  lu.assertEquals(room:getTag("ziqiao_rotation_banned_kingdoms"), {})
  local landlord = room.players[1]
  local initialKingdom = landlord:getMark("__heg_init_kingdom")
  for seat, player in ipairs(room.players) do
    lu.assertFalse(player:hasSkill("m_feiyang"))
    lu.assertFalse(player:hasSkill("m_bahu"))
    lu.assertEquals(player:getMark("@!!wild"), seat == 1 and 1 or 0)
    lu.assertEquals(player:hasSkill("wild_skill&"), seat == 1)
  end
  lu.assertEquals(landlord.maxHp,
    PairHp.max_hp(PairHp.actual_main(landlord), PairHp.actual_deputy(landlord), room) + 1)
  FkTest.runInRoom(function()
    landlord:revealGeneral(false)
    lu.assertEquals(landlord.kingdom, initialKingdom)
    room:setCurrent(landlord)
    landlord.phase = Player.Play
    local count = landlord:getHandcardNum()
    local reply = FkTest.ReplyUseSkill("wild_skill&", {}, {})
    reply.interaction_data = "draw2"
    room:handleUseCardReply(landlord, reply)
    lu.assertEquals(landlord:getHandcardNum(), count + 2)
    lu.assertEquals(landlord:getMark("@!!wild"), 0)
    lu.assertFalse(landlord:hasSkill("wild_skill&"))
  end)
end

function Testlocked_factions:testOpeningKingdomsKeepBothGeneralsHidden()
  for _, mode in ipairs({ Modes.landlord, Modes.twoVsTwo }) do
    local count = Locked.roomSizes[mode]
    local room = startRoom(count, false, {
      generalTimeout = 1, [Locked.openingKingdomKey] = true, [BattleRoyal.settingKey] = true,
    }, nil, true, mode)
    local first, second, third = table.unpack(room.players)
    lu.assertNil(room:getTag("TheFirstToShowRewarded"))
    for _, p in ipairs(room.players) do
      lu.assertEquals(p:getMark("hasShownMainGeneral"), 0)
      lu.assertEquals(p.role, p.kingdom)
    end
    FkTest.runInRoom(function()
      lu.assertFalse(BattleRoyal.shouldEnter(room))
      lu.assertTrue(H.compareKingdomWith(first, third, true))
      local trick = Fk:cloneCard("ziqiao__befriend_attacking")
      lu.assertTrue(first:canUseTo(trick, third))
      lu.assertNotIsTrue(second:canUseTo(trick, mode == Modes.landlord and third or first))
      lu.assertTrue(H.compareKingdomWith(second, mode == Modes.landlord and third or first))
      lu.assertTrue(H.isBigKingdomPlayer(second))
      lu.assertEquals(H.isSmallKingdomPlayer(first), mode == Modes.landlord)
      second:revealGeneral(false)
      lu.assertEquals(room:getTag("TheFirstToShowRewarded"), second.id)
      lu.assertEquals(second:getMark("hasShownMainGeneral"), 1)
      lu.assertEquals(second.deputyGeneral, "anjiang")
      for _, p in ipairs(room.players) do
        p:revealGeneral(true)
        lu.assertEquals(p.kingdom, p:getMark("__heg_init_kingdom"))
      end
    end)
    support.clearRoom()
  end
end

local function installHiddenCard(room, owner, general, deputy)
  room:setPlayerMark(owner, deputy and "__heg_deputy" or "__heg_general", general)
  for _, name in ipairs(Fk.generals[general]:getSkillNameList(true)) do room:addFakeSkill(owner, name) end
end

function Testlocked_factions:testOpeningFormationDoesNotGrowWhenShenpeiReveals()
  local room = startRoom(3, false, {
    generalTimeout = 1, [Locked.openingKingdomKey] = true,
  }, nil, true, Modes.landlord)
  local first, owner, ally = table.unpack(room.players)
  FkTest.runInRoom(function()
    -- 在双暗的农民席位装入审配。明置前两名农民已在同一队列。
    installHiddenCard(room, owner, "ziqiao_heg__qun063")
    local asked, before = 0, { owner:getHandcardNum(), ally:getHandcardNum() }
    SkillTest.withSkillRequests(room, "ziqiao__skill_qun063_2", {
      askToSkillInvoke = function(_, p)
        lu.assertIs(p, owner)
        asked = asked + 1
        return false
      end,
    }, function() room.logic:trigger(fk.GameStart, first, {}) end)
    lu.assertEquals(asked, 1)
    lu.assertEquals(owner.general, "anjiang")
    lu.assertEquals(room:getTag("ziqiao_guian_kingdoms"), owner.kingdom)
    lu.assertTrue(H.inFormationRelation(owner, ally))
    owner:revealGeneral(false)
    lu.assertTrue(owner:hasShownSkill("ziqiao__skill_qun063_2"))
    lu.assertEquals({ owner:getHandcardNum(), ally:getHandcardNum() }, before)
    -- 暂时移出队友后再移回，重新成队才各摸一张。
    room:setCurrent(first)
    local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
    SP.removePlayerThisTurn(room, ally)
    lu.assertEquals(owner:getMark(SP.SHUAIRAN_SIZE), 0)
    room:setPlayerMark(ally, MarkEnum.PlayerRemoved .. "-turn", 0)
    room:setPlayerMark(ally, "@@lure_tiger-turn", 0)
    room.logic:trigger(H.PlayerRemoved, ally, { who = ally })
    lu.assertEquals({ owner:getHandcardNum(), ally:getHandcardNum() }, {before[1] + 1, before[2] + 1})
  end)
end

function Testlocked_factions:testOpeningFormationAndBigKingdomBothOfferRevealOnce()
  local room = startRoom(3, false, {
    generalTimeout = 1, [Locked.openingKingdomKey] = true,
  }, nil, true, Modes.landlord)
  local first, shen, zhang = table.unpack(room.players)
  FkTest.runInRoom(function()
    installHiddenCard(room, shen, "ziqiao_heg__qun063", true)
    installHiddenCard(room, zhang, "ziqiao_heg__qunwei048")
    local offered, chosen = 0, 0
    SkillTest.withSkillRequests(room, "ziqiao__skill_qun063_2", {
      askToSkillInvoke = function(current, p, params, original)
        -- 快速确认后由房间的触发选择层合并引擎的再次确认。
        if not params.prompt then return original(current, p, params) end
        lu.assertIs(p, shen)
        lu.assertEquals(p.deputyGeneral, "anjiang")
        offered = offered + 1
        return true
      end,
    }, function()
      SkillTest.withSkillRequests(room, "ziqiao__skill_qunwei048_2", {
        askToChoosePlayers = function(_, p, params)
          lu.assertIs(p, zhang)
          lu.assertEquals(p.general, "anjiang")
          lu.assertEquals(#params.targets, 2)
          lu.assertFalse(table.contains(params.targets, first))
          chosen = chosen + 1
          return { shen, zhang }
        end,
      }, function() room.logic:trigger(fk.GameStart, first, {}) end)
    end)
    lu.assertEquals({ offered, chosen }, { 1, 1 })
    lu.assertEquals({ shen.general, shen.deputyGeneral }, { "anjiang", "ziqiao_heg__qun063" })
    lu.assertEquals({ zhang.general, zhang.deputyGeneral }, { "ziqiao_heg__qunwei048", "anjiang" })
    lu.assertEquals({ first:getHandcardNum(), shen:getHandcardNum(), zhang:getHandcardNum() }, { 4, 6, 6 })
  end)
end

function Testlocked_factions:testOpeningSkillChoicesInAlternatingTwoVsTwo()
  for _, enabled in ipairs({ false, true }) do
    local room = startRoom(4, true, {
      generalTimeout = 1, [Locked.openingKingdomKey] = enabled,
    }, nil, true, Modes.twoVsTwo)
    local shen, zhang = table.unpack(room.players)
    FkTest.runInRoom(function()
      installHiddenCard(room, shen, "ziqiao_heg__qun063")
      installHiddenCard(room, zhang, "ziqiao_heg__qunwei048", true)
      local asked = 0
      SkillTest.withSkillRequests(room, "ziqiao__skill_qun063_2", {
        askToSkillInvoke = function() error("交错座次未组成队列，不应询问率然") end,
      }, function()
        SkillTest.withSkillRequests(room, "ziqiao__skill_qunwei048_2", {
          askToChoosePlayers = function(_, p, params)
            lu.assertIs(p, zhang)
            lu.assertEquals(#params.targets, 4)
            asked = asked + 1
            return {}
          end,
        }, function() room.logic:trigger(fk.GameStart, shen, {}) end)
      end)
      lu.assertEquals(asked, enabled and 1 or 0)
      lu.assertNil(room:getTag("TheFirstToShowRewarded"))
      lu.assertEquals(zhang.deputyGeneral, "anjiang")
      lu.assertEquals(shen.general, "anjiang")
    end)
    support.clearRoom()
  end
end

function Testlocked_factions:testFourPlayerFormationAndSiege()
  for _, alternate in ipairs({ false, true }) do
    local room = startRoom(4, alternate, nil, nil, true)
    local first, second, third, fourth = table.unpack(room.players)
    local teammate, opponent = alternate and third or second, alternate and second or third
    FkTest.runInRoom(function()
      lu.assertEquals(Hidden.side(first.ai, teammate), "unknown")
      teammate:revealGeneral(false)
      lu.assertEquals(Hidden.side(first.ai, opponent), "enemy")
      for _, player in ipairs(room.players) do player:revealGeneral(false) end
    end)
    lu.assertTrue(H.compareKingdomWith(first, teammate))
    lu.assertTrue(H.compareKingdomWith(opponent, fourth))
    lu.assertTrue(H.compareKingdomWith(first, opponent, true))
    lu.assertEquals(H.inFormationRelation(first, teammate), not alternate)
    lu.assertEquals(H.inSiegeRelation(first, teammate, opponent), alternate)
    local counts = {}
    for _, player in ipairs(room.players) do
      table.insert(counts, player:getHandcardNum())
      lu.assertFalse(player:hasSkill("m_feiyang"))
      lu.assertFalse(player:hasSkill("m_bahu"))
    end
    lu.assertEquals(counts, { 3, 4, 4, 5 })
    support.clearRoom()
  end
end

function Testlocked_factions:testXinjiAppliesOnlyToItsOwnerWithGlobalBattleRoyalOff()
  local room = startRoom(3, nil, { generalTimeout = 1, ziqiao_offer_count = 3 })
  local holder, other = room.players[1], room.players[2]
  local fixture = __dofile("../../../tests/support/skill_test.lua")
  FkTest.runInRoom(function()
    fixture.installDualGenerals(room, holder, {
      main = "ziqiao_heg__han023", deputy = "ziqiao_test__han_2", kingdom = "han",
    })
    H.enterBattleRoyalMode(room)
    lu.assertFalse(BattleRoyal.entered(room))
    lu.assertTrue(BattleRoyal.inBattleRoyal(room, holder))
    lu.assertFalse(BattleRoyal.inBattleRoyal(room, other))
    holder:hideGeneral(false)
    lu.assertFalse(BattleRoyal.inBattleRoyal(room, holder))
  end)
end

function Testlocked_factions:testBattleRoyalRequiresOptIn()
  for _, enabled in ipairs({ false, true }) do
    local settings = { generalTimeout = 1, ziqiao_offer_count = 3 }
    if enabled then settings[BattleRoyal.settingKey] = true end
    local room = startRoom(3, nil, settings)
    local first = room.players[1]
    lu.assertFalse(BattleRoyal.entered(room))
    FkTest.runInRoom(function()
      room.logic:trigger(fk.BeforeTurnStart, first, TurnData:new(first, "game_rule"))
      lu.assertEquals(BattleRoyal.entered(room), enabled)
      if not enabled then H.enterBattleRoyalMode(room) end
    end)
    lu.assertEquals(BattleRoyal.entered(room), enabled)
    lu.assertEquals(first:hasSkill(BattleRoyal.SKILL), enabled)
    lu.assertFalse(first:hasSkill("battle_royal&"))
    support.clearRoom()
  end
end

function Testlocked_factions:testCollectionFactionSettingsAndRotation()
  local modeSettings = {
    generalTimeout = 1, ziqiao_candidate_jin = false, ziqiao_guest_replacement = false, ziqiao_offer_count = 9,
  }
  local room = startRoom(3, nil, modeSettings, {
    version = 1, winners = { "wei" }, banned = { "han" },
  })
  local W = require "ui_emu.preferences"
  local function configuredOffers(settings)
    for _, group in ipairs(W.toQmlData(Fk.game_modes[Modes.locked].ui_settings, { _mode = settings })) do
      for _, field in ipairs(group._children) do
        if field._settingsKey == "ziqiao_offer_count" then return { field.from, field.to, field.value } end
      end
    end
  end
  lu.assertEquals(configuredOffers(modeSettings), { 2, 6, 6 })
  lu.assertEquals(configuredOffers({ ziqiao_faction_ban_enabled = false, ziqiao_offer_count = 3 }), { 2, 6, 3 })
  lu.assertEquals(room:getBanner("ziqiao_candidate_kingdoms"), { "wei", "shu", "wu", "qun", "han" })
  lu.assertEquals(room:getTag("ziqiao_rotation_banned_kingdoms"), { "wei" })
  lu.assertFalse(table.contains(room:getBanner("all_kingdoms"), "wei"))
  lu.assertFalse(table.contains(room:getBanner("all_kingdoms"), "jin"))
  lu.assertFalse(Guest.replacementEnabled(room))
end

function Testlocked_factions:testGuestCandidateCanBeSelectedButCannotBeRedrawn()
  local room = startRoom(3)
  local player = room.players[1]
  local general, deputy, spare = "ziqiao_heg__shu002", "ziqiao_test__wei_1", "ziqiao_test__wei_2"
  local offers = { [player] = { general, deputy } }
  local props, hasRedrawState, picked, kingdoms, fallbacks, redrawn, replacement, reason
  FkTest.setRoomBreakpoint(player, "CustomDialog", function(data)
    props = data.component.model.prop
    hasRedrawState = player.mini_game_data ~= nil
    room:handleUpdateMini(player.id, { player.id, "updatemini", "redraw", "1", general })
    return false
  end)
  FkTest.setNextReplies(player, { { general, deputy } })
  FkTest.runInRoom(function()
    room:setBanner("all_kingdoms", { "wei", "jin" })
    room:setTag(Guest.key, {})
    for _, name in ipairs({ general, deputy, spare }) do table.removeOne(room.disabled_generals, name) end
    room.general_pile = { spare }
    picked, kingdoms, fallbacks = Selection.choose(room, { player }, offers, { [player] = "wei" })
    redrawn, replacement, reason = Selection.applyRedraw(room, player, offers, { general })
  end)
  lu.assertTrue(Guest.isGuest(room, general))
  lu.assertTrue(props.extraData.guestIllustrations)
  lu.assertEquals(props.extraData.guestFactions[general], Guest.guestKingdoms(general))
  lu.assertEquals(props.extraData.guests, {})
  lu.assertFalse(hasRedrawState)
  lu.assertFalse(redrawn)
  lu.assertNil(replacement)
  lu.assertEquals(reason, "redraw_disabled")
  lu.assertEquals(offers[player], { general, deputy })
  lu.assertEquals(room.general_pile, { spare })
  lu.assertEquals(picked[player], { general, deputy })
  lu.assertEquals(kingdoms[player], "wei")
  lu.assertEquals(fallbacks, {})
  lu.assertEquals(room:getTag("ziqiao_guest_redraws_v1"), {})
end

function Testlocked_factions:testClientConversionRespectsAssignment()
  startRoom(3)
  local client = Fk:getBoardGame(Modes.locked).client_klass:new({ notifyUI = function() end })
  client.settings = { gameMode = Modes.locked }
  client.disabled_packs, client.disabled_generals = {}, {}
  local prior = ClientInstance
  ClientInstance = client
  local ok, err = pcall(function()
    local general, alternative = "ziqiao_heg__wei002", "ziqiao_heg__jin009"
    lu.assertTrue(table.contains(LtkUI:getSameGenerals(general), alternative))
    client:notifyUI("CustomDialog", {
      component = { model = { prop = { extraData = { locked = true, pairing = { [general] = {} } } } } },
    })
    lu.assertFalse(table.contains(LtkUI:getSameGenerals(general), alternative))
    client:notifyUI("CustomDialog", { component = { model = { prop = {
      extraData = { locked = true, pairing = { [general] = {}, [alternative] = {} } },
    } } } })
    lu.assertTrue(table.contains(LtkUI:getSameGenerals(general), alternative))
  end)
  ClientInstance = prior
  assert(ok, err)
end

local function startHumanVsAI(humanCount, robotCount, noReply, compensation)
  local defaults, luckPrompts = {}, {}
  local count = humanCount + robotCount
  local ids = {}
  for id = 1, count do table.insert(ids, id) end
  local backend = FkTest.createFakeRoom(ids)
  for id = count + 1, 8 do ClientInstance:removePlayer({ id }) end
  for id = 1, count do
    local player = backend:getPlayers():at(id - 1)
    if id > 8 then ClientInstance:addPlayer({ player:getId(), player:getScreenName(), player:getAvatar(), true, 0 }) end
    if id > humanCount then player:setState(fk.Player_Robot) end
  end

  local room = support.createRoom {
    mode = Modes.humanVsAI, backend = backend, realSelection = true,
    settings = { luckTime = 5, _mode = {
      ziqiao_offer_count = 2, generalTimeout = 1, [FaqRules.seatLuckSetting] = compensation,
      [Locked.openingKingdomKey] = true, -- 其他模式遗留的开关不得影响人机对抗。
    } },
    configure = function(current)
      local notify = current.notifyMoveFocus
      function current:notifyMoveFocus(players, command, timeout)
        local req = self.current_request
        if command == "AskForGeneral" and req and req.command == "CustomDialog" then
          for _, player in ipairs(req.players) do
            local prop = req.data[player.id].component.model.prop
            lu.assertTrue(prop.prompt:startsWith("#ZiqiaoChooseLockedKingdom:::"))
            lu.assertEquals(#prop.generals, 2)
            for _, name in ipairs(prop.generals) do lu.assertNil(Hermit.code(name)) end
            defaults[player.id] = req.default_reply[player.id]
            if not noReply and player.serverplayer:getState() ~= fk.Player_Robot then
              FkTest.setNextReplies(player, { req.default_reply[player.id] })
            end
          end
        elseif command == "AskForLuckCard" then
          for _, player in ipairs(req.players) do
            luckPrompts[player.seat] = req.data[player.id][2]
          end
        end
        return notify(self, players, command, timeout)
      end
    end,
  }
  local clans = {}
  for _, player in ipairs(room.players) do
    local assigned = player:getMark("__heg_init_kingdom")
    lu.assertTrue(Ban.isKnown(assigned))
    local main, deputy = PairHp.actual_main(player), PairHp.actual_deputy(player)
    lu.assertTrue(Selection.canPair(room, main, deputy, assigned, player))
    if noReply and player.serverplayer:getState() ~= fk.Player_Robot then
      lu.assertEquals({ main, deputy }, defaults[player.id])
    end
    lu.assertEquals(player.kingdom, "unknown")
    lu.assertFalse(player:hasSkill("m_feiyang", true))
    lu.assertFalse(player:hasSkill("m_bahu", true))
    lu.assertEquals(player:getHandcardNum(), 4)
    local clan = clans[assigned] or { humans = 0, robots = 0 }
    local kind = player.serverplayer:getState() == fk.Player_Robot and "robots" or "humans"
    clan[kind] = clan[kind] + 1
    clans[assigned] = clan
  end
  local humans, robots = {}, {}
  for _, clan in pairs(clans) do
    lu.assertTrue(clan.humans == 0 or clan.robots == 0)
    if clan.humans > 0 then table.insert(humans, clan.humans) end
    if clan.robots > 0 then table.insert(robots, clan.robots) end
  end
  table.sort(humans)
  table.sort(robots)
  lu.assertEquals(#room:getBanner("all_kingdoms"), #humans + #robots)
  return room, humans, robots, luckPrompts
end

function Testlocked_factions:testHumanVsAISeatLuck()
  local _, _, _, prompts = startHumanVsAI(7, 1, false, FaqRules.seatLuckCard)
  lu.assertEquals(prompts, { [7] = "#AskForLuckCard:::1", [8] = "#AskForLuckCard:::1" })
end

function Testlocked_factions:testFarmerDianhou()
  local room = startRoom(3, nil, { generalTimeout = 1, [Locked.dianhouKey] = true }, nil, true, Modes.landlord)
  FkTest.runInRoom(function()
    room.logic:trigger(fk.GameStart, room.players[1], {})
    for _, player in ipairs(room.players) do
      lu.assertEquals(player:getMark(Dianhou.mark), player.seat == 1 and 0 or 1)
      lu.assertEquals(player:hasSkill(Dianhou.skill), player.seat ~= 1)
    end
  end)
end

function Testlocked_factions:testHumanVsAISeatDianhou()
  local room, _, _, prompts = startHumanVsAI(4, 4, false, FaqRules.seatDianhou)
  lu.assertEquals(prompts, {})
  FkTest.runInRoom(function()
    room.logic:trigger(fk.GameStart, room.players[1], {})
    for _, player in ipairs(room.players) do
      lu.assertEquals(player:getMark(Dianhou.mark), player.seat >= 7 and 1 or 0)
    end
  end)
end

function Testlocked_factions:testLandlordTwoSlotsSkipAllHermitsOnTimeout()
  local room = startRoom(3, nil, { ziqiao_offer_count = 2, generalTimeout = 1,
      [Locked.extraOffersKey] = false, [Locked.extraSkillKey] = true },
    nil, nil, Modes.landlord, true)
  lu.assertEquals(room.players[1]:getMark(Locked.extraSkillKey), 0)
end

function Testlocked_factions:testTwoVsTwoTwoSlotsSkipAllHermitsOnTimeout()
  startRoom(4, nil, { ziqiao_offer_count = 2, generalTimeout = 1 }, nil, nil, Modes.twoVsTwo, true)
end

function Testlocked_factions:testHumanVsAITwoSlotsSkipAllHermitsOnTimeout()
  startHumanVsAI(2, 2, true)
end

function Testlocked_factions:testHumanVsAIEqualFactionsExceedNormalCapWithoutTurningWild()
  local room, humans, robots, prompts = startHumanVsAI(5, 5)
  lu.assertEquals(prompts, {})
  lu.assertEquals(humans, { 5 })
  lu.assertEquals(robots, { 5 })
  lu.assertTrue(room:getBanner("ziqiao_wild_generals_banned"))
  for _, name in ipairs(room.general_pile) do
    lu.assertNotEquals(Fk.generals[name].kingdom, "wild")
  end
  FkTest.runInRoom(function()
    local hidden = room.players[#room.players]
    for i = 1, #room.players - 1 do
      local p = room.players[i]
      p:revealGeneral(true, true)
      lu.assertEquals(p.kingdom, p:getMark("__heg_init_kingdom"))
    end
    local ally = table.find(room.players, function(p) return p ~= hidden and p.kingdom == hidden:getMark("__heg_init_kingdom") end)
    lu.assertTrue(H.compareExpectedKingdomWith(hidden, ally))
    hidden:revealGeneral(false, true)
    lu.assertEquals(hidden.kingdom, hidden:getMark("__heg_init_kingdom"))
  end)
end

function Testlocked_factions:testFourPlayerNormalGameReportsWildExclusiveGeneralBan()
  local ids = { 1, 2, 3, 4 }
  for id = 5, 8 do ClientInstance:removePlayer({ id }) end
  local logs = {}
  local room = support.createRoom {
    mode = Modes.collection,
    backend = FkTest.createFakeRoom(ids),
    realSelection = true,
    settings = {
      ziqiao_wild_count = 4,
      _mode = { generalTimeout = 1 },
    },
    configure = function(current)
      local sendLog = current.sendLog
      function current:sendLog(log, ...)
        table.insert(logs, log)
        return sendLog(self, log, ...)
      end
    end,
  }
  local banLog = table.find(logs, function(entry)
    return entry.type == "#ZiqiaoFactionBan" or entry.type == "#ZiqiaoFactionBanNoWild"
  end)
  lu.assertNotNil(banLog)
  lu.assertEquals(banLog.type, "#ZiqiaoFactionBanNoWild")
  lu.assertTrue(room:getBanner("ziqiao_wild_generals_banned"))
  lu.assertTrue(Selection.prompt(room):startsWith("#ZiqiaoChooseGeneralsBansNoWild:::"))
  for _, name in ipairs(room.general_pile) do
    lu.assertNotEquals(Fk.generals[name].kingdom, "wild")
  end
  for _, player in ipairs(room.players) do
    lu.assertNotEquals(Fk.generals[player:getMark("__heg_general")].kingdom, "wild")
    lu.assertNotEquals(Fk.generals[player:getMark("__heg_deputy")].kingdom, "wild")
  end
end

function Testlocked_factions:testHumanVsAIKeepsSingleExtraRobotTogether()
  local _, humans, robots = startHumanVsAI(2, 3)
  lu.assertEquals(humans, { 2 })
  lu.assertEquals(robots, { 3 })
end

function Testlocked_factions:testHumanVsAISplitsMoreNumerousHumans()
  local _, humans, robots = startHumanVsAI(2, 1)
  lu.assertEquals(humans, { 1, 1 })
  lu.assertEquals(robots, { 1 })
end

function Testlocked_factions:testHumanVsAISplitsMoreNumerousRobots()
  local room, humans, robots = startHumanVsAI(2, 5)
  local bots = table.filter(room.players, function(p) return p.serverplayer:getState() == fk.Player_Robot end)
  local robot, other = bots[1], bots[2]
  local human = table.find(room.players, function(p) return not table.contains(bots, p) end)
  lu.assertEquals(Hidden.side(robot.ai, other), "unknown")
  human.serverplayer:setState(fk.Player_Trust)
  lu.assertEquals(Hidden.side(robot.ai, human), "enemy")
  other.serverplayer:setState(fk.Player_Online)
  lu.assertEquals(Hidden.side(robot.ai, other), "unknown")
  lu.assertEquals(humans, { 2 })
  lu.assertEquals(robots, { 2, 3 })
end

function Testlocked_factions:testHumanVsAIRejectsMissingRobotSide()
  for id = 3, 8 do ClientInstance:removePlayer({ id }) end
  local room, message
  local ok = pcall(support.createRoom, {
    mode = Modes.locked, backend = FkTest.createFakeRoom({ 1, 2 }), realSelection = true,
    settings = { _mode = { [Locked.ruleKey] = Locked.humanVsAI } },
    configure = function(current)
      room = current
      local original = room.sendLog
      function current:sendLog(log, ...)
        if log.type == "#ZiqiaoLockedMissingHumanOrRobot" then message = log end
        return original(self, log, ...)
      end
    end,
  })
  lu.assertFalse(ok)
  lu.assertNotNil(message)
  lu.assertTrue(room.game_finished)
end

return { name = "locked_factions" }
