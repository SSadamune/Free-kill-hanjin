-- 刘曦〖夙兴〗同势力其他角色转化入口（由 SP.syncLiuxi 同步维护）。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Suxing = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.skills.skill_han088_2"

local skill = fk.CreateSkill {
  name = SP.SUXING_ATTACHED,
}

Suxing.attachViewAs(skill)

Fk:loadTranslationTable {
  [SP.SUXING_ATTACHED] = "夙兴",
  [":" .. SP.SUXING_ATTACHED] = "若你的攻击范围已包含所有其他势力角色，你可以将任意张“戈”当等量牌名字数的伤害牌使用。",
}

return skill
