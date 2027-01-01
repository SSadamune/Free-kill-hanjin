local skill = fk.CreateSkill { name = "ziqiao__skill_qunshu072_2" }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
local other = "ziqiao_tunjiang_other-turn"

-- 记录指定当时的势力，即使持有者是在回合中才获得屯江。
skill:addEffect(fk.TargetSpecified, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and player:getMark(other) == 0 and data.to and H.compareKingdomWith(player, data.to, true)
  end,
  on_refresh = function(self, event, target, player) player.room:setPlayerMark(player, other, 1) end,
})
skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and data.phase == Player.Finish and player:getMark(other) == 0
      and #player.room.logic:getEventsOfScope(GameEvent.UseCard, 1, function(e) return e.data.from == player end, Player.HistoryTurn) > 0
  end,
  on_cost = function(self, event, target, player)
    return player.room:askToSkillInvoke(player, { skill_name = skill.name, prompt = "#ziqiao_tunjiang-draw" })
  end,
  on_use = function(self, event, target, player)
    local n = 0
    for _, count in pairs(H.getKingdomPlayersNum(player.room)) do if count > 0 then n = n + 1 end end
    if n > 0 then player:drawCards(n, skill.name) end
  end,
})

return skill
