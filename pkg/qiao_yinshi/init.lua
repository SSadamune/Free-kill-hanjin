local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local data = require "packages.qiao.pkg.qiao_yinshi.data"
local package = Package:new("qiao_yinshi", Package.GeneralPack)
package.extensionName = "qiao"
package.game_modes_whitelist = Modes.names

local translations = table.simpleClone(data.translations)
translations.qiao_yinshi = "隐世"
translations.qiao_prefix_yinxian = "隐仙"
for _, g in ipairs(data.generals) do
  local id = "qiao_heg__" .. g.code
  local skillName = "qiao__skill_" .. g.code .. "_1"
  local deputy = g.code == "ys005"
  local general = General:new(package, id, "unknown", deputy and 3 or 0, nil, General.Male)
  general.trueName, general.prefix = g.name, "qiao_prefix_yinxian"
  translations[id], translations["#" .. id] = g.name, g.title
  -- 其余五张只在选将请求中发动，注册图鉴和日志用的技能名，不挂局中时机。
  if deputy then
    package:loadSkillSkelsByPath("./packages/qiao/pkg/qiao_yinshi/skills")
  else
    package:loadSkillSkels { fk.CreateSkill { name = skillName } }
  end
  general:addSkill(skillName)
end
Fk:loadTranslationTable(translations)
return package
