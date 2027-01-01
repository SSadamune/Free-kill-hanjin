local skill = fk.CreateSkill { name = "ziqiao__skill_qunwei066_1", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
skill:addEffect(fk.Damaged, {
  anim_type = "masochism",
  on_use = function(self, event, target, player, data)
    if data.damage == 1 then player:drawCards(2, skill.name)
    elseif data.damage > 1 then player:throwAllCards("h", skill.name) end
  end,
})

return skill
