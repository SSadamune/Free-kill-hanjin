local M = {
  collection = "qiao_heg_mode",
  free = "qiao_free_mode",
  locked = "qiao_locked_mode",
  landlord = "qiao_locked_landlord",
  twoVsTwo = "qiao_locked_2v2",
  humanVsAI = "qiao_locked_human_vs_ai",
}

M.lockedModes = { M.landlord, M.twoVsTwo, M.humanVsAI }
M.names = { M.collection, M.free, M.locked, table.unpack(M.lockedModes) }

function M.isLocked(name)
  return name == M.locked or table.contains(M.lockedModes, name)
end

function M.isHanjin(name)
  return table.contains(M.names, name)
end

function M.inRoom(room)
  return room ~= nil and type(room.getSettings) == "function"
    and M.isHanjin(room:getSettings("gameMode"))
end

return M
