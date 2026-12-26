local T = __dofile("../../../tests/support/miaoxian.lua")
Testqiao_miaoxian_roster = T.suite()

local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.selection"
local Meta = require "packages.qiao.pkg.qiao_mode.general_metadata"

function Testqiao_miaoxian_roster:testModesAndPrintedCards()
  local pack = Fk.packages.qiao_miaoxian
  lu.assertEquals(#pack.generals, 12)
  lu.assertEquals(Fk:translate(pack.name), "妙仙")
  for _, id in ipairs(Modes.names) do
    lu.assertTrue(table.contains(Fk.game_modes[id].whitelist, pack.name), id)
    lu.assertTrue(table.contains(pack.game_modes_whitelist, id), id)
  end
  local guests = { han059 = {"qun"}, wei059 = {"jin"}, shu056 = {"qun"},
    qun073 = {"wei"}, qun240 = {"wu"}, jin101 = {"wei", "wu"} }
  local women = { shu061 = true, wu081 = true, qun073 = true, jin061 = true }
  for _, code in ipairs({ "han059", "han061", "wei059", "wei100", "shu056", "shu061",
    "wu081", "wu100", "qun073", "qun240", "jin061", "jin101" }) do
    local name = "qiao_heg__" .. code
    local g = Fk.generals[name]
    lu.assertEquals(g.package.name, pack.name)
    lu.assertEquals(g.kingdom, code:match("^%a+"))
    lu.assertEquals(g.maxHp, 3, name)
    lu.assertEquals(g.gender, women[code] and General.Female or General.Male, name)
    lu.assertEquals(Fk:translate("#" .. name), Meta.detail(name).credits.normal.title, name)
    lu.assertEquals(Guest.guestKingdoms(name), guests[code] or {}, name)
    for i = 1, (code == "wu100" or code == "wei100") and 1 or 2 do
      local skill = "qiao__skill_" .. code .. "_" .. i
      lu.assertTrue(table.contains(g:getSkillNameList(true), skill), skill)
      lu.assertNotEquals(Fk:translate(":" .. skill), ":" .. skill)
    end
  end
end

function Testqiao_miaoxian_roster:testPrintedAndGuestCompanions()
  for _, pair in ipairs({ {"han059", "qunhan068"}, {"han059", "am_qunhan068"},
      {"shu061", "shu012"}, {"qun240", "qun009"} }) do
    local a, b = Fk.generals["qiao_heg__" .. pair[1]], Fk.generals["qiao_heg__" .. pair[2]]
    lu.assertTrue(a:isCompanionWith(b))
    lu.assertTrue(b:isCompanionWith(a))
  end
  T.run(function(room)
    local zhang, ma = Fk.generals.qiao_heg__qun073, Fk.generals.qiao_heg__shu006
    room:setBanner("all_kingdoms", {"wei", "shu", "qun"})
    lu.assertFalse(zhang:isCompanionWith(ma))
    room:setBanner("all_kingdoms", {"wei", "qun"})
    Guest.store(room, {})
    lu.assertTrue(Selection.canPair(room, zhang.name, ma.name))
    lu.assertTrue(zhang:isCompanionWith(ma))
    lu.assertTrue(ma:isCompanionWith(zhang))
    room.settings.qiao_guest_replacement = false
    lu.assertFalse(zhang:isCompanionWith(ma))
  end)
end

return { name = "qiao_miaoxian_roster" }
