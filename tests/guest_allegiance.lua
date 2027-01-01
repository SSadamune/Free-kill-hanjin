local support = __dofile("../../../tests/support/hegemony.lua")
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Pool = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_pool"
local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local ZiqiaoClient = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local PARTIAL = "ziqiao_test__guest_partial"

Testziqiao_guest_allegiance = {
  setup = function()
    -- Load the independent content only when this suite runs so its global
    -- registrations do not leak into earlier suites of the combined file.
    __dofile("../../../tests/support/guest_allegiance_content.lua")
  end,
  tearDown = support.clearRoom,
}

local function forcedBackend(winners)
  -- The test client is created for eight seats; keep rooms at that size and
  -- exercise the four-player path through the pure version plan instead.
  local backend = FkTest.createFakeRoom({ 1, 2, 3, 4, 5, 6, 7, 8 })
  -- Use the two previous winners to make this room's bans deterministic.
  backend._session_data = json.encode {
    ziqiao_faction_ban_v1 = { version = 1, winners = winners or { "wei", "shu" }, banned = {} },
  }
  return backend
end

local function create(options)
  options = options or {}
  options.mode = options.mode or "ziqiao_heg_mode"
  options.realSelection = true
  options.backend = options.backend or forcedBackend()
  options.settings = options.settings or {}
  options.settings.ziqiao_wild_count = options.settings.ziqiao_wild_count or 0
  return support.createRoom(options)
end

local function purePlan(playerCount, names, wildCount, previous, opts)
  return Versions.planPool(playerCount, names, previous, wildCount, function(list, n)
    return table.slice(list, 1, n + 1)
  end, function(name) return Fk.generals[name] end, opts)
end

local function contentNames()
  local names = {}
  for _, pack in ipairs({ Fk.packages.ziqiao_test_content, Fk.packages.ziqiao_test_guest_content }) do
    for _, general in ipairs(pack.generals) do table.insert(names, general.name) end
  end
  return names
end

function Testziqiao_guest_allegiance:testGuestToggleExcludesGuestOnlyGeneralsInBothModes()
  local name = "ziqiao_test__guest_dual_1"
  for _, mode in ipairs({ "ziqiao_heg_mode", "ziqiao_free_mode" }) do
    local room = create { mode = mode, settings = { ziqiao_guest_replacement = false } }
    lu.assertEquals(room:getBanner("all_kingdoms"), { "wu", "qun", "han", "jin" })
    lu.assertNil(Guest.factionsOf(room, name))
    lu.assertTrue(table.contains(room.disabled_generals, name))
    lu.assertFalse(table.contains(room.general_pile, name))
    lu.assertEquals(room:getTag(Guest.guest_key), {})
    support.clearRoom()
  end
end

function Testziqiao_guest_allegiance:testGuestResolutionOrder()
  local allowed = { "wu", "qun", "han", "jin" }
  local mixed = Guest.resolve(PARTIAL, allowed)
  lu.assertEquals(mixed.source, "mixed")
  lu.assertEquals(mixed.kingdoms, { "wu", "qun" })
  lu.assertEquals(mixed.guestKingdoms, { "qun" })
  lu.assertEquals(Guest.resolve(PARTIAL, allowed, false).kingdoms, { "wu" })
  lu.assertEquals(Guest.resolve(PARTIAL, { "wei", "wu", "qun" }).kingdoms, { "wei", "wu" })
  lu.assertEquals(Guest.resolve(PARTIAL, { "wu", "han" }).kingdoms, { "wu" })
  local guest = Guest.resolve("ziqiao_test__guest_dual_1", allowed)
  lu.assertEquals(guest.source, "guest")
  lu.assertEquals(guest.kingdoms, { "han" })
  lu.assertNil(Guest.resolve("ziqiao_test__guest_banned", allowed))
  lu.assertNil(Guest.resolve("ziqiao_test__wei_1", { "wu", "qun" }))
end

function Testziqiao_guest_allegiance:testMixedGeneralCanPairButCannotRedraw()
  local room = create {}
  local name = "ziqiao_test__guest_partial"
  local allowed = { "wu", "qun", "han" }
  local map = {}
  for _, g in ipairs({name, "ziqiao_test__wu_1", "ziqiao_test__qun_1"}) do map[g] = Guest.resolve(g, allowed) end
  Guest.store(room, map)
  lu.assertEquals(Guest.pairKingdoms(room, name, "ziqiao_test__wu_1"), { "wu" })
  lu.assertEquals(Guest.pairKingdoms(room, name, "ziqiao_test__qun_1"), { "qun" })
  lu.assertEquals(Guest.redrawCandidates(room, {name, "ziqiao_test__wu_1"}), {})
  lu.assertFalse(Guest.canRedraw(room, name), "仍有可用原有主势力的多势力武将不提供重抽")
  Guest.recordEntry(room, name, "wu")
  lu.assertFalse(Guest.enteredAsGuest(room, name))
  Guest.recordEntry(room, name, "qun")
  lu.assertTrue(Guest.enteredAsGuest(room, name))
  lu.assertNil(room:getBanner("ziqiao_entered_guest_generals_v1"))
  Guest.recordEntry(room, name, "wu")
  lu.assertFalse(Guest.enteredAsGuest(room, name))
end

function Testziqiao_guest_allegiance:testThreePrintedFactionsResolveInOrder()
  local name = "ziqiao_heg__weishujin028"
  local g = assert(Fk.generals[name])
  lu.assertEquals(g.ziqiaoKingdoms, {"wei","shu","jin"})
  lu.assertEquals(Guest.resolve(name, {"wei","shu","jin"}).kingdoms, {"wei","shu","jin"})
  lu.assertEquals(Guest.resolve(name, {"wei","jin"}).kingdoms, {"wei","jin"})
end

function Testziqiao_guest_allegiance:testDisplayCardFactionsUsesOnlyAvailableKingdoms()
  local client = ZiqiaoClient:new(ClientInstance.client)
  client.settings = { gameMode = "ziqiao_heg_mode" }
  client.banners.all_kingdoms = { "han", "shu", "qun" }
  local factions = client:displayCardFactions()
  lu.assertEquals(factions.ziqiao_heg__wei024, { "han", "shu" })
  lu.assertEquals(factions.ziqiao_heg__qunwei048, { "qun" })
  client.banners.all_kingdoms = { "jin" }
  lu.assertNil(client:displayCardFactions().ziqiao_test__wild_2,
    "野心家牌仍按野势力绘制，不映射为效忠势力")
end

function Testziqiao_guest_allegiance:testRoomBorderFactionsFollowBansAndReplacement()
  local client = ZiqiaoClient:new(ClientInstance.client)
  client.settings = { gameMode = "ziqiao_heg_mode" }
  local name = "ziqiao_heg__hanjin058" -- 呼延氏：主势力汉、晋，客籍蜀、群
  lu.assertNil(client:displayCardFactions()[name])
  for _, case in ipairs({
    { true,  { "han", "jin", "shu", "qun" }, { "han", "jin" } },
    { true,  { "han", "shu", "qun" },        { "han", "shu", "qun" } },
    { true,  { "han", "shu" },               { "han", "shu" } },
    { false, { "han", "shu", "qun" },        { "han" } },
    { true,  { "shu", "qun" },               { "shu", "qun" } },
    { false, { "shu", "qun" },               {} },
    { true,  { "wei", "wu" },                {} },
  }) do
    client.settings.ziqiao_guest_replacement = case[1]
    client.banners.all_kingdoms = case[2]
    lu.assertEquals(client:displayCardFactions()[name], case[3])
  end
