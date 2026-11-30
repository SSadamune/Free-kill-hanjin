local skill = fk.CreateSkill { name = "qiao__skill_qunwu051_1", tags = { Skill.Compulsory } }
skill.qiaoImplemented = true
skill:addEffect("distance", {
  correct_func = function(self, from, to)
    if from ~= to and to:hasSkill(skill.name) and to:hasShownSkill(skill.name) then return #to:getCardIds("e") end
  end,
})

return skill
