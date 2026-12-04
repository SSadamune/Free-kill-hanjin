local M = {}

-- 服务端事件与 AI 共用当前控制者；临时操控期间该对象可能与座位原主不同。
function M.isRobot(player)
  return player.serverplayer:getState() == fk.Player_Robot
end

return M
