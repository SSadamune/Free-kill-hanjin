local M = { HAND = "ziqiao_hand_limit_corrections-turn" }

function M.addHandLimit(room, player, source, amount)
  local effects = table.simpleClone(player:getTableMark(M.HAND))
  table.insert(effects, { source = source, delta = amount })
  room:addPlayerMark(player, MarkEnum.AddMaxCardsInTurn, amount)
  room:setPlayerMark(player, M.HAND, effects)
end

return M
