local CardMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.card_marks"

local skill = fk.CreateSkill { name = "#ziqiao_buchen_card_marks" }

skill:addEffect(fk.AfterCardsMove, {
  can_refresh = function(self, event, target, player)
    return player == player.room.players[1]
  end,
  on_refresh = function(self, event, target, player, data)
    CardMarks.refreshMoves(player.room, data)
  end,
})

skill:addEffect(fk.TurnEnd, {
  late_refresh = true,
  can_refresh = function(self, event, target, player)
    return target ~= nil and target == player
  end,
  on_refresh = function(self, event, target, player)
    CardMarks.refreshTracked(player.room, true)
  end,
})

skill:addEffect(fk.TurnStart, {
  can_refresh = function(self, event, target, player)
    return target ~= nil and target == player
  end,
  on_refresh = function(self, event, target, player)
    CardMarks.refreshTracked(player.room, false)
  end,
})

return skill
