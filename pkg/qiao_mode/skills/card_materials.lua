local Materials = require "packages.qiao.pkg.qiao_mode.rules.card_materials"
local skill = fk.CreateSkill { name = "#qiao_card_materials" }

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
