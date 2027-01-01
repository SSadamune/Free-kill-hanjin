-- WEI002/JIN009 司马懿 · 应期：配将体力贡献接线。
-- 规则依据：docs/rules/generals/wei002-simayi.md、docs/rules/generals/jin009-simayi.md
-- 与 docs/rules/general-principles.md“配将体力贡献与武将状态”。
--
-- 引擎以半格表示体力（1.5 → 3、2.0 → 4），双将上限为两贡献之和 // 2。
-- 应期的“☯️+2”是 2 个半格（1 点体力上限），不是两枚可消耗阴阳鱼标记；
-- 开局即计入，不待明置；普通交换/移除/替换不重算，升变走公共流程。
local support = __dofile("../../../tests/support/hegemony.lua")
local skill_test = __dofile("../../../tests/support/skill_test.lua")
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"

local WEI002 = "ziqiao_heg__wei002" -- 贡献 3 半格；资料登记为晋客将
local JIN009 = "ziqiao_heg__jin009" -- 贡献 3 半格；资料登记为魏客将
local GUEST = "ziqiao_heg__wei001"  -- 贡献 4 半格；资料登记汉/群客将
local PLAIN = "ziqiao_heg__wei003"  -- 贡献 4 半格；单势力、无客将

local function pairHp()
  return require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
end

local function ascension()
  return require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
end

local function guestFactions()
  return require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
end

local function factionBan()
  return require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
end

local function room() return FkTest.room end
local function p1() return room().players[1] end

local function inRoom(fn)
  local result
  FkTest.runInRoom(function() result = fn() end)
  return result
end

local function activateCaoCaoGuest()
  local r, guest = room(), guestFactions()
  local allowed = { "han", "qun", "jin", "shu" }
  r:setBanner("all_kingdoms", allowed)
  r:setTag(guest.key, { [GUEST] = assert(guest.resolve(GUEST, allowed)) })
  guest.recordEntry(r, GUEST, "han")
end

--- 复刻 chooseGenerals 的正式接线：主/副将 → 选将标记 → 两牌暗置。
local function installHiddenPair(player, main, deputy)
  inRoom(function()
    local r = room()
    r:setPlayerGeneral(player, main, true)
    r:setDeputyGeneral(player, deputy)
    r:setPlayerMark(player, "__heg_general", main)
    r:setPlayerMark(player, "__heg_deputy", deputy)
    r:setPlayerGeneral(player, "anjiang", true)
    r:setDeputyGeneral(player, "anjiang")
    r:setPlayerMark(player, "__heg_kingdom", "wei")
    r:setPlayerMark(player, "__heg_init_kingdom", "wei")
  end)
end

Testziqiao_wei_pair_hp = {}

Testziqiao_wei_pair_hp.setup = function()
  support.createRoom {
    mode = "ziqiao_free_mode",
    realSelection = true,
    settings = {
      ziqiao_candidate_kingdoms = { "wei", "jin", "han", "qun" },
      ziqiao_kingdom_limit = 4,
      ziqiao_wild_count = 0,
    },
  }
  inRoom(function() skill_test.installBlankGenerals(room(), { "wei", "jin", "han", "qun" }) end)
end
Testziqiao_wei_pair_hp.tearDown = support.clearRoom

function Testziqiao_wei_pair_hp:testDoubleHeavyPairGetsTwoFishOnlyOnDoubleReveal()
  local p = p1()
  local r = room()
  local main, deputy = "ziqiao_heg__han013", "ziqiao_heg__shu002"
  installHiddenPair(p, main, deputy)
  inRoom(function()
    r:setPlayerMark(p, "__heg_kingdom", "han")
    r:setPlayerMark(p, "__heg_init_kingdom", "han")
    r:setPlayerProperty(p, "kingdom", "han")
    r:setPlayerMark(p, "@!!yinyangfish", 0)
    r.logic:broadcastGeneral()
  end)
  lu.assertEquals(p.maxHp, 4)
  lu.assertEquals(p.hp, 4)
  lu.assertEquals(p:getMark("@!!yinyangfish"), 0)
  inRoom(function() p:revealGeneral(false) end)
  lu.assertEquals(p:getMark("@!!yinyangfish"), 0)
  inRoom(function() p:revealGeneral(true) end)
  lu.assertEquals(p:getMark("@!!yinyangfish"), 2)
  lu.assertEquals(p:getMark("HalfMaxHpLeft"), 0)
