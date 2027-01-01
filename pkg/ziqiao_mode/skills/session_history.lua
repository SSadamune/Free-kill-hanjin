local skill = fk.CreateSkill { name = "#ziqiao_session_history" }
local Session = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.session"

-- Global only to discard stale HanJin metadata when another mode starts in the room.
skill:addEffect(fk.GamePrepared, {
  global = true,
  can_refresh = function(self, event, target, player)
    return player == player.room.players[1]
  end,
  on_refresh = function(self, event, target, player)
    Session.clearForeignGame(player.room)
  end,
})
return skill
