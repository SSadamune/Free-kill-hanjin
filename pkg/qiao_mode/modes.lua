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
-- The collection filters the unassigned pack even when free assignment is enabled.
M.undeterminedPack = "qiao_identities"
M.identityModes = {M.free, M.locked, table.unpack(M.lockedModes)}

function M.allowsPack(mode, pack)
  return pack ~= M.undeterminedPack or table.contains(M.identityModes, mode)
end

M.sameConvertSetting = "qiao_enable_same_convert"

function M.sameConvertEnabled(name, modeSettings)
  return name == M.free and modeSettings ~= nil and modeSettings[M.sameConvertSetting] == true
end

M.debugSetting = "qiao_debug_mode"

function M.debugEnabled(room)
  local mode = room:getSettings("gameMode")
  return (mode == M.collection or mode == M.free) and room:getSettings(M.debugSetting) == true
end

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
