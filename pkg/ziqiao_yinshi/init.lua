local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local data = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.data"
local package = Package:new("ziqiao_yinshi", Package.GeneralPack)
package.extensionName = "ziqiao_hanjin"
package.game_modes_whitelist = Modes.names

local translations = table.simpleClone(data.translations)
translations.ziqiao_yinshi = "隐世"
translations.ziqiao_prefix_yinxian = "隐仙"
for _, g in ipairs(data.generals) do
  local id = "ziqiao_heg__" .. g.code
  local skillName = "ziqiao__skill_" .. g.code .. "_1"
  local deputy = g.code == "ys005"
  local general = General:new(package, id, "unknown", deputy and 3 or 0, nil, General.Male)
  general.trueName, general.prefix = g.name, "ziqiao_prefix_yinxian"
  translations[id], translations["#" .. id] = g.name, g.title
  -- 其余五张只在选将请求中发动，注册图鉴和日志用的技能名，不挂局中时机。
  if deputy then
    package:loadSkillSkelsByPath("./packages/ziqiao_hanjin/pkg/ziqiao_yinshi/skills")
  else
    package:loadSkillSkels { fk.CreateSkill { name = skillName } }
  end
  general:addSkill(skillName)
end
Fk:loadTranslationTable(translations)
return package
