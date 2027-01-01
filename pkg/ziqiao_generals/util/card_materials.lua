-- 只用于使用或打出牌时，选择特定张数或任意张“你的牌”的情形。
-- “你的手牌”直接用 getHandlyIds()。弃置、交给、重铸仍按实际牌区检查。
local M = {}

function M.withEquip(player)
  local ids = player:getHandlyIds()
  table.insertTableIfNeed(ids, player:getCardIds("e"))
  return ids
end

return M
