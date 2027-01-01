local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "ziqiao__skill_han059_1" }

skill:addEffect(fk.AfterCardsMove, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, moves)
    if not player:hasSkill(skill.name) or player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then
      return false
    end
    return table.find(moves, function(move)
      local to = move.to
      return move.moveReason == fk.ReasonDraw and move.toArea == Card.PlayerHand and #move.moveInfo > 0
        and to and to ~= player and to ~= player.room.current and H.isBigKingdomPlayer(to)
    end) ~= nil
  end,
  on_use = function(self, event, target, player)
    player:drawCards(1, skill.name)
  end,
})

return skill
