local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local generals = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.data"
local translations = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.translations"
local package = Package:new("ziqiao_buchen", Package.GeneralPack)
package.extensionName = "ziqiao_hanjin"
package.game_modes_whitelist = Modes.names
package:loadSkillSkelsByPath("./packages/ziqiao_hanjin/pkg/ziqiao_buchen/skills")

translations.ziqiao_buchen = "君临天下·不臣篇"
translations.ziqiao_prefix_buchen = "不臣"
translations.ziqiao_prefix_buchen_upper = "不臣·上"
translations.ziqiao_prefix_buchen_middle = "不臣·中"
translations.ziqiao_prefix_buchen_lower = "不臣·下"

-- 角标前缀按 docs/rules/buchen-generals.md 三篇目录划分：
-- 上篇 21 张（hanwei032～jin086）、中篇 22 张（weihan088～em_qun006，含君董卓）及翼从无难军、
-- 下篇 36 张（hanwei031～jin026，含 7 张专属野心家与 7 张效忠版）。
local prefixByCode = {}
for _, section in ipairs({
  { prefix = "ziqiao_prefix_buchen_upper", codes = {
    "hanwei032", "shuhan058", "wuhan030", "hanqun041", "hanjin057", "weishu079", "weiwu072",
    "qunwei048", "weijin053", "shuwu071", "qunshu072", "shujin083", "qunwu051", "wujin080",
    "jinqun078", "han042", "wei086", "shu017", "wu086", "qun050", "jin086",
  } },
  { prefix = "ziqiao_prefix_buchen_middle", codes = {
    "weihan088", "shuhan053", "hanwu071", "qunhan026", "jinhan092", "shuwei052", "weiwu050",
    "weiqun112", "weijin069", "shuwu081", "shuqun038", "shujin082", "qunwu254", "wujin046",
    "jinqun079", "han038", "wei041", "shu037", "wu038", "qun044045", "jin038", "em_qun006",
  } },
  { prefix = "ziqiao_prefix_buchen_lower", codes = {
    "hanwei031", "shuhan077", "wuhan062", "qunhan030", "hanjin058", "shuwei041", "weiwu080",
    "qunwei066", "jinwei030", "wushu050", "shuqun072", "shujin096", "wuqun070", "jinwu055",
    "jinqun080", "han086", "wei060", "shu086", "wu042", "qun086", "jin027",
    "am_qunhan068", "qunhan068", "am_wei077", "wei077", "am_weishujin028", "weishujin028",
    "am_wu122", "wu122", "am_qunweiwu035", "qunweiwu035", "am_jin039", "jin039",
    "am_jinwei003", "jinwei003", "jin026",
  } },
}) do
  for _, code in ipairs(section.codes) do
    assert(prefixByCode[code] == nil, "Duplicate buchen prefix registration: " .. code)
    prefixByCode[code] = section.prefix
  end
end

for _, data in ipairs(generals) do
  local name = "ziqiao_heg__" .. data.code
  local g = General:new(package, name, data.kingdoms[1], data.hp, nil, data.female and General.Female or General.Male)
  g.trueName = data.name
  g.prefix = assert(prefixByCode[data.code], "Missing buchen section prefix for " .. tostring(data.code))
  g.subkingdom = data.kingdoms[2]
  g.ziqiaoKingdoms = data.kingdoms
  if data.code == "em_qun006" then
    g:addRelatedSkill("ziqiao__mojun_xijieling")
    g:addRelatedSkill("ziqiao__mojun_fencheng")
    g:addRelatedSkill("ziqiao__mojun_luanwu")
  end
  if data.code == "am_jinwei003" then g:addRelatedSkill("ziqiao__skill_wei002_1") end
  if data.code == "shu017" then g.deputyMaxHpAdjustedValue = -1 end
  translations[name], translations["#" .. name] = data.displayName or data.name, data.title
  g:addCompanions(data.companions or {})
  if data.guests then Guest.registerGuest(name, data.guests) end
  for _, skill in ipairs(data.skills) do g:addSkill(skill) end
end
local wunan = { id = "ziqiao_heg__retinue_wunan_jun", name = "无难军", skill = { id = "ziqiao__retinue_skill_wunan_jun" } }
local retinue = General:new(package, wunan.id, "unknown", 4)
retinue.trueName, retinue.prefix = wunan.name, "ziqiao_prefix_buchen_middle"
retinue:addSkill(wunan.skill.id)
translations[wunan.id] = wunan.name

local commanders = {
  { "qunhan026", "chasing_near", "baima_yicong" },
  { "wujin046", "slash", "wunan_jun" },
  { "qun044045", "drowning", "huangjin_leishi" },
  { "wu042", "collateral", "danyang_qingjin" },
}
Fk:addPostLoadFunc(function()
  local commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
  commander.registerRetinue(wunan.id, { name = wunan.name })
  require("packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources").registerRetinue(wunan.id, wunan.skill.id)
  require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_source_labels").decorate(wunan.skill.id, "翼从")
  for _, row in ipairs(commanders) do
    local general = "ziqiao_heg__" .. row[1]
    local card, unit = "ziqiao__" .. row[2], "ziqiao_heg__retinue_" .. row[3]
    commander.registerCommander(general, { card = card, retinues = { unit },
      source_text = Fk:translate(unit) .. "｜" .. Fk:translate(card) })
  end
  local versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
  for _, data in ipairs(generals) do
    if data.code:startsWith("am_") then
      versions.register { normal = "ziqiao_heg__" .. data.code, loyalty = "ziqiao_heg__" .. data.code:sub(4) }
    elseif data.code == "em_qun006" then
      versions.register { normal = "ziqiao_heg__qun006", lord = "ziqiao_heg__em_qun006", lordSkill = "ziqiao__skill_em_qun006_1" }
    end
  end
end)
Fk:loadTranslationTable(translations)
return package
