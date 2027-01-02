local M = {
  collection = "ziqiao_heg_mode",
  free = "ziqiao_free_mode",
  locked = "ziqiao_locked_mode",
  landlord = "ziqiao_locked_landlord",
  twoVsTwo = "ziqiao_locked_2v2",
  humanVsAI = "ziqiao_locked_human_vs_ai",
}

M.lockedModes = { M.landlord, M.twoVsTwo, M.humanVsAI }
M.names = { M.collection, M.free, M.locked, table.unpack(M.lockedModes) }
M.sameConvertSetting = "ziqiao_enable_same_convert"
M.declarationSetting = "ziqiao_kingdom_declaration"
M.legacyDeferSetting = "ziqiao_defer_kingdom"
M.afterSelection = "ziqiao_declare_after_selection"
M.whenNeeded = "ziqiao_declare_when_needed"
M.assignedKingdom = "ziqiao_declare_locked"

-- 新设置单独存储，避免原生下拉框用旧布尔值覆盖选项 ID。
function M.declarationPolicy(value, legacy)
  if value == M.afterSelection or value == M.assignedKingdom or value == M.whenNeeded then return value end
  return legacy == false and M.afterSelection or M.whenNeeded
end

function M.locksSelection(room)
  local mode = room:getSettings("gameMode")
  return M.isLocked(mode) or (mode == M.free and room:getSettings(M.declarationSetting) == M.assignedKingdom)
end

function M.sameConvertEnabled(name, modeSettings)
  return name == M.free and modeSettings ~= nil and modeSettings[M.sameConvertSetting] == true
end

M.debugSetting = "ziqiao_debug_mode"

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
  -- 大厅的 currentRoom() 已是客户端实例，进房后才有 getSettings 依赖的设置表。
  return room ~= nil and room.settings ~= nil and type(room.getSettings) == "function"
    and M.isHanjin(room:getSettings("gameMode"))
end

return M
