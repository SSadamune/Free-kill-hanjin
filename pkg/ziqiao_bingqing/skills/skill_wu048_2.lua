local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu048_2", tags = { Skill.Compulsory } }
skill:addEffect("maxcards", {
  correct_func = function(self, p)
    if not PublicSkills.isShown(p, skill.name) then return 0 end
    local n = 0
    for _, to in ipairs(Fk:currentRoom():getPresentPlayers()) do
      if to:hasSkill("ziqiao__retinue_skill_danyang_qingjin", true) then n = n + #to:getCardIds("e") end
    end
    return n
  end,
})
return skill
