-- 头像状态统一使用公开座次。角色 ID（包括机器人的负数 ID）不是座次。
local M = {}

function M.seat(player)
  return Fk:translate("seat#" .. player.seat)
end

function M.seats(players)
  return table.concat(table.map(players, M.seat), "、")
end

function M.playersById(ids)
  local room = Fk:currentRoom()
  local players = {}
  for _, id in ipairs(ids) do
    local player = room:getPlayerById(id)
    if player then table.insert(players, player) end
  end
  return players
end

return M
