-- HAN070 桥瑁 · 连屯
-- 锁定技，你的手牌上限+X；若你为小势力角色，小势力角色攻击范围+X且在阵法中视为同势力（X为你所在阵法的角色数，至少为1）。
-- 阵法同势力改写、手牌上限/攻击范围加值及「连屯 +X」状态同步由 common.lua / sp_rules.lua 统一处理。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_han070_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

return skill
