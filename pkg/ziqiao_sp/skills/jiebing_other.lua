-- 骆俊〖皆兵〗同势力其他角色转化入口（由 SP.syncJiebing 同步维护）。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Jiebing = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.skills.skill_han016b_2"

local skill = fk.CreateSkill {
  name = SP.JIEBING_ATTACHED,
}

Jiebing.attachViewAs(skill)

Fk:loadTranslationTable {
  [SP.JIEBING_ATTACHED] = "皆兵",
  [":" .. SP.JIEBING_ATTACHED] = "你可以将包含两种颜色的所有手牌当【无懈可击】或无距离限制的【杀】使用。",
}

return skill
