local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local data = require "packages.qiao.pkg.qiao_sp.data"

local package = Package:new("qiao_sp", Package.GeneralPack)
package.extensionName = "qiao"
package.game_modes_whitelist = Modes.names
package:loadSkillSkelsByPath("./packages/qiao/pkg/qiao_sp/skills")

local translations = table.simpleClone(data.translations)
translations.qiao_sp = "SP"
translations.qiao_prefix_sp_fenbi = "分璧"
translations.qiao_prefix_sp_baishuo = "稗说"
translations.qiao_prefix_sp_biece = "别册"
translations.qiao_prefix_sp_zongji = "总集"
translations.qiao_prefix_sp_zunjiu = "樽酒"

for _, g in ipairs(data.generals) do
  local id = "qiao_heg__" .. g.code
  local gender = g.female and General.Female or General.Male
  local general = General:new(package, id, g.kingdom, g.hp, nil, gender)
  general.trueName = g.name
  general.prefix = assert(g.prefix, "Missing SP corner badge prefix for " .. tostring(g.code))
  translations[id] = g.displayName or g.name
  translations["#" .. id] = g.title
  if g.guests and #g.guests > 0 then
    Guest.registerGuest(id, g.guests)
  end
  general:addCompanions(g.companions or {})
  for _, skillName in ipairs(g.skills) do
    general:addSkill(skillName)
  end
  for _, related in ipairs(g.relatedSkills or {}) do
    general:addRelatedSkill(related)
  end
end

Fk:loadTranslationTable(translations)

return package