end

function Testziqiao_wei_pair_hp:testYingqiCountsTowardDoubleHeavyPair()
  local P, r, player = pairHp(), room(), p1()
  local guanyu = "ziqiao_heg__shu002"
  local allowed = { "wei", "jin", "han", "qun" }
  installHiddenPair(player, WEI002, guanyu)
  inRoom(function()
    r:setBanner("all_kingdoms", allowed)
    guestFactions().store(r, { [guanyu] = assert(guestFactions().resolve(guanyu, allowed)) })
    guestFactions().recordEntry(r, guanyu, "wei")
    r.logic:broadcastGeneral()
  end)
  lu.assertEquals(P.single_fish(WEI002, r), 5)
  lu.assertEquals(P.single_fish(guanyu, r), 5)
  lu.assertEquals(player.maxHp, 4)
  lu.assertEquals(player:getMark("HalfMaxHpLeft"), 2)
end

function Testziqiao_wei_pair_hp:testOpeningHalfUnitsAndBothYingqiVersions()
  local P = pairHp()
  -- 身份/来源接线：两版司马懿引用同一个应期技能 ID，晋不另设骨架或识别项。
  local YINGQI = "ziqiao__skill_wei002_3"
  for _, generalName in ipairs({ WEI002, JIN009 }) do
    local count = 0
    for _, name in ipairs(Fk.generals[generalName]:getSkillNameList()) do
      if name == YINGQI then count = count + 1 end
    end
    lu.assertEquals(count, 1, "应期应只注册一次：" .. generalName)
    lu.assertTrue(P.has_yingqi(generalName))
  end
  lu.assertNil(Fk.skill_skels["ziqiao__skill_jin009_3"])
  lu.assertNil(P.YINGQI_SKILLS["ziqiao__skill_jin009_3"])
  -- 应期只有牌面与配将计算：体力上限只在 broadcastGeneral 计算，骨架不注册任何
  -- GameStart 触发，否则暗置武将的技能会在开局被假触发而预亮。
  local yingqiSkeleton = assert(Fk.skill_skels[YINGQI])
  lu.assertEquals(#yingqiSkeleton.effects, 0)
  -- 两处卡面文本统一到魏文本；同 ID 下晋条目不会把翻译覆盖成旧“阴阳鱼+2”。
  lu.assertEquals(Fk:translate(":" .. YINGQI),
    "锁定技，若你配将为多势力或客将，☯️+2。")

  -- 无☯️修正为 3 + 4 = 7 半格；应期 +2 后为 9 半格 → 4 点上限，余 1 个半格。
  inRoom(activateCaoCaoGuest)
  local r = room()
  lu.assertEquals(P.base_half_hp(WEI002, GUEST), 7)
  lu.assertEquals(P.yinyang(WEI002, GUEST, r), 2)

  -- 两版本各自主将/副将，与客将配将组成四组合，都走真实开局广播。
  for _, combo in ipairs({
    { main = WEI002, deputy = GUEST },
    { main = GUEST, deputy = WEI002 },
    { main = JIN009, deputy = GUEST },
    { main = GUEST, deputy = JIN009 },
  }) do
    local p = p1()
    installHiddenPair(p, combo.main, combo.deputy)
    -- 引擎真实开局调用的体力上限广播；即使主将仍暗置也必须已计入应期。
    inRoom(function() room().logic:broadcastGeneral() end)
    lu.assertEquals(p.general, "anjiang")
    lu.assertEquals(p:getMark("__heg_general"), combo.main)
    lu.assertEquals(p:getMark("__heg_deputy"), combo.deputy)
    lu.assertEquals(p.maxHp, 4)
    lu.assertEquals(p.hp, 4)
    lu.assertEquals(p:getMark("HalfMaxHpLeft"), 1)
    lu.assertEquals(P.half_hp(combo.main, combo.deputy, r), 9)
    lu.assertEquals(P.single_fish(combo.main, r), combo.main == GUEST and 4 or 5)
    lu.assertEquals(P.single_fish(combo.deputy, r), combo.deputy == GUEST and 4 or 5)
    -- 体力贡献修正不发放可消耗阴阳鱼标记。
    lu.assertEquals(p:getMark("@!!yinyangfish"), 0)
    lu.assertEquals(p:getMark(ascension().YINYANG_MARK), 0)
  end
end

function Testziqiao_wei_pair_hp:testPlainPartnerKeepsEngineContribution()
  local P = pairHp()
  lu.assertEquals(#guestFactions().guestKingdoms(PLAIN), 0)
  lu.assertEquals(#factionBan().affiliations(Fk.generals[PLAIN]), 1)
  lu.assertEquals(P.yinyang(WEI002, PLAIN), 0)
  lu.assertEquals(P.half_hp(WEI002, PLAIN), 7)

  local p = p1()
  installHiddenPair(p, WEI002, PLAIN)
  inRoom(function() room().logic:broadcastGeneral() end)
  lu.assertEquals(p.maxHp, 3)
  lu.assertEquals(p.hp, 3)
  lu.assertEquals(p:getMark("HalfMaxHpLeft"), 1)
  lu.assertEquals(P.single_fish(WEI002, room()), 3)
end

function Testziqiao_wei_pair_hp:testIdentityDistinguishesPrintedFactionAndActiveGuest()
  local P, G, Ban = pairHp(), guestFactions(), factionBan()
  local r = room()
  -- 本局魏可用：曹操按原势力结算，不是本局解析出的客将。
  lu.assertTrue(table.contains(r:getBanner("all_kingdoms"), "wei"))
  lu.assertEquals(G.factionsOf(r, GUEST).source, "original")
  lu.assertFalse(P.is_guest(GUEST, r))
  lu.assertEquals(P.yinyang(WEI002, GUEST, r), 0)
  local p = p1()
  installHiddenPair(p, WEI002, GUEST)
  inRoom(function() r.logic:broadcastGeneral() end)
  lu.assertEquals(p.maxHp, 3, "魏未禁用时曹操仍是普通魏势力配将")
  inRoom(activateCaoCaoGuest)
  lu.assertTrue(P.is_guest(GUEST, r))
  lu.assertTrue(P.is_multi_faction(GUEST, r))
  lu.assertEquals(P.yinyang(WEI002, GUEST, r), 2)
  lu.assertEquals(P.single_fish(WEI002, r), 3, "开局未触发的武将牌不会因配将后来符合条件而增加鱼数")

  -- 牌面多势力按牌面认定，与禁选结果无关。
  local printed = { kingdom = "wei", subkingdom = "jin" }
  lu.assertEquals(#Ban.affiliations(printed), 2)
  lu.assertTrue(P.is_multi_faction(printed))
  lu.assertTrue(P.qualifies(printed))
  lu.assertEquals(P.yinyang(WEI002, printed), 2)

  -- 普通单势力武将不满足应期条件。
  lu.assertFalse(P.qualifies({ kingdom = "wei" }))
  lu.assertEquals(P.yinyang(WEI002, { kingdom = "wei" }), 0)
end

function Testziqiao_wei_pair_hp:testAscensionReusesPairContribution()
  local P, A = pairHp(), ascension()
  local p = p1()
  inRoom(activateCaoCaoGuest)
  installHiddenPair(p, WEI002, GUEST) -- 3 + 4 + 2 = 9 → 4
  inRoom(function() room().logic:broadcastGeneral() end)
  inRoom(function() room():setPlayerProperty(p, "kingdom", "wei") end)
  lu.assertEquals(p.maxHp, 4)
  lu.assertEquals(p.hp, 4)

  -- 升变前的应期值保留。新入场的 JIN009 按 3 鱼结算，即使仍与客将配将。
  inRoom(function() A.ascend(room(), p, JIN009, "jin", {}) end)
  lu.assertEquals(p:getMark("__heg_general"), JIN009)
  lu.assertEquals(P.max_hp(JIN009, GUEST, room()), 3)
  lu.assertEquals(p.maxHp, 4)
  lu.assertEquals(p.hp, 4)
  lu.assertEquals(p:getMark(A.YINYANG_MARK), 0)

  -- 下一次升变比较两个组合上限，4 + 4 比原组合高 1。
  inRoom(function() A.ascend(room(), p, PLAIN, "wei", {}) end)
  lu.assertEquals(p:getMark("__heg_general"), PLAIN)
  lu.assertEquals(p.maxHp, 5)
  lu.assertEquals(p.hp, 5)
end

function Testziqiao_wei_pair_hp:testGeneralChangesReadTheOpeningValueOrPrintedValue()
  local P, r = pairHp(), room()
  local openingSima, laterYang = r.players[1], r.players[2]
  local yanghu = "ziqiao_heg__jin005"
  inRoom(activateCaoCaoGuest)
  installHiddenPair(openingSima, WEI002, GUEST)
  installHiddenPair(laterYang, "ziqiao_heg__jin002", "ziqiao_heg__jin003")
  inRoom(function() r.logic:broadcastGeneral() end)
  lu.assertEquals(P.single_fish(WEI002, r), 5)
  lu.assertTrue(inRoom(function() return Change.changeTo(r, openingSima, true, PLAIN) end))
  lu.assertEquals(P.single_fish(WEI002, r), 5)
  lu.assertEquals(P.max_hp(WEI002, PLAIN, r), 4)

  lu.assertTrue(inRoom(function() return Change.changeTo(r, laterYang, true, yanghu) end))
  lu.assertEquals(laterYang.deputyGeneral, yanghu)
  lu.assertEquals(P.single_fish(yanghu, r), 4)
  lu.assertEquals(P.max_hp(laterYang:getMark("__heg_general"), yanghu, r), 4)
end

function Testziqiao_wei_pair_hp:testLateYingqiWithQualifyingPartnerUsesThreeFish()
  local P, r, player = pairHp(), room(), p1()
  inRoom(activateCaoCaoGuest)
  installHiddenPair(player, PLAIN, GUEST)
  inRoom(function() r.logic:broadcastGeneral() end)
  lu.assertTrue(P.is_multi_faction(GUEST, r))
  lu.assertTrue(inRoom(function() return Change.changeTo(r, player, false, WEI002) end))
  lu.assertEquals(player.general, WEI002)
  lu.assertEquals(P.single_fish(WEI002, r), 3)
  lu.assertEquals(P.max_hp(WEI002, GUEST, r), 3)
end

function Testziqiao_wei_pair_hp:testSelectionHintsForYingqiMatchOpeningRules()
  local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
  local G = guestFactions()
  local MENGDA = "ziqiao_heg__weishu079" -- 牌面魏/蜀多势力
  local WANGJI = "ziqiao_heg__weijin053" -- 牌面魏/晋多势力
  local GUOHUAI = "ziqiao_heg__wei032"   -- 单势力魏；晋客将
  local SIMAYAN = "ziqiao_heg__jin001"   -- 单势力晋

  -- 场景 1：关闭客将替换（普通选将框 ZiqiaoChooseGeneralBox），魏允许、蜀禁用。
  support.clearRoom()
  local plainRoom = support.createRoom {
    mode = "ziqiao_free_mode",
    realSelection = true,
    settings = {
      ziqiao_guest_replacement = false,
      ziqiao_candidate_kingdoms = { "wei", "wu", "han", "jin" },
      ziqiao_kingdom_limit = 4,
      ziqiao_wild_count = 0,
    },
  }
  FkTest.runInRoom(function()
    local offers = { WEI002, MENGDA, GUEST, PLAIN, JIN009, WANGJI }
    for _, name in ipairs(offers) do table.removeOne(plainRoom.disabled_generals, name) end
    G.ensure(plainRoom, offers)
    local data = Selection.askData(plainRoom, offers)
    lu.assertEquals(data.component.url, Selection.choose_url)
    local hints = data.component.model.prop.extraData.yingqiPairs
    local bonuses = data.component.model.prop.extraData.yingqiBonuses
    lu.assertEquals(bonuses[WEI002][MENGDA], pairHp().YINGQI_HALF)
    lu.assertNil(bonuses[MENGDA])
    -- 孟达虽仅按魏势力入场，但牌面属多势力，必触发应期。
    lu.assertEquals(hints[WEI002][MENGDA], "multi")
    lu.assertEquals(hints[MENGDA][WEI002], "multi")
    -- 王基（魏/晋）与魏司马懿、晋司马懿均互报多势力应期。
    lu.assertEquals(hints[WEI002][WANGJI], "multi")
    lu.assertEquals(hints[WANGJI][WEI002], "multi")
    lu.assertEquals(hints[JIN009][WANGJI], "multi")
    lu.assertEquals(hints[WANGJI][JIN009], "multi")
    -- 普通单势力配将（曹操、夏侯惇）不亮应期提示。
    lu.assertNil(hints[WEI002][GUEST])
    lu.assertNil(hints[WEI002][PLAIN])
  end)

  -- 场景 2：开启客将替换（客将选将框 GuestRedrawBox），魏禁用、晋允许。
  support.clearRoom()
  local guestRoom = support.createRoom {
    mode = "ziqiao_free_mode",
    realSelection = true,
    settings = {
      ziqiao_guest_replacement = true,
      ziqiao_candidate_kingdoms = { "shu", "wu", "han", "jin" },
      ziqiao_kingdom_limit = 4,
      ziqiao_wild_count = 0,
    },
  }
  FkTest.runInRoom(function()
    local offers = { WEI002, JIN009, GUOHUAI, WANGJI, SIMAYAN }
    for _, name in ipairs(offers) do table.removeOne(guestRoom.disabled_generals, name) end
    G.ensure(guestRoom, offers)
    local data = Selection.askData(guestRoom, offers)
    lu.assertEquals(data.component.url, Selection.redraw_url)
    local hints = data.component.model.prop.extraData.yingqiPairs
    -- 郭淮以晋客将入场，与魏司马懿/晋司马懿均稳定触发客将应期。
    lu.assertEquals(hints[WEI002][GUOHUAI], "guest")
    lu.assertEquals(hints[GUOHUAI][WEI002], "guest")
    lu.assertEquals(hints[JIN009][GUOHUAI], "guest")
    lu.assertEquals(hints[GUOHUAI][JIN009], "guest")
    -- 王基（魏/晋）虽魏被禁，仍按牌面多势力稳定触发。
    lu.assertEquals(hints[WEI002][WANGJI], "multi")
    lu.assertEquals(hints[JIN009][WANGJI], "multi")
    -- 普通单势力晋司马炎不满足应期（司马懿配单势力普通晋将不加成）。
    lu.assertNil(hints[WEI002][SIMAYAN])
    lu.assertNil(hints[JIN009][SIMAYAN])

    -- 场景 3：未决势力条件（部分合法势力客将触发、部分原势力不触发）只给 conditional，不误报保底。
    guestRoom:setBanner("all_kingdoms", { "wei", "jin" })
    G.store(guestRoom, {
      [WEI002] = { name = WEI002, source = "mixed", kingdoms = { "wei", "jin" }, guestKingdoms = { "jin" }, guest = true },
      [GUOHUAI] = { name = GUOHUAI, source = "mixed", kingdoms = { "wei", "jin" }, guestKingdoms = { "jin" }, guest = true },
    })
    lu.assertEquals(Selection.yingqiStatus(guestRoom, WEI002, GUOHUAI), "conditional")
    lu.assertEquals(Selection.yingqiStatus(guestRoom, GUOHUAI, WEI002), "conditional")
  end)
end

return { name = "ziqiao_wei_pair_hp" }
