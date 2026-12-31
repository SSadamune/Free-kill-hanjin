local skill = fk.CreateSkill { name = "ziqiao__skill_weiqun112_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
skill:addEffect(fk.DamageCaused, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and data.card and data.card.trueName == "slash"
      and data.to and data.to ~= player and data.to.hp == player.hp
  end,
  on_use = function(self, event, target, player, data) data:changeDamage(1) end,
})

return skill
