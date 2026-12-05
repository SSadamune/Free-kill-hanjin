local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local SP = require "packages.qiao.pkg.qiao_sp.common"
local data = require "packages.qiao.pkg.qiao_sp.data"

SP.installArrayRules()
SP.installHegMarkHooks()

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
  general.mainMaxHpAdjustedValue = g.mainHpAdjust or 0
  general.deputyMaxHpAdjustedValue = g.deputyHpAdjust or 0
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

for _, r in ipairs(data.retinues or {}) do
  translations[r.id] = r.name
  translations[r.skill.id] = r.skill.name
  translations[":" .. r.skill.id] = r.skill.text
  local retinueGeneral = General:new(package, r.id, "unknown", 4)
  retinueGeneral.trueName = r.name
  retinueGeneral.prefix = r.prefix
  retinueGeneral:addSkill(r.skill.id)
end

Fk:addPostLoadFunc(function()
  local Commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
  local RetinueSources = require "packages.qiao.pkg.qiao_generals.util.retinue_instance_sources"
  local SkillSourceLabels = require "packages.qiao.pkg.qiao_mode.rules.skill_source_labels"
  for _, r in ipairs(data.retinues or {}) do
    Commander.registerRetinue(r.id, { name = r.name, limited = r.limited == true })
    RetinueSources.registerRetinue(r.id, r.skill.id)
    SkillSourceLabels.decorate(r.skill.id, SkillSourceLabels.LABELS.RETINUE)
  end
  for _, entry in ipairs(data.generals) do
    local c = entry.commander
    if c then
      Commander.registerCommander("qiao_heg__" .. entry.code, c)
    end
  end
  -- 客将珠联随本局替换状态判定（与兵情篇共用口径）。
  for _, entry in ipairs(data.generals) do
    local owner = Fk.generals["qiao_heg__" .. entry.code]
    for _, partnerId in ipairs(entry.guestCompanions or {}) do
      local partner = Fk.generals[partnerId]
      if owner and partner then
        local function paired(a, b)
          if not ((a == owner and b == partner) or (a == partner and b == owner)) then return false end
          local room = Fk:currentRoom()
          if not room or not room.getBanner or not Guest.replacementEnabled(room) then return false end
          local allowed = room:getBanner("all_kingdoms")
          if type(allowed) ~= "table" or #allowed == 0 then return false end
          local first = Guest.resolve(owner.name, allowed, true)
          local second = Guest.resolve(partner.name, allowed, true)
          return first and second and (first.guest or second.guest) or false
        end
        owner:addCompanionRule(paired)
        partner:addCompanionRule(paired)
      end
    end
  end
end)

Fk:loadTranslationTable(translations)

return package
