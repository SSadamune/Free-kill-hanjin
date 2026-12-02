local skill = fk.CreateSkill { name = "qiao__skill_hanjin058_1", tags = {Skill.Compulsory} }
skill.qiaoImplemented = true
local A = require "packages.qiao.pkg.qiao_mode.rules.adaptation"
skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name) and p:usedSkillTimes(skill.name, Player.HistoryTurn) == 0 and (A.getResult(data) or {}).triggered
  end,
  on_use = function(self, event, target, p)
    p:drawCards(1, skill.name)
    if not target.dead then target:drawCards(1, skill.name) end
  end,
})

return skill
