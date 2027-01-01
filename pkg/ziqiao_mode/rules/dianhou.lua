local M = {
  kind = "dianhou",
  mark = "@!!ziqiao_dianhou",
  skill = "ziqiao_dianhou&",
}

local robotRequests = setmetatable({}, { __mode = "k" })

function M.swapRobotRequest(player, readRequest)
  local previous = robotRequests[player]
  robotRequests[player] = readRequest
  return previous
end

function M.robotRequest(player)
  local read = robotRequests[player]
  return read and read()
end

function M.grant(room, player)
  room:addPlayerMark(player, M.mark, 1)
  room:handleAddLoseSkills(player, M.skill, nil, false, true)
end

function M.remove(room, player, count)
  room:removePlayerMark(player, M.mark, count or 1)
  if player:getMark(M.mark) == 0 then
    room:handleAddLoseSkills(player, "-" .. M.skill, nil, false, true)
  end
end

return M
