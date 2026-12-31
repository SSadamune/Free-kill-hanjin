local M = {}

-- 装备经处理区落栏时，引擎的 move.from 必须保持为空。仅为规则判定追溯原持有者。
function M.getOwner(room, move, info)
  if info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip then
    return move.from
  end
  if info.fromArea ~= Card.Processing or move.from ~= nil then return end

  local logic = room.logic
  local current = logic:getCurrentEvent()
  if move.moveReason == fk.ReasonUse then
    local use = current:findParent(GameEvent.UseCard)
    for _, source in ipairs(use and use.data.subcardsFromInfo or {}) do
      if source.cardId == info.cardId
        and (source.fromArea == Card.PlayerHand or source.fromArea == Card.PlayerEquip) then
        return source.from
      end
    end
  elseif move.moveReason == fk.ReasonExchange and move.toArea == Card.PlayerEquip then
    local incoming = current:findParent(GameEvent.MoveCards, true)
    if not incoming then return end
    local source
    logic:getEventsByRule(GameEvent.MoveCards, 1, function(previous)
      if previous.id >= incoming.id or previous.interrupted or previous.status ~= "dead" then return false end
      for _, outgoing in ipairs(previous.data) do
        for _, entry in ipairs(outgoing.moveInfo) do
          if entry.cardId == info.cardId then
            if previous.parent == incoming.parent and outgoing.toArea == Card.Processing
              and outgoing.moveReason == fk.ReasonExchange and outgoing.skillName == move.skillName
              and outgoing.proposer == move.proposer and entry.fromArea == Card.PlayerEquip then
              source = outgoing.from
            end
            return true
          end
        end
      end
      return false
    end, 0)
    return source
  end
end

return M
