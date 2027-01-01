-- 头像状态统一使用公开座次。角色 ID（包括机器人的负数 ID）不是座次。
local M = {}

function M.seat(player)
  return Fk:translate("seat#" .. player.seat)
end

function M.seats(players)
  return table.concat(table.map(players, M.seat), "、")
end

function M.signedNumber(value)
  return value < 0 and ("−%d"):format(-value) or ("+%d"):format(value)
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

function M.generalPositionLabel(main, deputy)
  if main then return deputy and "双将" or "主将" end
  if deputy then return "副将" end
end

function M.addTriggerProgress(state, progress)
  local details = { state.description }
  local lines = { { label = state.title .. "：" .. state.description, value = "" } }
  for _, item in ipairs(progress) do
    local label, available = table.unpack(item)
    local value = available and "可触发" or "已触发"
    table.insert(lines, { label = label, value = value, tone = available and "gain" or "loss" })
    table.insert(details, label .. value)
  end
  state.description = table.concat(details, "\n")
  state.tooltipLines = lines
end

return M
