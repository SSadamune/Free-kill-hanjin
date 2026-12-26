local Distance = require "packages.qiao.pkg.qiao_mode.rules.distance_corrections"
local skill = fk.CreateSkill { name = Distance.BILUAN, tags = { Skill.Compulsory } }
skill.qiaoImplemented = true
skill:addEffect("distance", {
  correct_func = function(self, from, to)
    if from ~= to then return Distance.correction(to, skill.name) end
  end,
})

return skill