end

function Testziqiao_guest_allegiance:testGuestPortraitUsesPublicRoomSetting()
  local client = ZiqiaoClient:new(ClientInstance.client)
  lu.assertFalse(client:guestIllustrationsEnabled())
  client.settings = { gameMode = "ziqiao_heg_mode" }
  lu.assertTrue(client:guestIllustrationsEnabled())
  lu.assertEquals(client:guestCardFactions(), {})
  client.banners.all_kingdoms = { "shu", "wu", "qun", "han" }
  lu.assertNil(client:guestCardFactions().ziqiao_heg__shu001)
  lu.assertNil(client:guestCardFactions().ziqiao_heg__wu010)
  lu.assertEquals(client:guestCardFactions()[PARTIAL], { "wu", "qun" })
  client.banners.all_kingdoms = { "qun", "han", "jin" }
  local factions = client:guestCardFactions()
  lu.assertEquals(factions.ziqiao_heg__shu001, { "han", "qun", "wei", "wu" })
  lu.assertEquals(factions.ziqiao_heg__wu010, { "qun", "han" })
  lu.assertNil(factions.ziqiao_heg__han001)
  lu.assertNil(factions.ziqiao_heg__han014)
  lu.assertEquals(factions.ziqiao_test__guest_partial, { "qun" })
  client.settings.ziqiao_guest_replacement = false
  lu.assertFalse(client:guestIllustrationsEnabled())
  lu.assertEquals(client:guestCardFactions(), {})
end

function Testziqiao_guest_allegiance:testSkillGeneralPopupKeepsUtilityReplyModel()
  local room = create {}
  local client = ZiqiaoClient:new(ClientInstance.client)
  local component = {
    url = "packages/utility/qml/ChooseGeneralsAndChoiceBox.qml",
    model = {
      url = "packages/utility/qml/models/ChooseGeneralsAndChoiceModel.qml",
      prop = { cards = { "ziqiao_heg__han001" }, min = 1, max = 1 },
    },
  }
  local command, data
  client.client = {
    notifyUI = function(_, name, payload) command, data = name, payload end,
  }
  for _, path in ipairs({
    "packages/utility/qml/ChooseGeneralsAndChoiceBox.qml",
    "packages/hegemony/qml/KnownBothBox.qml",
  }) do
    component.url = path
    FkTest.runInRoom(function()
      client:notifyUI("CustomDialog", { component = component })
    end)
    lu.assertEquals(command, "CustomDialog")
    lu.assertEquals(data.component.url, "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoGeneralChoiceBox.qml")
    lu.assertEquals(data.component.model.url, "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoGeneralChoicesModel.qml")
    lu.assertIs(data.component.model.prop, component.model.prop)
    lu.assertEquals(component.model.url, "packages/utility/qml/models/ChooseGeneralsAndChoiceModel.qml")
    lu.assertEquals(component.url, path)
  end
  support.clearRoom()
end

function Testziqiao_guest_allegiance:testVirtualCardPictureUsesFormalHanjinId()
  local client = ZiqiaoClient:new(ClientInstance.client)
  lu.assertEquals(client:virtualCardPicture("slash"), "ziqiao__slash")
  lu.assertEquals(client:virtualCardPicture("ziqiao__thunder__slash"), "ziqiao__thunder__slash")
  lu.assertEquals(client:virtualCardPicture("unknown"), "unknown")
end

function Testziqiao_guest_allegiance:testOpeningPortraitsFollowRoomSettingWithoutGuestCandidates()
  local zhuJun = "ziqiao_heg__han014"
  local offers = { zhuJun, "ziqiao_test__han_1" }
  for _, enabled in ipairs({ true, false }) do
    local room = create { settings = { ziqiao_guest_replacement = enabled } }
    FkTest.runInRoom(function()
      local component = Selection.askData(room, offers).component
      local extra = component.model.prop.extraData
      lu.assertEquals(extra.guestIllustrations, enabled)
      lu.assertEquals(extra.guests, {})
      lu.assertNil(extra.guestFactions[zhuJun])
      lu.assertEquals(Guest.factionsOf(room, zhuJun).source, "original")
      lu.assertEquals(extra.ascensions, {})
      lu.assertEquals(component.url, enabled and Selection.redraw_url or Selection.choose_url)
      lu.assertEquals(component.model.name, "ChooseGeneralModel")
    end)
    support.clearRoom()
  end
end

function Testziqiao_guest_allegiance:testGuestCatalogUsesRegisteredGeneralsInSelectedPackage()
  local name = "ziqiao_heg__han001"
  local pack = Fk.generals[name].package.name
  local guests = Guest.registeredInPackage(pack)
  lu.assertEquals(guests[name], { "qun", "wei" })
  lu.assertEquals(guests.ziqiao_heg__wei013, { "han" })
  lu.assertEquals(guests.ziqiao_heg__qun001, { "wei", "shu", "wu", "han" })
  lu.assertNil(guests.ziqiao_heg__han003)
  local catalog = Guest.registeredInPackage("ziqiao_zhenshi")
  lu.assertNil(catalog[name])
  local zhenShiGuests = {}
  for id, factions in pairs(catalog) do
    local general = Fk.generals[id]
    lu.assertEquals(general.package.name, "ziqiao_zhenshi")
    if general.prefix == "ziqiao_prefix_zhen" or general.prefix == "ziqiao_prefix_shi" then
      zhenShiGuests[id] = factions
    end
  end
  lu.assertEquals(zhenShiGuests, {
    ziqiao_heg__wei032 = { "jin" },
    ziqiao_heg__shu012 = { "wei" },
    ziqiao_heg__shu018b = { "wu" },
    ziqiao_heg__qun011 = { "wu" },
    ziqiao_heg__qun081 = { "han" },
    ziqiao_heg__wei023 = { "qun" },
    ziqiao_heg__shu019 = { "qun" },
    ziqiao_heg__wu010 = { "qun", "han" },
    ziqiao_heg__qun006 = { "han" },
  })
  for general, factions in pairs(guests) do
    lu.assertEquals(Fk.generals[general].package.name, pack)
    lu.assertEquals(factions, Guest.guestKingdoms(general))
  end
end

function Testziqiao_guest_allegiance:testSunCeUsesAllowedGuestFactionWhenWuIsBanned()
  local sunCe, zhuJun = "ziqiao_heg__wu010", "ziqiao_heg__han014"
  local qun = "ziqiao_test__qun_1"
  for _, enabled in ipairs({ true, false }) do
    local room = create {
      backend = forcedBackend({ "wu", "qun" }),
      settings = { ziqiao_guest_replacement = enabled },
    }
    lu.assertEquals(room:getBanner("ziqiao_banned_kingdoms"), { "wu", "qun" })
    -- 禁选结果在发框前确定。入选的孙策之后可能因隐士重铸而变为不可用。
    lu.assertEquals(table.contains(room:getTag("ziqiao_excluded_generals"), sunCe), not enabled)
    lu.assertEquals(table.contains(room.disabled_generals, sunCe), not enabled or Discard.contains(room, sunCe))
    local entry = room:getTag(Guest.key)[sunCe]
    if enabled then
      lu.assertEquals(entry.source, "guest")
      lu.assertEquals(entry.kingdoms, { "han" })
      FkTest.runInRoom(function()
        local offers = { sunCe, zhuJun, qun }
        local extra = Selection.askData(room, offers).component.model.prop.extraData
        lu.assertEquals(extra.guestFactions[sunCe], { "qun", "han" })
        lu.assertEquals(extra.guests, { sunCe, qun })
        lu.assertEquals(Guest.pairKingdoms(room, sunCe, zhuJun), { "han" })
        lu.assertEquals(Guest.pairKingdoms(room, sunCe, qun), {})
      end)
    else
      lu.assertNil(entry)
    end
    support.clearRoom()
  end
