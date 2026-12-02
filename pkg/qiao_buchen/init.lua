local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local generals = require "packages.qiao.pkg.qiao_buchen.data"
local translations = require "packages.qiao.pkg.qiao_buchen.translations"
local package = Package:new("qiao_buchen", Package.GeneralPack)
package.extensionName = "qiao"
package.game_modes_whitelist = Modes.names
package:loadSkillSkelsByPath("./packages/qiao/pkg/qiao_buchen/skills")

translations.qiao_buchen = "君临天下·不臣篇"
translations.qiao_prefix_buchen = "不臣"
for _, data in ipairs(generals) do
  local name = "qiao_heg__" .. data.code
  local g = General:new(package, name, data.kingdoms[1], data.hp, nil, data.female and General.Female or General.Male)
  g.trueName, g.prefix = data.name, "qiao_prefix_buchen"
  g.subkingdom = data.kingdoms[2]
  g.qiaoKingdoms = data.kingdoms
  if data.code == "em_qun006" then
    g:addRelatedSkill("qiao__mojun_xijieling")
    g:addRelatedSkill("qiao__mojun_fencheng")
    g:addRelatedSkill("qiao__mojun_luanwu")
  end
  if data.code == "am_jinwei003" then g:addRelatedSkill("qiao__skill_wei002_1") end
  if data.code == "shu017" then g.deputyMaxHpAdjustedValue = -1 end
  translations[name], translations["#" .. name] = data.name, data.title
  g:addCompanions(data.companions or {})
  if data.guests then Guest.registerGuest(name, data.guests) end
  for _, skill in ipairs(data.skills) do g:addSkill(skill) end
end
local wunan = { id = "qiao_heg__retinue_wunan_jun", name = "无难军", skill = { id = "qiao__retinue_skill_wunan_jun" } }
local retinue = General:new(package, wunan.id, "unknown", 4)
retinue.trueName, retinue.prefix = wunan.name, "qiao_prefix_buchen"
retinue:addSkill(wunan.skill.id)
translations[wunan.id] = wunan.name

local commanders = {
  { "qunhan026", "chasing_near", "baima_yicong" },
  { "wujin046", "slash", "wunan_jun" },
  { "qun044045", "drowning", "huangjin_leishi" },
  { "wu042", "collateral", "danyang_qingjin" },
}
Fk:addPostLoadFunc(function()
  local commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
  commander.registerRetinue(wunan.id, { name = wunan.name })
  require("packages.qiao.pkg.qiao_generals.util.retinue_instance_sources").registerRetinue(wunan.id, wunan.skill.id)
  require("packages.qiao.pkg.qiao_mode.rules.skill_source_labels").decorate(wunan.skill.id, "翼从")
  for _, row in ipairs(commanders) do
    local general = "qiao_heg__" .. row[1]
    local card, unit = "qiao__" .. row[2], "qiao_heg__retinue_" .. row[3]
    commander.registerCommander(general, { card = card, retinues = { unit },
      source_text = Fk:translate(unit) .. "｜" .. Fk:translate(card) })
  end
  local versions = require "packages.qiao.pkg.qiao_mode.rules.general_versions"
  for _, data in ipairs(generals) do
    if data.code:startsWith("am_") then
      versions.register { normal = "qiao_heg__" .. data.code, loyalty = "qiao_heg__" .. data.code:sub(4) }
    elseif data.code == "em_qun006" then
      versions.register { normal = "qiao_heg__qun006", lord = "qiao_heg__em_qun006" }
    end
  end
end)
Fk:loadTranslationTable(translations)
return package
