-- Test-only independent content for guest factions and wild allegiance.
-- Never synced or included by the release entry point.
if Fk.packages.ziqiao_test_guest_content then return end
__dofile("../../../tests/support/ziqiao_content.lua")

local pack = Package:new("ziqiao_test_guest_content", Package.CardPack)
pack.extensionName = "ziqiao_hanjin"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
pack.game_modes_whitelist = Modes.names
Fk.packages[pack.name] = pack
table.insert(Fk.package_names, pack.name)

local function addGeneral(name, kingdom, subkingdom)
  local general = General:new(pack, name, kingdom, 4)
  general.subkingdom = subkingdom
  Fk.generals[name] = general
  return general
end

-- Normal generals whose printed factions can all be banned. Their registered
-- guest faction is then the only usable one for this game.
addGeneral("ziqiao_test__guest_dual_1", "wei", "shu")
addGeneral("ziqiao_test__guest_dual_2", "wei", "shu")
addGeneral("ziqiao_test__guest_dual_3", "wei", "shu")
addGeneral("ziqiao_test__guest_dual_4", "wei", "shu")
addGeneral("ziqiao_test__guest_partial", "wei", "wu")
addGeneral("ziqiao_test__guest_banned", "wei", "shu")
addGeneral("ziqiao_test__guest_multi_1", "wei", "shu")
addGeneral("ziqiao_test__guest_multi_2", "wei", "shu")

local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
Guest.registerGuest("ziqiao_test__wei_1", { "han" })
Guest.registerGuest("ziqiao_test__wei_2", { "han" })
Guest.registerGuest("ziqiao_test__guest_dual_1", { "han" })
Guest.registerGuest("ziqiao_test__guest_dual_2", { "han" })
Guest.registerGuest("ziqiao_test__guest_dual_3", { "han" })
Guest.registerGuest("ziqiao_test__guest_dual_4", { "han" })
Guest.registerGuest("ziqiao_test__guest_partial", { "qun" })
Guest.registerGuest("ziqiao_test__guest_banned", { "wei", "shu" })
Guest.registerGuest("ziqiao_test__guest_multi_1", { "han", "jin" })
Guest.registerGuest("ziqiao_test__guest_multi_2", { "han", "jin" })

-- Loyalty versions of wild-exclusive test generals. The shared version registry
-- is the one the in-game promotion implementation reads; this content must not
-- register a second mapping.
local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
local loyalty = {
  { "ziqiao_test__wild_1", "ziqiao_test__loyal_1", "wei" },
  { "ziqiao_test__wild_2", "ziqiao_test__loyal_2", "jin", "wei" },
  { "ziqiao_test__wild_3", "ziqiao_test__loyal_3", "wu" },
  { "ziqiao_test__wild_4", "ziqiao_test__loyal_4", "han" },
  { "ziqiao_test__wild_5", "ziqiao_test__loyal_5", "wei", "shu" },
  { "ziqiao_test__wild_6", "ziqiao_test__loyal_6", "qun" },
  { "ziqiao_test__wild__same", "ziqiao_test__loyal__same", "han" },
}
for _, spec in ipairs(loyalty) do
  addGeneral(spec[2], spec[3], spec[4])
end
addGeneral("ziqiao_test__wild__same", "wild")
for _, spec in ipairs(loyalty) do
  Versions.register { normal = spec[1], loyalty = spec[2] }
end

Fk:loadTranslationTable {
  ["ziqiao_test__guest_dual_1"] = "测试客将·甲",
  ["ziqiao_test__guest_dual_2"] = "测试客将·乙",
  ["ziqiao_test__guest_dual_3"] = "测试客将·丙",
  ["ziqiao_test__guest_dual_4"] = "测试客将·丁",
  ["ziqiao_test__guest_partial"] = "测试客将·部分",
  ["ziqiao_test__guest_banned"] = "测试客将·全禁",
  ["ziqiao_test__guest_multi_1"] = "测试客将·多势力甲",
  ["ziqiao_test__guest_multi_2"] = "测试客将·多势力乙",
  ["ziqiao_test__loyal_1"] = "测试效忠·魏",
  ["ziqiao_test__loyal_2"] = "测试效忠·晋",
  ["ziqiao_test__loyal_3"] = "测试效忠·吴",
  ["ziqiao_test__loyal_4"] = "测试效忠·汉",
  ["ziqiao_test__loyal_5"] = "测试效忠·魏蜀",
  ["ziqiao_test__loyal_6"] = "测试效忠·群",
  ["ziqiao_test__loyal__same"] = "测试效忠·同名",
  ["ziqiao_test__wild__same"] = "测试野心家·同名",
}

for _, mode in ipairs(Modes.names) do
  table.insert(Fk.game_modes[mode].whitelist, pack.name)
end
Fk:loadDisabled()
