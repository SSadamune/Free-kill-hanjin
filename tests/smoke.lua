-- --testfile loads this after the native test runner has initialized FkTest.
-- Return a name descriptor so FreeKill selects the matching global LuaUnit suite.
Testziqiao_smoke = {
  setup = FkTest.initRoom,
  tearDown = FkTest.clearRoom,
}

function Testziqiao_smoke:testExtensionLoaded()
  lu.assertNotNil(Fk.packages.ziqiao_generals)
  -- The install directory is the external extension key, not the Lua ID prefix.
  local group = assert(Fk.extensions.ziqiao_hanjin)
  lu.assertNil(Fk.extensions.ziqiao)
  for _, id in ipairs(group) do
    lu.assertTrue(id:startsWith("ziqiao_"), id)
    lu.assertEquals(Fk.packages[id].extensionName, "ziqiao_hanjin", id)
  end
  lu.assertEquals(Fk.packages.ziqiao_generals.extensionName, "ziqiao_hanjin")
  local names = {
    ["ziqiao_hanjin"] = "平行时空国战",
    ziqiao_mode = "国战平行时空",
    ziqiao_heg_mode = "汉晋大合集",
    ziqiao_rule_settings = "国战模式规则",
    ziqiao_generals = "标准包",
    ziqiao_zhenshi = "君临天下",
    ziqiao_buchen = "君临天下·不臣篇",
    ziqiao_bingqing = "君临天下·兵情篇",
    ziqiao_zongheng = "纵横捭阖",
    ziqiao_sp = "SP",
    ziqiao_cards = "国战平行时空",
  }
  for key, expected in pairs(names) do
    lu.assertEquals(Fk:translate(key), expected)
  end

  local ziqiaoIndex, hegemonyIndex
  for i, name in ipairs(Fk.extension_names) do
    if name == "ziqiao_hanjin" then ziqiaoIndex = i end
    if name == "hegemony" then hegemonyIndex = i end
  end
  lu.assertNotNil(ziqiaoIndex, "ziqiao_hanjin missing from extension_names")
  lu.assertNotNil(hegemonyIndex, "hegemony missing from extension_names")
  lu.assertEquals(ziqiaoIndex, hegemonyIndex + 1)
end

function Testziqiao_smoke:testActiveClientModule()
  local api = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
  local key = UsingNewCore and "packages.freekill-core.ltk.client.util" or "ltk.client.util"
  lu.assertTrue(rawequal(api, require(key)))
  local data = api:getGeneralData("ziqiao_guest__han021")
  lu.assertEquals(data.extension, "ziqiao_hanjin")
end

