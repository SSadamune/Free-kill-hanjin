local skill = fk.CreateSkill { name = "ziqiao__skill_am_qunhan068_2" }
skill.ziqiaoImplemented = true
skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not data.firstTarget or not player:hasSkill(skill.name)
      or player.phase ~= Player.Play or not data.use then return false end
    local n = #data.use.tos
    return n > 0 and n == #player.room.logic:getEventsOfScope(GameEvent.UseCard, n + 1,
      function(e) return e.data.from == player end, Player.HistoryPhase)
  end,
  on_use = function(self, event, target, player, data)
    player:drawCards(#data.use.tos, skill.name)
  end,
})

return skill
