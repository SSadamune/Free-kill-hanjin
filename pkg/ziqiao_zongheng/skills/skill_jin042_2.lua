local skill = fk.CreateSkill { name = "ziqiao__skill_jin042_2", tags = { Skill.Compulsory } }

skill:addEffect(fk.EnterDying, {
  can_trigger = function(self, event, target, p) return target == p and p:hasSkill(skill.name) end,
  on_use = function(self, event, target, p)
    p.room:changeMaxHp(p, -1)
    if not p.dead and p.maxHp > p.hp then
      p.room:recover { who = p, num = p.maxHp - p.hp, recoverBy = p, skillName = skill.name }
    end
  end,
})

return skill
