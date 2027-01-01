local skill = fk.CreateSkill { name = "ziqiao__skill_wu122_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
skill:addEffect("targetmod", {
  bypass_distances = function(self, player, cardSkill, card)
    return player:hasSkill(skill.name) and player:getMark("ziqiao_baoshi_reward") > 0 and card and card.trueName == "slash"
  end,
  extra_target_func = function(self, player, cardSkill, card)
    if player:hasSkill(skill.name) and player:getMark("ziqiao_baoshi_punishment") > 0 and card and card.trueName == "slash" then
      return #Fk:currentRoom().alive_players
    end
    return 0
  end,
})

return skill
