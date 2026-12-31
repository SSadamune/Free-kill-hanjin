local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local skill = fk.CreateSkill { name = "#ziqiao_discard_turn" }
local banner = "ziqiao_discard_before_turn"

skill:addEffect(fk.TurnStart, {
  can_refresh = function(self, event, target, player)
    return target == player
  end,
  on_refresh = function(self, event, target, player)
    local room = player.room
    PublicState.setBanner(room, banner, table.simpleClone(room.discard_pile))
  end,
})

skill:addEffect(fk.AfterCardsMove, {
  can_refresh = function(self, event, target, player)
    return player.seat == 1
  end,
  on_refresh = function(self, event, target, player, moves)
    local room = player.room
    local older = room:getBanner(banner)
    if not older or #older == 0 then return end
    local count = #older
    -- A card that leaves and returns during this turn counts as a new discard.
    for _, move in ipairs(moves) do
      if move.toArea ~= Card.DiscardPile then
        for _, info in ipairs(move.moveInfo) do
          if info.fromArea == Card.DiscardPile then table.removeOne(older, info.cardId) end
        end
      end
    end
    if #older ~= count then room:setBanner(banner, older) end
  end,
})

skill:addEffect(fk.AfterDrawPileShuffle, {
  can_refresh = function(self, event, target, player)
    return player.seat == 1 and #(player.room:getBanner(banner) or {}) > 0
  end,
  on_refresh = function(self, event, target, player)
    player.room:setBanner(banner, {})
  end,
})

return skill
