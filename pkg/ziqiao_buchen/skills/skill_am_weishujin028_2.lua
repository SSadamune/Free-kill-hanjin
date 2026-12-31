local skill = fk.CreateSkill { name = "ziqiao__skill_am_weishujin028_2", tags = { Skill.Limited } }
skill.ziqiaoImplemented = true
skill:addEffect(fk.TurnStart, {
  can_trigger = function(self, event, target, player)
    return target and target ~= player and player:hasSkill(skill.name)
      and #target:getPile("ziqiao_quan") > target.hp and player:usedSkillTimes(skill.name, Player.HistoryGame) == 0
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    local turn = room.logic:getCurrentEvent():findParent(GameEvent.Turn, true)
    if not turn then return end
    player:control(target)
    turn.data.ziqiaoZongziControllers = turn.data.ziqiaoZongziControllers or {}
    table.insert(turn.data.ziqiaoZongziControllers, player)
    turn:addCleaner(function() player:uncontrol(target) end)
  end,
})

return skill
