-- WU037 朱治 · 安国
-- 锁定技，若一名与你势力相同的角色装备区有武器/防具牌，
-- 则其使用【杀】次数+1/手牌上限+2；否则其视为装备着你对应装备栏的牌。
-- 实际光环计算、视为装备同步与状态栏角标由 qiao__sp_rules 集中维护。
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = "qiao__skill_wu037_1",
  tags = { Skill.Compulsory },
}
skill.qiaoImplemented = true

skill:addAcquireEffect(function(self, player)
  SP.syncVirtualEquips(player.room)
end)

skill:addLoseEffect(function(self, player)
  SP.syncVirtualEquips(player.room)
end)

return skill