end

function Testziqiao_guest_allegiance:testPairingUsesResolvedGuestFactions()
  local room = create {}
  local entry = Guest.factionsOf(room, "ziqiao_test__guest_dual_1")
  lu.assertEquals(entry.source, "guest")
  lu.assertEquals(entry.kingdoms, { "han" })
  lu.assertTrue(#Guest.pairKingdoms(room, "ziqiao_test__guest_dual_1", "ziqiao_test__han_1") > 0)
  lu.assertEquals(#Guest.pairKingdoms(room, "ziqiao_test__guest_dual_1", "ziqiao_test__wu_1"), 0)
  -- A wild main general may pair with any allowed deputy; a wild deputy may not.
  local wild = room:getTag("ziqiao_wild_kept_originals_v1")
  if #wild > 0 then
    lu.assertTrue(#Guest.pairKingdoms(room, wild[1], "ziqiao_test__han_1") > 0)
    lu.assertEquals(#Guest.pairKingdoms(room, "ziqiao_test__han_1", wild[1]), 0)
  end
end

function Testziqiao_guest_allegiance:testWildMainPairingDoesNotDependOnGlobalCanUseState()
  local room = create { settings = { ziqiao_wild_count = 1 } }
  local wild, normal = "ziqiao_test__wild_1", "ziqiao_test__wei_1"
  FkTest.runInRoom(function()
    Guest.ensure(room, { wild, normal })
    local oldCanUse = Fk.canUseGeneral
    Fk.canUseGeneral = function() return false end
    local names, pairing = Selection.pairing(room, { wild, normal })
    local extra = Selection.askData(room, { wild, normal }).component.model.prop.extraData
    local offers = { wild, "ziqiao_test__wei_2", normal }
    local selected = Selection.validate(room, offers, { wild, normal })
    Fk.canUseGeneral = oldCanUse
    lu.assertFalse(selected.fallback)
    lu.assertEquals(selected.deputy, normal)
    lu.assertTrue(table.contains(names, wild), "已发放的野心家候选必须保留在配将表中")
    lu.assertTrue(table.contains(pairing[wild] or {}, normal), "野心家主将必须保留合法副将")
    lu.assertTrue(extra.wild[wild], "客户端必须识别野心家只能作主将")
  end)
end

function Testziqiao_guest_allegiance:testGuestOnlyFactionDoesNotEnterPreBanSet()
  -- Four printed kingdoms; the guest-only Han/Jin factions must not create the
  -- fifth/sixth pre-ban kingdom and trigger bans while the question is pending.
  local names = {
    "ziqiao_test__wei_1", "ziqiao_test__shu_1", "ziqiao_test__wu_1",
    "ziqiao_test__qun_1", "ziqiao_test__guest_dual_1",
  }
  local plan = purePlan(8, names, 0, nil, {
    candidates = { "wei", "shu", "wu", "qun" }, limit = 4,
  })
  lu.assertEquals(plan.banned, {})
  lu.assertEquals(#plan.allowed, 4)
  lu.assertTrue(table.contains(plan.kept, "ziqiao_test__guest_dual_1"))
end

function Testziqiao_guest_allegiance:testCandidateSetDoesNotDependOnPoolAndCanBeGuestOnly()
  local names = { "ziqiao_test__guest_dual_1" }
  local guestPlan = purePlan(5, names, 0, nil, { candidates = { "han" }, limit = 1 })
  lu.assertEquals(guestPlan.allowed, { "han" })
  lu.assertTrue(table.contains(guestPlan.kept, "ziqiao_test__guest_dual_1"))
  -- A candidate kingdom with no general at all is still a valid candidate set;
  -- it simply contributes no general to the pool.
  local emptyPlan = purePlan(5, names, 0, nil, { candidates = { "jin" }, limit = 1 })
  lu.assertEquals(emptyPlan.allowed, { "jin" })
  lu.assertEquals(emptyPlan.kept, {})
  lu.assertFalse(table.contains(emptyPlan.kept, "ziqiao_test__guest_dual_1"))
end

function Testziqiao_guest_allegiance:testAllegianceVersionOutsideCandidatesIsExcluded()
  create {}
  local plan = purePlan(5, { "ziqiao_test__wild_1" }, 0, nil, {
    candidates = { "han" }, limit = 1,
  })
  lu.assertFalse(table.contains(plan.kept, "ziqiao_test__loyal_1"))
  lu.assertTrue(table.contains(plan.excluded, "ziqiao_test__loyal_1"))
end

function Testziqiao_guest_allegiance:testFourPlayersReplaceEveryWildOriginal()
  local names = contentNames()
  local previous = { winners = { "wei", "shu" }, banned = {} }
  local plan = purePlan(4, names, 0, previous)
  lu.assertEquals(plan.wild_kept, {})
  local kept = {}
  for _, name in ipairs(plan.kept) do
    kept[name] = true
    lu.assertNotEquals(Fk.generals[name].kingdom, "wild", "Four players must not keep a wild original")
  end
  -- Registered loyalty versions replace the originals even when the cap is 0.
  lu.assertTrue(kept["ziqiao_test__loyal_2"])
  lu.assertNil(kept["ziqiao_test__loyal_1"]) -- wei banned
  lu.assertNil(kept["ziqiao_test__loyal_5"]) -- wei/shu banned
  lu.assertNil(kept["ziqiao_test__wild_1"])
  local stub = {
    getTag = function() return nil end,
    getBanner = function() return plan.allowed end,
    getSettings = function() return nil end,
  }
  local built = Pool.resolve(stub, plan)
  for _, name in ipairs(built.names) do
    lu.assertNotEquals(Fk.generals[name].kingdom, "wild")
  end
  lu.assertTrue(table.contains(built.names, "ziqiao_test__loyal_2"))
end

function Testziqiao_guest_allegiance:testFivePlayersCapKeepsOnlySelectedOriginals()
  local names = contentNames()
  local previous = { winners = { "wei", "shu" }, banned = {} }
  local plan = purePlan(5, names, 1, previous)
  lu.assertEquals(#plan.wild_kept, 1)
  lu.assertEquals(Fk.generals[plan.wild_kept[1]].kingdom, "wild")
  local kept = {}
  for _, name in ipairs(plan.kept) do kept[name] = true end
  -- Every non-kept original is replaced by its registered loyalty version, and
  -- every loyalty version entering the pool is unique.
  local seen = {}
  for _, name in ipairs(plan.kept) do
    if Versions.is_loyalty(name) then
      lu.assertNil(seen[name], "Duplicate allegiance version")
      seen[name] = true
    end
  end
  lu.assertNil(kept["ziqiao_test__loyal_5"]) -- both factions banned
  lu.assertNil(kept["ziqiao_test__loyal_1"]) -- wei banned
  lu.assertTrue(kept["ziqiao_test__loyal_2"])
end

function Testziqiao_guest_allegiance:testBannedOriginalCannotReturnBySameName()
  local room = create { settings = { ziqiao_wild_count = 0 } }
  local original = "ziqiao_test__wild__same"
  local version = "ziqiao_test__loyal__same"
  local function inGame(name)
    if table.contains(room.general_pile, name) then return true end
    for _, player in ipairs(room.players) do
      for _, key in ipairs({ "__heg_general", "__heg_deputy" }) do
        if player:getMark(key) == name then return true end
      end
    end
    return false
  end
  local discarded = Discard.contains(room, version)
  lu.assertFalse(table.contains(room:getTag("ziqiao_excluded_generals"), version))
  lu.assertEquals(inGame(version), not discarded)
  lu.assertFalse(inGame(original))
  lu.assertFalse(Discard.contains(room, original))
  lu.assertEquals(table.contains(room.disabled_generals, version), discarded)
  -- 即便效忠版随后重铸入弃牌堆，也不能通过同名转换取回被禁选的原版。
  FkTest.runInRoom(function()
    lu.assertFalse(Fk:canUseGeneral(original))
    lu.assertFalse(table.contains(Fk:getSameGenerals(version), original))
    lu.assertFalse(Fk:canUseGeneral("ziqiao_test__wild_1"))
    lu.assertFalse(Fk:canUseGeneral("ziqiao_test__loyal_5"))
  end)
end

-- 下列纯客将用例会在开局后重新构造候选和武将牌堆，要求起始弃牌堆为空。
-- 含隐士开局可能因没有合法双将而先重铸，另测两者共用弃牌堆。
local function ordinaryGuestRoom()
  return create { settings = { disabledPack = { "ziqiao_yinshi" } } }
end

-- Deliver intermediate messages while the real final-pair request is open.
local function redrawDuringSelection(player, count)
  FkTest.setRoomBreakpoint(player, "CustomDialog", function()
    local state = player.mini_game_data
    for _ = 1, count do
      local cards = state.offers[player]
      local old, neighbor = cards[1], cards[2]
      player.room:handleUpdateMini(player.id, { player.id, "updatemini", "redraw", "1", old })
      lu.assertEquals(cards[2], neighbor)
      -- A replay must not redraw the replacement or consume another card.
      local replacement = cards[1]
      player.room:handleUpdateMini(player.id, { player.id, "updatemini", "redraw", "1", old })
      lu.assertEquals(cards[1], replacement)
    end
    count = 0
    return false
  end)
  FkTest.setNextReplies(player, { {} })
end

function Testziqiao_guest_allegiance:testChainedGuestRedrawGoesToDiscardAndNeverReturns()
  local room = ordinaryGuestRoom()
  local player = room.players[1]
  local changes, offers, discarded
  redrawDuringSelection(player, 2)
  FkTest.runInRoom(function()
    room.general_pile = {
      "ziqiao_test__guest_dual_3", "ziqiao_test__guest_dual_4", "ziqiao_test__wei_2",
    }
    offers = {
      [player] = { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2", "ziqiao_test__wu_1" },
    }
    Selection.ask(room, { player }, offers)
    changes = room:getTag("ziqiao_guest_redraws_v1")
    discarded = Discard.list(room)
  end)
  lu.assertEquals(#changes, 2, "The replacement guest candidate must be offered again")
  lu.assertEquals(#discarded, 2)
  lu.assertEquals(#offers[player], 3)
  lu.assertFalse(table.contains(offers[player], discarded[1]))
  lu.assertFalse(table.contains(offers[player], discarded[2]))
  if not Selection.firstLegalPair(room, offers[player]) then
    for _, name in ipairs(offers[player]) do
      local entry = Guest.factionsOf(room, name)
      print("  " .. name .. " -> " .. (entry and (entry.source .. ":" .. table.concat(entry.kingdoms, "/")) or "nil"))
    end
  end
  lu.assertNotNil(Selection.firstLegalPair(room, offers[player]))
  for _, name in ipairs(discarded) do
    lu.assertFalse(table.contains(room.general_pile, name))
    lu.assertTrue(table.contains(room.disabled_generals, name))
    lu.assertFalse(table.contains(offers[player], name))
  end
  -- Nothing in the discard pile can be returned or drawn later in this room.
  local returned
  FkTest.runInRoom(function()
    room:returnToGeneralPile({ "ziqiao_test__guest_dual_1" })
    table.insert(room.general_pile, "ziqiao_test__guest_dual_1")
    local drawn = room:getNGenerals(1)
    local many = room:findGenerals(function() return true end, 2)
    returned = {
      pile = table.contains(room.general_pile, "ziqiao_test__guest_dual_1"),
      draw = table.contains(drawn, "ziqiao_test__guest_dual_1"),
      find = room:findGeneral("ziqiao_test__guest_dual_1"),
      findMany = table.contains(many, "ziqiao_test__guest_dual_1"),
    }
  end)
  lu.assertFalse(returned.pile)
  lu.assertFalse(returned.draw)
  lu.assertNil(returned.find)
  lu.assertFalse(returned.findMany)
  lu.assertTrue(Discard.contains(room, "ziqiao_test__guest_dual_1"))
end

function Testziqiao_guest_allegiance:testServerIgnoresNonGuestRedraw()
  local room = create {}
  local player = room.players[1]
  local offers = { [player] = { "ziqiao_test__han_1", "ziqiao_test__wu_1" } }
  local ok, reason
  FkTest.runInRoom(function()
    ok, _, reason = Selection.applyRedraw(room, player, offers, { "ziqiao_test__han_1" })
  end)
  lu.assertFalse(ok)
  lu.assertEquals(reason, "no_guest_candidate")
  lu.assertEquals(offers[player], { "ziqiao_test__han_1", "ziqiao_test__wu_1" })
end

function Testziqiao_guest_allegiance:testPartialGuestHasNoRedrawButtonOrServerRedraw()
  local room = create {}
  local player = room.players[1]
  local partner = "ziqiao_test__qun_1"
  local offers = { [player] = { PARTIAL, partner } }
  local data, ok, reason
  FkTest.runInRoom(function()
    data = Selection.askData(room, offers[player]).component.model.prop.extraData
    ok, _, reason = Selection.applyRedraw(room, player, offers, { PARTIAL })
  end)
  lu.assertEquals(data.guests, {})
  lu.assertEquals(data.guestFactions[PARTIAL], { "wu", "qun" })
  lu.assertFalse(ok)
  lu.assertEquals(reason, "no_guest_candidate")
  lu.assertEquals(offers[player], { PARTIAL, partner })
end

function Testziqiao_guest_allegiance:testFailedReplacementKeepsOriginalCandidate()
  local room = ordinaryGuestRoom()
  local player = room.players[1]
  local offers, failures
  redrawDuringSelection(player, 1)
  FkTest.runInRoom(function()
    room.general_pile = { "ziqiao_test__qun_1" }
    offers = {
      [player] = { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2" },
    }
    Selection.ask(room, { player }, offers)
    failures = room:getTag("ziqiao_guest_redraw_failures_v1")
  end)
  lu.assertEquals(offers[player], { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2" })
  lu.assertEquals(#Discard.list(room), 0)
  lu.assertEquals(failures[1].reason, "no_legal_replacement")
end

function Testziqiao_guest_allegiance:testTwoPlayersRedrawInOneRound()
  local room = ordinaryGuestRoom()
  local first, second = room.players[1], room.players[2]
  local offers, changes
  redrawDuringSelection(first, 1)
  redrawDuringSelection(second, 1)
  FkTest.runInRoom(function()
    room.general_pile = {
      "ziqiao_test__wei_2", "ziqiao_test__qun_1",
      "ziqiao_test__han_1", "ziqiao_test__wu_2",
    }
    offers = {
      [first] = { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2", "ziqiao_test__wu_1" },
      [second] = { "ziqiao_test__guest_dual_3", "ziqiao_test__guest_dual_4", "ziqiao_test__han_2" },
    }
    Selection.ask(room, { first, second }, offers)
    changes = room:getTag("ziqiao_guest_redraws_v1")
  end)
  lu.assertEquals(#changes, 2)
  lu.assertEquals(#Discard.list(room), 2)
  local seen = {}
  for _, p in ipairs({ first, second }) do
    for _, name in ipairs(offers[p]) do
      lu.assertNil(seen[name], "Offers must stay unique")
      seen[name] = true
    end
    lu.assertNotNil(Selection.firstLegalPair(room, offers[p]))
  end
end

function Testziqiao_guest_allegiance:testGuestRedrawAndHermitReforgeShareDiscard()
  -- 保留分包与真实禁选，单独预留本次请求会用到的测试牌，避免开局先将它们重铸。
  local room = create { configure = function(current)
    local makePile = current.makeGeneralPile
    function current:makeGeneralPile()
      makePile(self)
      self.general_pile = table.filter(self.general_pile, function(name) return not name:startsWith("ziqiao_test__") end)
    end
  end }
  local first, second, third = table.unpack(room.players)
  local guest, blocked = "ziqiao_test__guest_dual_1", "ziqiao_test__wu_2"
  local before = table.simpleClone(Discard.list(room))
  local offers = {
    [first] = { guest, "ziqiao_test__guest_dual_2", Hermit.ys003 },
    [second] = { blocked, Hermit.ys002 },
    [third] = { "ziqiao_test__wu_3", "ziqiao_test__wu_4" },
  }
  local ordinary = { offers[third][2], offers[third][1] }
  local picked, kingdoms, fallbacks
  redrawDuringSelection(first, 1)
  FkTest.setNextReplies(second, { {} })
  FkTest.setNextReplies(third, { ordinary })
  FkTest.runInRoom(function()
    room.general_pile = { "ziqiao_test__guest_dual_3", "ziqiao_test__han_1", "ziqiao_test__han_2" }
    picked, kingdoms, fallbacks = Selection.choose(room, { first, second, third }, offers)
  end)
  -- 第三人只有普通武将，主动调换主副将仍按本人选择入场。
  lu.assertEquals(picked[third], ordinary)
  lu.assertEquals(kingdoms[third], "wu")
  lu.assertFalse(table.contains(fallbacks, third.id))
  lu.assertEquals(Discard.list(room), table.connect(before, { guest, blocked }))
  lu.assertEquals(#room:getTag("ziqiao_guest_redraws_v1"), 1)
  lu.assertEquals(offers[first][3], Hermit.ys003)
  lu.assertEquals(#offers[second], 2)
  for _, p in ipairs({ first, second }) do
    lu.assertNotNil(Selection.firstLegalPair(room, offers[p]))
    lu.assertFalse(table.contains(offers[p], guest))
    lu.assertFalse(table.contains(offers[p], blocked))
  end
end

function Testziqiao_guest_allegiance:testSelectionAcceptsGuestPairAndKingdom()
  local room = create {}
  local player = room.players[1]
  local offers = {
    [player] = { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2", "ziqiao_test__wu_1" },
  }
  FkTest.setNextReplies(player, {
    { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2" },
    { "han" },
  })
  local pairs, kingdoms, fallbacks
  FkTest.runInRoom(function()
    pairs, kingdoms, fallbacks = Selection.choose(room, { player }, offers)
  end)
  lu.assertEquals(pairs[player], { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2" })
  lu.assertEquals(kingdoms[player], "han")
  lu.assertEquals(#fallbacks, 0)
end

function Testziqiao_guest_allegiance:testPartialGuestCanPairByBothFactions()
  local room = create {}
  local player = room.players[1]
  local wu, qun = "ziqiao_test__wu_1", "ziqiao_test__qun_1"
  local offers = { [player] = { PARTIAL, wu, qun } }
  local data = Selection.askData(room, offers[player]).component.model.prop.extraData
  local rule = Fk.choose_general_rule.ziqiao_heg_pair
  lu.assertTrue(rule.card_filter(wu, { PARTIAL }, offers[player], data))
  lu.assertTrue(rule.card_filter(qun, { PARTIAL }, offers[player], data))
  lu.assertEquals(Guest.pairKingdoms(room, PARTIAL, wu), { "wu" })
  lu.assertEquals(Guest.pairKingdoms(room, PARTIAL, qun), { "qun" })
  lu.assertEquals(Guest.pairKingdoms(room, PARTIAL, "ziqiao_test__han_1"), {})

  FkTest.runInRoom(function() Guest.store(room, room:getTag(Guest.key)) end)
  for _, route in ipairs({ { wu, "wu", false }, { qun, "qun", true } }) do
    local selected, kingdom, guest
    FkTest.setNextReplies(player, { { PARTIAL, route[1] } })
    FkTest.runInRoom(function()
      local pairs, kingdoms = Selection.choose(room, { player }, offers)
      selected, kingdom = pairs[player], kingdoms[player]
      Guest.recordEntry(room, PARTIAL, kingdom)
      guest = Guest.enteredAsGuest(room, PARTIAL)
    end)
    lu.assertEquals(selected, { PARTIAL, route[1] })
    lu.assertEquals(kingdom, route[2])
    lu.assertEquals(guest, route[3])
  end
end

function Testziqiao_guest_allegiance:testPartialGuestChangeRecordsTheFactionUsed()
  for _, route in ipairs({ { "wu", false }, { "qun", true } }) do
    local room = ordinaryGuestRoom()
    local player, kingdom = room.players[1], route[1]
    local changed
    FkTest.runInRoom(function()
      Guest.store(room, room:getTag(Guest.key))
      skill_test.installDualGenerals(room, player, {
        main = "ziqiao_test__" .. kingdom .. "_1", deputy = "ziqiao_test__" .. kingdom .. "_2",
        kingdom = kingdom,
      })
      room.general_pile = { PARTIAL }
      FkTest.setNextReplies(player, { { general = PARTIAL } })
      changed = Change.changeDeputy(room, player)
    end)
    lu.assertTrue(changed)
    lu.assertEquals(player.deputyGeneral, PARTIAL)
    lu.assertEquals(Guest.enteredAsGuest(room, PARTIAL), route[2])
    support.clearRoom()
  end
end

function Testziqiao_guest_allegiance:testInitialKingdomFallsBackWhenReplyIsIllegal()
  local room = create {}
  local player = room.players[1]
  local offers = {
    [player] = { "ziqiao_test__guest_multi_1", "ziqiao_test__guest_multi_2" },
  }
  FkTest.setNextReplies(player, {
    { "ziqiao_test__guest_multi_1", "ziqiao_test__guest_multi_2" },
    { "wei" },
  })
  local pairs, kingdoms
  FkTest.runInRoom(function()
    pairs, kingdoms = Selection.choose(room, { player }, offers)
  end)
  lu.assertEquals(pairs[player], { "ziqiao_test__guest_multi_1", "ziqiao_test__guest_multi_2" })
  lu.assertEquals(kingdoms[player], "han")
end

function Testziqiao_guest_allegiance:testIllegalSelectionFallsBackAndRejectsBadKingdom()
  local room = create {}
  local player = room.players[1]
  local offers = {
    [player] = { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2", "ziqiao_test__wu_1" },
  }
  FkTest.setNextReplies(player, {
    { "ziqiao_test__guest_dual_1", "ziqiao_test__wu_1" }, -- no common kingdom
    { "wei" }, -- also not legal for the fallback pair
  })
  local pairs, kingdoms, fallbacks
  FkTest.runInRoom(function()
    pairs, kingdoms, fallbacks = Selection.choose(room, { player }, offers)
  end)
  lu.assertEquals(#fallbacks, 1)
  lu.assertNotNil(Selection.firstLegalPair(room, offers[player]))
  lu.assertTrue(table.contains({ "han" }, kingdoms[player]))
end

function Testziqiao_guest_allegiance:testClientDialogContract()
  local room = create {}
  local offers = { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2", "ziqiao_test__wu_1" }
  local data, allowed, blocked
  FkTest.runInRoom(function()
    data = Selection.askData(room, offers)
    local rule = Fk.choose_general_rule.ziqiao_heg_pair
    local extra = data.component.model.prop.extraData
    allowed = rule.card_filter("ziqiao_test__guest_dual_2",
      { "ziqiao_test__guest_dual_1" }, offers, extra)
    blocked = rule.card_filter("ziqiao_test__wu_1",
      { "ziqiao_test__guest_dual_1" }, offers, extra)
  end)
  lu.assertEquals(data.component.url, "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/GuestRedrawBox.qml")
  lu.assertEquals(data.component.model.name, "ChooseGeneralModel")
  local prop = data.component.model.prop
  lu.assertEquals(prop.ruleType, "ziqiao_heg_pair")
  lu.assertTrue(prop.extraData.pairing["ziqiao_test__guest_dual_1"] ~= nil)
  lu.assertTrue(table.contains(prop.extraData.pairing["ziqiao_test__guest_dual_1"], "ziqiao_test__guest_dual_2"))
  lu.assertEquals(prop.extraData.guests, { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2" })
  lu.assertEquals(prop.extraData.guestFactions["ziqiao_test__guest_dual_1"], { "han" })
  lu.assertTrue(allowed)
  lu.assertFalse(blocked)
end

function Testziqiao_guest_allegiance:testOpeningAscensionHintsFollowTheRoomAndOfferedPair()
  local normal, wild = "ziqiao_heg__jin001", "ziqiao_test__wild_2"
  local deputy, unrelated = "ziqiao_test__jin_1", "ziqiao_test__han_1"
  local lord = assert(Versions.lord_version(normal))
  -- Keep the offered wild general eligible independently of the random pool cap.
  local otherWild = {}
  for name, general in pairs(Fk.generals) do
    if name ~= wild and general.kingdom == "wild" then table.insert(otherWild, name) end
  end
  for _, scenario in ipairs({
    { guestReplacement = false, lordBanned = false },
    { guestReplacement = true, lordBanned = false },
    { guestReplacement = false, lordBanned = true, mode = "ziqiao_free_mode", lordUnavailable = true },
    { guestReplacement = false, lordBanned = true },
    { guestReplacement = false, lordPolicy = false, lordUnavailable = true },
  }) do
    local disabled = table.simpleClone(otherWild)
    if scenario.lordBanned then table.insert(disabled, lord) end
    local room = create { mode = scenario.mode, settings = {
      ziqiao_guest_replacement = scenario.guestReplacement,
      ziqiao_wild_count = 1,
      disabledGenerals = disabled,
      _mode = { ziqiao_lord_ascension_policy = scenario.lordPolicy },
    } }
    FkTest.runInRoom(function()
      lu.assertTrue(Fk:canUseGeneral(wild))
      local component = Selection.askData(room, { normal, wild, deputy, unrelated }).component
      local extra = component.model.prop.extraData
      local hints = extra.ascensions
      if scenario.lordUnavailable then
        lu.assertNil(hints[normal])
      else
        lu.assertTrue(hints[normal])
      end
      lu.assertTrue(hints[wild])
      local loyaltyKingdoms = extra.loyaltyAscensions[wild]
      lu.assertTrue(type(loyaltyKingdoms) == "table" and table.contains(loyaltyKingdoms, "jin"),
        "效忠标签应列出可效忠的势力")
      lu.assertNil(hints[deputy])
      lu.assertEquals(component.url, scenario.guestReplacement and Selection.redraw_url or Selection.choose_url)
      local noPartner = Selection.askData(room, { wild, unrelated }).component.model.prop.extraData.ascensions
      lu.assertNil(noPartner[wild])
    end)
    support.clearRoom()
  end
end

function Testziqiao_guest_allegiance:testLiuBeiDraftShowsBannedGuestFactionWithoutAllowingPairing()
  local name = "ziqiao_heg__shu001"
  local room = create { backend = forcedBackend({ "shu", "qun" }) }
  local han, qun = "ziqiao_test__han_1", "ziqiao_test__qun_1"
  FkTest.runInRoom(function()
    lu.assertEquals(room:getBanner("ziqiao_banned_kingdoms"), { "shu", "qun" })
    local offers = { name, han, qun }
    local extra = Selection.askData(room, offers).component.model.prop.extraData
    lu.assertEquals(extra.guestFactions[name], { "han", "qun", "wei", "wu" })
    lu.assertEquals(extra.guests, { name, qun })
    lu.assertEquals(Guest.factionsOf(room, name).kingdoms, { "han", "wei", "wu" })
    lu.assertEquals(Guest.pairKingdoms(room, name, han), { "han" })
    lu.assertEquals(Guest.pairKingdoms(room, name, qun), {})
    local rule = Fk.choose_general_rule.ziqiao_heg_pair
    lu.assertTrue(rule.card_filter(han, { name }, offers, extra))
    lu.assertFalse(rule.card_filter(qun, { name }, offers, extra))
  end)
end

function Testziqiao_guest_allegiance:testFreeAssignDialogAndServerAcceptOutsideBannedPair()
  local room = create { settings = { ziqiao_debug_mode = true, ziqiao_wild_count = 0 } }
  local player = room.players[1]
  local offers = { [player] = { "ziqiao_test__han_1", "ziqiao_test__han_2" } }
  local data, allowed, feasible, pairs, kingdoms, fallbacks
  FkTest.runInRoom(function()
    data = Selection.askData(room, offers[player])
    local extra = data.component.model.prop.extraData
    local rule = Fk.choose_general_rule.ziqiao_heg_pair
    allowed = rule.card_filter("ziqiao_test__wei_1", { "ziqiao_test__shu_1" }, offers[player], extra)
    feasible = rule.feasible({ "ziqiao_test__wei_1", "ziqiao_test__shu_1" }, offers[player], extra)
  end)
  -- The server must select the HanJin box even when this deal has no guest.
  lu.assertEquals(data.component.url, Selection.redraw_url)
  lu.assertTrue(data.component.model.prop.extraData.freeAssign)
  lu.assertTrue(allowed)
  lu.assertTrue(feasible)
  FkTest.setNextReplies(player, {
    { "ziqiao_test__wei_1", "ziqiao_test__shu_1" },
    { "wei" },
  })
  FkTest.runInRoom(function()
    pairs, kingdoms, fallbacks = Selection.choose(room, { player }, offers)
  end)
  lu.assertEquals(pairs[player], { "ziqiao_test__wei_1", "ziqiao_test__shu_1" })
  lu.assertEquals(kingdoms[player], "wei") -- printed faction, outside this game's bans
  lu.assertEquals(#fallbacks, 0)
end

function Testziqiao_guest_allegiance:testFreeAssignWildDeputyStartsAndKeepsMainFaction()
  local room = create { settings = { ziqiao_debug_mode = true } }
  local player = room.players[1]
  local offers = { [player] = { "ziqiao_test__han_1", "ziqiao_test__han_2" } }
  FkTest.setNextReplies(player, { { "ziqiao_test__han_1", "ziqiao_test__wild_1" } })
  local pairs, kingdoms, fallbacks
  FkTest.runInRoom(function()
    pairs, kingdoms, fallbacks = Selection.choose(room, { player }, offers)
    -- Mirror the mode's startup sequence: persist the selected affiliations,
    -- install the pair, hide it, then reveal both cards.
    Guest.ensureFree(room, pairs[player])
    room:setPlayerGeneral(player, pairs[player][1], true)
    room:setDeputyGeneral(player, pairs[player][2])
    room:setPlayerMark(player, "__heg_general", pairs[player][1])
    room:setPlayerMark(player, "__heg_deputy", pairs[player][2])
    room:setPlayerGeneral(player, "anjiang", true)
    room:setDeputyGeneral(player, "anjiang")
    room:setPlayerMark(player, "__heg_kingdom", kingdoms[player])
    player:revealGeneral(false)
    player:revealGeneral(true)
  end)
  lu.assertEquals(#fallbacks, 0)
  lu.assertEquals(pairs[player], { "ziqiao_test__han_1", "ziqiao_test__wild_1" })
  lu.assertEquals(kingdoms[player], "han")
  lu.assertEquals(player.general, "ziqiao_test__han_1")
  lu.assertEquals(player.deputyGeneral, "ziqiao_test__wild_1")
  lu.assertTrue(Guest.factionsOf(room, "ziqiao_test__wild_1").wild)
  lu.assertEquals(Guest.factionsOf(room, "ziqiao_test__han_1").kingdoms, { "han" })
end

function Testziqiao_guest_allegiance:testFreeAssignPrefersNormalGuestResolution()
  local room = create { settings = { ziqiao_debug_mode = true, ziqiao_wild_count = 0 } }
  local player = room.players[1]
  local offers = { [player] = { "ziqiao_test__han_1", "ziqiao_test__han_2" } }
  FkTest.setNextReplies(player, {
    { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2" },
  })
  local pairs, kingdoms, fallbacks
  FkTest.runInRoom(function()
    pairs, kingdoms, fallbacks = Selection.choose(room, { player }, offers)
  end)
  lu.assertEquals(#fallbacks, 0)
  lu.assertEquals(pairs[player], { "ziqiao_test__guest_dual_1", "ziqiao_test__guest_dual_2" })
  -- Both guests share their registered Han faction, so no banned printed
  -- faction is needed and the normal guest resolution must stay authoritative.
  lu.assertEquals(kingdoms[player], "han")
  local first, second = Guest.factionsOf(room, pairs[player][1]), Guest.factionsOf(room, pairs[player][2])
  lu.assertEquals(first.source, "guest")
  lu.assertEquals(first.kingdoms, { "han" })
  lu.assertEquals(second.source, "guest")
  lu.assertEquals(second.kingdoms, { "han" })
end

function Testziqiao_guest_allegiance:testFreeAssignOutsideOfferShowsHuatuoGuestFactions()
  local room = create { backend = forcedBackend({ "qun", "shu" }), settings = { ziqiao_debug_mode = true } }
  local player = room.players[1]
  local huatuo, partner = "ziqiao_heg__qun001", "ziqiao_test__wei_1"
  local offers = { [player] = { partner, "ziqiao_test__wei_2" } }
  local extra, pairs, kingdoms, fallbacks
  FkTest.setRoomBreakpoint(player, "CustomDialog", function(data)
    extra = data.component.model.prop.extraData
    return false
  end)
  FkTest.setNextReplies(player, { { huatuo, partner } })
  FkTest.runInRoom(function()
    pairs, kingdoms, fallbacks = Selection.choose(room, { player }, offers)
  end)
  lu.assertEquals(extra.guestFactions[huatuo], { "wei", "shu", "wu", "han" })
  lu.assertFalse(table.contains(Guest.factionsOf(room, huatuo).kingdoms, "shu"))
  lu.assertFalse(table.contains(extra.guests, huatuo))
  lu.assertEquals(pairs[player], { huatuo, partner })
  lu.assertEquals(kingdoms[player], "wei")
  lu.assertEquals(fallbacks, {})
  lu.assertTrue(Guest.isGuest(room, huatuo))
end

function Testziqiao_guest_allegiance:testFreeAssignPruneUnusedRemovesSelectedExactNames()
  local unused = { "ziqiao_test__han_1", "ziqiao_test__han_2", "ziqiao_test__wei_1", "ziqiao_test__shu_1" }
  local pruned = Selection.pruneUnused(unused, {
    ["ziqiao_test__wei_1"] = true,
    ["ziqiao_test__shu_1"] = true,
  })
  -- The two cards chosen from another player's offers must not return to the pile.
  lu.assertEquals(pruned, { "ziqiao_test__han_1", "ziqiao_test__han_2" })
  lu.assertEquals(#unused, 4) -- pure helper, caller decides when to replace the list
end

function Testziqiao_guest_allegiance:testFreeAssignOffFallsBackToOfferedPair()
  local room = create { settings = { ziqiao_debug_mode = false } }
  local player = room.players[1]
  local offers = { [player] = { "ziqiao_test__han_1", "ziqiao_test__han_2" } }
  FkTest.setNextReplies(player, { { "ziqiao_test__wei_1", "ziqiao_test__shu_1" } })
  local pairs, _, fallbacks
  FkTest.runInRoom(function()
    pairs, _, fallbacks = Selection.choose(room, { player }, offers)
  end)
  lu.assertEquals(#fallbacks, 1)
  lu.assertNotEquals(pairs[player][1], "ziqiao_test__wei_1")
  lu.assertNotEquals(pairs[player][2], "ziqiao_test__shu_1")
end

function Testziqiao_guest_allegiance:testDecodeAcceptsLegacyAndArrayShapes()
  lu.assertEquals(Selection.decode(123), {})
  lu.assertEquals(Selection.decode({}), {})
  lu.assertEquals(Selection.decode({ "only_one" }), {})
  local names, extra = Selection.decode({ "a,b", "kingdom,wei" })
  lu.assertEquals(names, { "a", "b" })
  lu.assertEquals(extra.kingdom, "wei")
  local array = Selection.decode({ "a", "b" })
  lu.assertEquals(array, { "a", "b" })
  lu.assertEquals(Selection.decode({ generals = { "a", "b" } }), { "a", "b" })
end

function Testziqiao_guest_allegiance:testGuessableKingdomsFollowsRoomAllowedFactionsWithoutMutatingPlayers()
  local notices = {}
  local client = ZiqiaoClient:new({
    notifyUI = function(_, command, data)
      table.insert(notices, { command = command, data = data })
    end,
  })
  lu.assertEquals(client:guessableKingdoms(), {})
  client:setBanner("all_kingdoms", { "wu", "qun", "han", "jin" })
  lu.assertEquals(client:guessableKingdoms(), { "unknown", "wu", "qun", "han", "jin", "wild" })
  lu.assertFalse(table.contains(client:guessableKingdoms(), "wei"))
  lu.assertFalse(table.contains(client:guessableKingdoms(), "shu"))
  client:setBanner("all_kingdoms", { "wei", "han" })
  lu.assertEquals(client:guessableKingdoms(), { "unknown", "wei", "han", "wild" })
  notices = {}
  client:startGame()
  lu.assertTrue(table.find(notices, function(item) return item.command == "ZiqiaoNewGame" end) ~= nil)

  local room = create {}
  for _, player in ipairs(room.players) do
    lu.assertEquals(player.kingdom, "unknown")
    lu.assertEquals(ClientInstance:getPlayerById(player.id).kingdom, "unknown")
  end
end

function Testziqiao_guest_allegiance:testWildExclusiveGeneralBanIsReportedInOpeningLogAndSelectionPrompt()
  local function runWithWildCount(wildCount, disabled)
    local logs = {}
    local room = create {
      settings = { ziqiao_wild_count = wildCount, disabledGenerals = disabled },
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
    local inGame = {}
    for _, name in ipairs(room.general_pile) do inGame[name] = true end
    -- 统计通过开局禁选的武将，计入隐士重铸时才进入弃牌堆的原候选。
    for _, name in ipairs(Discard.list(room)) do inGame[name] = true end
    for _, player in ipairs(room.players) do
      inGame[player:getMark("__heg_general")] = true
      inGame[player:getMark("__heg_deputy")] = true
    end
    local keptWild = 0
    for name in pairs(inGame) do
      if Fk.generals[name] and Fk.generals[name].kingdom == "wild" then keptWild = keptWild + 1 end
    end
    return room, banLog, keptWild, inGame
  end

  local zeroRoom, zeroLog, zeroWild, zeroInGame = runWithWildCount(0)
  lu.assertNotNil(zeroLog)
  lu.assertEquals(zeroLog.type, "#ZiqiaoFactionBanNoWild")
  lu.assertTrue(zeroRoom:getBanner("ziqiao_wild_generals_banned"))
  lu.assertTrue(Selection.prompt(zeroRoom):startsWith("#ZiqiaoChooseGeneralsBansNoWild:::"))
  lu.assertEquals(zeroWild, 0)
  lu.assertNil(zeroInGame["ziqiao_heg__am_wei077"])
  lu.assertNil(zeroInGame["ziqiao_heg__am_wu122"])
  lu.assertNil(zeroInGame["ziqiao_test__wild_3"])
  lu.assertTrue(zeroInGame["ziqiao_test__loyal_3"] == true)
  -- Four allowed factions with zero regular bans still surface the wild-exclusive ban.
  FkTest.runInRoom(function()
    zeroRoom:setBanner("ziqiao_banned_kingdoms", {})
    lu.assertEquals(Selection.prompt(zeroRoom), "#ZiqiaoChooseGeneralsBansNoWild:::无")
  end)
  support.clearRoom()

  local fourRoom, fourLog, fourWild = runWithWildCount(4)
  lu.assertNotNil(fourLog)
  lu.assertEquals(fourLog.type, "#ZiqiaoFactionBan")
  lu.assertFalse(fourRoom:getBanner("ziqiao_wild_generals_banned"))
  lu.assertTrue(Selection.prompt(fourRoom):startsWith("#ZiqiaoChooseGeneralsBans:::"))
  lu.assertEquals(fourWild, 4)

  local disabled = {}
  for name, general in pairs(Fk.generals) do
    if general.kingdom == "wild" then table.insert(disabled, name) end
  end
  for _, cap in ipairs({ 0, 4 }) do
    support.clearRoom()
    local empty, log, kept = runWithWildCount(cap, disabled)
    lu.assertEquals(kept, 0)
    lu.assertEquals(empty:getBanner("ziqiao_wild_generals_banned"), cap == 0)
    lu.assertEquals(log.type, cap == 0 and "#ZiqiaoFactionBanNoWild" or "#ZiqiaoFactionBan")
    local key = cap == 0 and "#ZiqiaoChooseGeneralsBansNoWild:::" or "#ZiqiaoChooseGeneralsBans:::"
    lu.assertTrue(Selection.prompt(empty):startsWith(key))
  end
end

function Testziqiao_guest_allegiance:testBuchenVersionsSurviveNativeSameNameSelection()
  local codes = { "qunhan068", "wei077", "weishujin028", "wu122", "qunweiwu035", "jin039", "jinwei003" }
  local originals, loyalties = {}, {}
  for i, code in ipairs(codes) do
    originals[i], loyalties[i] = "ziqiao_heg__am_" .. code, "ziqiao_heg__" .. code
    lu.assertEquals(Versions.original_of(loyalties[i]), originals[i])
  end
  local standardZhao = "ziqiao_heg__jin003"
  local function check(count, cap, representatives, separate, bans, bannedPack)
    local seats = {}
    for i = 1, count do seats[i] = i end
    local backend = FkTest.createFakeRoom(seats)
    backend._settings = cbor.encode {
      gameMode = Modes.free, _mode = { [Modes.sameConvertSetting] = not separate },
      disabledGenerals = bans or {}, disabledPack = bannedPack and { "ziqiao_buchen" } or {},
    }
    local room = Room:new(backend)
    local prior = RoomInstance
    RoomInstance = room
    local ok, err = xpcall(function()
      -- 固定本体在同名组中先遇到的牌；汉晋接手时恢复房主的实际禁将。
      local disabled = room.disabled_generals
      room.disabled_generals = table.simpleClone(disabled)
      for name in pairs(Fk.generals) do
        if not table.contains(representatives, name) then table.insert(room.disabled_generals, name) end
      end
      room:makeGeneralPile()
      room.disabled_generals = disabled
      for _, name in ipairs(room.general_pile) do lu.assertTrue(table.contains(representatives, name)) end
      room.players = seats
      local plan = Versions.plan(room, room.general_pile, nil, cap,
        function(list, n) return table.slice(list, 1, n + 1) end, function(name) return Fk.generals[name] end,
        { candidates = { "wei", "shu", "wu", "qun", "han", "jin" }, limit = 6 })
      Pool.apply(room, Pool.resolve(room, plan))
      local wild, loyalty, eligible = 0, 0, 0
      for i, original in ipairs(originals) do
        local hasWild = table.contains(room.general_pile, original)
        local hasLoyal = table.contains(room.general_pile, loyalties[i])
        local available = not bannedPack and not table.contains(bans or {}, original)
        lu.assertFalse(hasWild and hasLoyal)
        lu.assertEquals(hasLoyal, available and not hasWild and not table.contains(bans or {}, loyalties[i]))
        lu.assertEquals(Fk:canUseGeneral(original), hasWild)
        lu.assertEquals(Fk:canUseGeneral(loyalties[i]), hasLoyal)
        if hasWild then wild = wild + 1 end
        if hasLoyal then loyalty = loyalty + 1 end
        if available then eligible = eligible + 1 end
      end
      lu.assertEquals(wild, math.min(count < 5 and 0 or cap, eligible))
      local zhaoSlot = table.contains(room.general_pile, standardZhao)
      local zhaoFamily = table.contains(room.general_pile, originals[7]) or table.contains(room.general_pile, loyalties[7])
      lu.assertEquals(zhaoSlot, separate or not zhaoFamily)
      lu.assertEquals(#room.general_pile, wild + loyalty + (zhaoSlot and 1 or 0))
      if not separate and zhaoFamily then
        local zhao = table.contains(room.general_pile, originals[7]) and originals[7] or loyalties[7]
        lu.assertTrue(Selection.offered(room, { zhao }, standardZhao))
      end
    end, debug.traceback)
    RoomInstance = prior
    assert(ok, err)
  end
  local thirdPrinting = table.simpleClone(loyalties)
  thirdPrinting[7] = standardZhao
  for _, representatives in ipairs({ originals, loyalties, thirdPrinting }) do
    check(8, 7, representatives, false)
    check(4, 7, representatives, false)
    check(8, 3, representatives, false)
  end
  check(8, 7, loyalties, false, { originals[1] })
  check(8, 0, originals, false, { loyalties[1] })
  check(8, 0, thirdPrinting, false, { loyalties[7] })
  check(8, 7, thirdPrinting, false, nil, true)
  local all = table.simpleClone(originals)
  table.insertTable(all, loyalties)
  table.insert(all, standardZhao)
  check(8, 3, all, true)
end

return { name = "ziqiao_guest_allegiance" }