function Testziqiao_smoke:testRegisteredGeneralPacks()
  local ClientUtil = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
  local listed = ClientUtil:getAllGeneralPack()
  local group = assert(Fk.extensions.ziqiao_hanjin, "missing ziqiao_hanjin extension group")
  -- Mirror GeneralsOverview.loadPackages: UI order is the extension group order
  -- filtered by the client's GeneralPack enumeration, not package_names order.
  local visible = {}
  for _, name in ipairs(group) do
    if table.contains(listed, name) then table.insert(visible, name) end
  end
  local expected = {
    "ziqiao_generals",
    "ziqiao_zhenshi",
    "ziqiao_bingqing",
    "ziqiao_buchen",
    "ziqiao_zongheng",
    "ziqiao_sp",
    "ziqiao_miaoxian",
  }
  table.insert(expected, "ziqiao_yinshi")
  lu.assertEquals(#visible, #expected)
  for i, name in ipairs(expected) do lu.assertEquals(visible[i], name) end
  for _, name in ipairs({ "ziqiao_buchen", "ziqiao_zongheng", "ziqiao_sp" }) do
    local pack = assert(Fk.packages[name], "missing general pack " .. name)
    lu.assertEquals(pack.type, Package.GeneralPack)
    lu.assertEquals(pack.extensionName, "ziqiao_hanjin")
    lu.assertTrue(table.contains(pack.game_modes_whitelist, "ziqiao_heg_mode"))
    lu.assertEquals(#pack.cards, 0)
    lu.assertTrue(table.contains(Fk.package_names, name))
    lu.assertTrue(table.contains(listed, name))
    lu.assertTrue(table.contains(group, name))
    lu.assertEquals(#ClientUtil:getGenerals(name), #pack.generals)
  end
  lu.assertEquals(#ClientUtil:getGenerals("ziqiao_zongheng"), 12)
  lu.assertEquals(#ClientUtil:getGenerals("ziqiao_sp"), 61)
  lu.assertTrue(table.contains(ClientUtil:getGenerals("ziqiao_buchen"), "ziqiao_heg__wuhan030"))
  local bingqing = assert(Fk.packages.ziqiao_bingqing)
  lu.assertEquals(bingqing.type, Package.GeneralPack)
  lu.assertEquals(bingqing.extensionName, "ziqiao_hanjin")
  lu.assertTrue(table.contains(bingqing.game_modes_whitelist, "ziqiao_heg_mode"))
  lu.assertEquals(#ClientUtil:getGenerals("ziqiao_bingqing"), 44)
  lu.assertTrue(table.contains(ClientUtil:getGenerals("ziqiao_bingqing"), "ziqiao_heg__wei037"))
  lu.assertTrue(table.contains(ClientUtil:getGenerals("ziqiao_bingqing"), "ziqiao_heg__jin040"))
  local simazhong = Fk.generals.ziqiao_heg__jin040
  lu.assertEquals({ simazhong.prefix, simazhong.hp, simazhong.kingdom }, { "ziqiao_prefix_fa", 3, "jin" })
  lu.assertTrue(simazhong:isCompanionWith(Fk.generals.ziqiao_heg__jin024))
  lu.assertEquals(#bingqing.cards, 0)
end

function Testziqiao_smoke:testFaRosterSkillsVersionsAndFlags()
  local data = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.fa"
  local versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
  local flags = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.lord_flag_display"
  local texts = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.fa_flags"
  local generals, lords, effects, banners = 0, 0, 0, 0
  for _, entry in ipairs(data.generals) do
    local g = assert(Fk.generals[entry.id])
    lu.assertEquals({g.prefix, g.package.name}, {"ziqiao_prefix_fa", "ziqiao_bingqing"})
    generals = generals + 1
    if versions.is_lord(entry.id) then
      lu.assertTrue(g.hidden)
      lords = lords + 1
    end
    local owned = g:getSkillNameList(true)
    for _, info in ipairs(entry.skills) do
      lu.assertTrue(table.contains(owned, info.id), info.id)
      lu.assertNotNil(Fk.skills[info.id])
      lu.assertTrue(#Fk.skills[info.id]:getSkeleton().effects > 0, info.id)
      lu.assertEquals(Fk:translate(":" .. info.id), info.text)
      if not texts[info.id] then effects = effects + 1 end
    end
  end
  for flag, source in pairs(flags.flags) do
    if texts[flag] then
      lu.assertNotNil(Fk.skills[source])
      lu.assertEquals(Fk:translate(":" .. flag), texts[":" .. flag])
      banners = banners + 1
    end
  end
  lu.assertEquals({generals, lords, effects, banners}, {13, 7, 31, 7})
end

function Testziqiao_smoke:testJianxiongObtainsDamageCard()
  local room = FkTest.room
  local me, attacker = room.players[1], room.players[2]
  FkTest.RunAddSkills(me, "jianxiong")
  local hp = me.hp
  local slash = Fk:getCardById(1)
  lu.assertEquals(slash.trueName, "slash")
  FkTest.setNextReplies(me, { "__cancel", "1" })
  FkTest.runInRoom(function()
    room:useCard { from = attacker, tos = { me }, card = slash }
  end)
  lu.assertEquals(me.hp, hp - 1)
  lu.assertTrue(table.contains(me:getCardIds("h"), slash.id))
  lu.assertEquals(room:getCardArea(slash), Card.PlayerHand)
end

return { name = "ziqiao_smoke" }
