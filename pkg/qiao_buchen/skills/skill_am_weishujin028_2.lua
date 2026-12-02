local skill = fk.CreateSkill { name = "qiao__skill_am_weishujin028_2", tags = { Skill.Limited } }
skill.qiaoImplemented = true
skill:addEffect(fk.TurnStart, {
  can_trigger = function(self, event, target, player)
    return target and target ~= player and player:hasSkill(skill.name)
      and #target:getPile("qiao_quan") > target.hp and player:usedSkillTimes(skill.name, Player.HistoryGame) == 0
  end,
  on_use = function(self, event, target, player)
    local turn = player.room.logic:getCurrentEvent():findParent(GameEvent.Turn, true)
    if not turn then return end
    player:control(target)
    turn:addCleaner(function() player:uncontrol(target) end)
  end,
})

return skill
