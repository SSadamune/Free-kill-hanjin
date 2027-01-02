local M = {}

-- 仅限同步读取公开状态。一次头像或选牌查询会经引擎回调多次读取同一批来源，
-- 因此由最外层查询持有临时结果。禁止跨询问、改状态或实际牌效结算使用。
local query
function M.currentQuery(room)
  if query and query.room == room then return query end
end

function M.withQuery(fn, ...)
  local room = Fk:currentRoom()
  if not room or M.currentQuery(room) then return fn(...) end
  local previous = query
  query = { room = room }
  local result = table.pack(pcall(fn, ...))
  query = previous
  if not result[1] then error(result[2], 0) end
  return table.unpack(result, 2, result.n)
end

-- 公开状态包含数组和字典，数组顺序也会影响客户端显示。
local function sameValue(before, after)
  if before == after then return true end
  if type(before) ~= "table" or type(after) ~= "table" then return false end
  for key, value in pairs(before) do
    if not sameValue(value, after[key]) then return false end
  end
  for key in pairs(after) do
    if before[key] == nil then return false end
  end
  return true
end

function M.setPlayerMark(room, player, mark, value)
  if not sameValue(player:getMark(mark), value) then
    room:setPlayerMark(player, mark, value)
  end
end

function M.setBanner(room, name, value)
  if not sameValue(room:getBanner(name), value) then
    room:setBanner(name, value)
  end
end

return M
