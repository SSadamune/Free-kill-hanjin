-- WEI021A 崔琰 · 代行
-- 锁定技，若你君主在场，则其拥有“奸雄”，否则你拥有“奸雄”。
-- 状态授技的动态增删由 SP.syncDaixing 维护独立来源，不伤及接收者原有〖奸雄〗，
-- 崔琰暗置时不会通过此来源授予或允许预亮〖奸雄〗。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei021a_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

skill:addAcquireEffect(function(self, player)
  if player and player.room then SP.syncDaixing(player.room) end
end)

skill:addLoseEffect(function(self, player)
  if player and player.room then SP.syncDaixing(player.room) end
end)

return skill
