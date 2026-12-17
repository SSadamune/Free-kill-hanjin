-- SHU006 马超 · 马术
--
-- 规则基线：docs/rules/standard-generals.md 蜀区 SHU006。
-- 锁定技，你计算与其他角色的距离-1。只修正距离计算，不改用牌目标条件。
local Distance = require "packages.qiao.pkg.qiao_mode.rules.distance_corrections"
local skill = fk.CreateSkill {
  name = Distance.MASHU,
  tags = { Skill.Compulsory },
}
skill.qiaoImplemented = true

skill:addEffect("distance", {
  correct_func = function(self, from, to)
    return Distance.correction(from, skill.name)
  end,
})

Fk:loadTranslationTable {
  ["qiao__skill_shu006_1"] = "马术",
  [":qiao__skill_shu006_1"] = "锁定技，你计算与其他角色的距离-1。",
}

return skill
