local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local Hu = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.hufen"
local skill = fk.CreateSkill { name = "ziqiao__skill_jin066_1", tags = { Skill.MainPlace } }
skill:addEffect("maxcards", {
  correct_func = function(self, p) return PublicSkills.isShown(p, skill.name) and 1 or 0 end,
})
Hu.after(skill, false, function(self, event, target, p) p:drawCards(1, skill.name) end)
return skill
