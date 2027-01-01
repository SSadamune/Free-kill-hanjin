local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local skill = fk.CreateSkill { name = "#ziqiao_card_materials" }

skill:addEffect(fk.AfterCardsMove, {
  global = true,
  can_refresh = function(self, event, target, player)
    return player == player.room.alive_players[1]
  end,
  on_refresh = function(self, event, target, player, data)
    Materials.afterMove(player.room, data)
  end,
})

return skill
