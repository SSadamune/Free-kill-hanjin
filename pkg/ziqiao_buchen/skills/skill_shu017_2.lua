local skill = fk.CreateSkill { name = "ziqiao__skill_shu017_2", tags = { Skill.DeputyPlace } }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name) and target ~= p and B.same(p, target) and data.damage >= target.hp
  end,
  on_use = function(self, event, target, p, data)
    data:preventDamage()
    Change.changeDeputy(p.room, p, { skill_name = skill.name })
  end,
})

return skill
