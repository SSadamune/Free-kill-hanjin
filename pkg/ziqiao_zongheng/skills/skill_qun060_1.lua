local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local skill = fk.CreateSkill { name = "ziqiao__skill_qun060_1", tags = { Skill.Compulsory } }

skill:addEffect("targetmod", {
  bypass_times = function(self, p, cardSkill, scope, card) return card and PublicSkills.isShown(p, skill.name) end,
  bypass_distances = function(self, p, cardSkill, card) return card and PublicSkills.isShown(p, skill.name) end,
})
skill:addEffect("maxcards", {
  correct_func = function(self, p)
    if not PublicSkills.isShown(p, skill.name) then return 0 end
    if p:getMark("ziqiao_kuangcai_used-turn") == 0 then return 1 end
    return p:getMark("ziqiao_kuangcai_damage-turn") == 0 and -1 or 0
  end,
})

return skill
