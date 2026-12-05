-- WEI067 郝昭 · 冲轭
-- 阵法技，若你队列之中最小和最大的手牌数差值小于3，你队列的角色均跳过弃牌阶段。
-- 阵法召唤由 pkg/qiao_mode/rules/array_summon.lua 统一登记，
-- 跳过弃牌阶段与「冲轭」状态标记同步由 sp_rules.lua / common.lua 统一处理。
local skill = fk.CreateSkill {
  name = "qiao__skill_wei067_2",
}
skill.qiaoImplemented = true

return skill
