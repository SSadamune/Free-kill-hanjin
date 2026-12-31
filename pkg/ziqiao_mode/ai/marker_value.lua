local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"

local M = {
  vanguard = 6,
  companion = 6.5,
  yinyangfish = 3.2,
  wild = 7,
}

function M.dianhou(room, holder)
  local nextPlayer = room.current
  for distance = 1, 4 do
    if not nextPlayer then break end
    nextPlayer = nextPlayer:getNextAlive()
    if nextPlayer == holder then return distance end
  end
  return 5
end

function M.baseValue(room, holder, kind)
  if kind == Dianhou.kind then return M.dianhou(room, holder) end
  return M[kind]
end

function M.publicValue(room, player, pointsPerCard)
  local vanguard = player:getMark("@!!vanguard")
  local wild = player:getMark("@!!wild")
  local value = vanguard * M.vanguard + wild * M.wild
    + player:getMark("@!!yinyangfish") * M.yinyangfish + player:getMark("@!!companion") * M.companion
  local rearGuard = player:getMark(Dianhou.mark)
  if rearGuard > 0 then value = value + rearGuard * M.dianhou(room, player) end

  local refill = player:isHandAreaSealed() and 0 or pointsPerCard * math.max(0, 4 - player:getHandcardNum())
  -- Both refill options cover the same hand-card gap.
  return value + math.max(0, vanguard > 0 and refill - M.vanguard or 0, wild > 0 and refill - M.wild or 0)
end

return M
