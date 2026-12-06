local M = {
  kind = "dianhou",
  mark = "@!!qiao_dianhou",
  skill = "qiao_dianhou&",
}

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
