local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_jinhan092_1" }
skill.ziqiaoImplemented = true

skill:addEffect(fk.EnterDying, {
  can_trigger = function(self, event, target, p, data)
    return p ~= target and p:hasSkill(skill.name) and p:usedSkillTimes(skill.name, Player.HistoryRound) == 0
  end,
  on_use = function(self, event, target, p, data)
    M.dyingAid(p, target, skill.name)
  end,
})

return skill
