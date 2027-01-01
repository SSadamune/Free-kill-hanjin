-- WU054 张温 · 颂章
-- 锁定技，你的红色手牌视为有合纵标记；你对与你势力不同的角色合纵时多摸一张牌。
-- 生效逻辑集中接入 pkg/ziqiao_mode/skills/ziqiao_alliance.lua 与 pkg/ziqiao_mode/client.lua（牌面「合纵」标记）。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu054_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

return skill
