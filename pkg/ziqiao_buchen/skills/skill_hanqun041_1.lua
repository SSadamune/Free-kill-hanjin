local skill = fk.CreateSkill { name = "ziqiao__skill_hanqun041_1", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
skill:addEffect("targetmod", {
  bypass_distances = function(self, p, cardSkill, card, to)
    return to and to.hp == 1 and p:hasShownSkill(skill.name)
  end,
})
skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, p, data)
    return p == target and p:hasSkill(skill.name) and data.to.hp == 1
  end,
  on_use = function(self, event, target, p, data)
    data.use.disresponsiveList = data.use.disresponsiveList or {}
    table.insertIfNeed(data.use.disresponsiveList, data.to)
  end,
})

return skill
