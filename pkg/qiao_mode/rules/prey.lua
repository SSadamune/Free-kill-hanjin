local M = {}

-- 〖挽危〗可同时改变来源、实体和张数。只取此次获得直接产生的移动，
-- 不计嵌套得牌，也不因牌随后离手而抹去获得事实。
function M.obtain(room, player, cards, name)
  local logic = room.logic
  local parent, before = logic:getCurrentEvent(), logic.current_event_id
  room:obtainCard(player, cards, false, fk.ReasonPrey, player, name)
  local ids = {}
  local events = logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
    if e.parent ~= parent or e.interrupted then return false end
    for _, move in ipairs(e.data) do
      if move.to == player and move.toArea == Card.PlayerHand
        and move.moveReason == fk.ReasonPrey and move.skillName == name then
        for _, info in ipairs(move.moveInfo) do
          table.insertIfNeed(ids, info.cardId)
        end
      end
    end
    return #ids > 0
  end, before)
  return ids, events[1] and events[1].id
end

return M
