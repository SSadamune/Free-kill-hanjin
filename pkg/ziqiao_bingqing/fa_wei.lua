local M = { huangchu = "ziqiao__skill_em_wei014_1", kills = "ziqiao_huangchu_kills" }
local function value(p, kind)
  if kind == "hand" then return p:getHandcardNum() end
  if kind == "hp" then return p.hp end
  return p:getMark(M.kills)
end
function M.rank(room, p, kind)
  if not p or p.dead or p:isRemoved() or p.kingdom ~= "wei" then return 0 end
  local players = room:getPresentPlayers()
  if not table.find(players, function(q) return q:hasShownSkill(M.huangchu) end) then return 0 end
  local n, top = value(p, kind), 2
  for _, q in ipairs(players) do
    if q ~= p and value(q, kind) >= n then
      if q.kingdom == "wei" then return 0 end
      top = 1
    end
  end
  return top
end
function M.fourSuits(room)
  local suits = {}
  room.logic:getEventsOfScope(GameEvent.MoveCards, 1, function(e)
    for _, move in ipairs(e.data) do
      if move.toArea == Card.DiscardPile then
        for _, info in ipairs(move.moveInfo) do
          local suit = Fk:getCardById(info.cardId, true).suit
          if suit ~= Card.NoSuit then table.insertIfNeed(suits, suit) end
        end
      end
    end
    return #suits == 4
  end, Player.HistoryPhase)
  return #suits == 4
end
return M
