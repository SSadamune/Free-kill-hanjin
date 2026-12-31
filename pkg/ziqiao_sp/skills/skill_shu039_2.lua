-- SHU039 关银屏 · 共愤
-- 锁定技，若与你势力相同的角色已损失体力值之和大于与你势力相同的角色数，
-- 这些角色均能触发<残躯>。
-- 状态类锁定技：暗置时不生效也不能在残躯检测时借机明置，
-- 可于自己出牌阶段空闲点按通则经 reveal_skill& 主动明置；
-- 实际判定接入 adaptation.lua 与 sp_rules.lua / skill_status.lua。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu039_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

return skill
