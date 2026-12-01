-- 私密标记只发给操作者本人；旁观者即使借用该座位生成快照也不能看到。
local M = {}

function M.notify(player, mark, value)
  local owner = player._splayer
  if owner:getState() ~= fk.Player_Robot then
    owner:doNotify("SetPlayerMark", cbor.encode { player.id, mark, value })
  end
end

local function install(room)
  if room.qiaoPrivateMarkReaders then return end
  local readers = {}
  room.qiaoPrivateMarkReaders = readers
  local observing = false
  local serialize = room.serialize
  function room:serialize(viewer)
    local snapshot = serialize(self, viewer)
    for _, filter in ipairs(self.qiaoMarkSnapshotFilters or {}) do
      filter(self, snapshot, viewer, observing)
    end
    for pid, names in pairs(self.qiaoPrivateStoredMarks or {}) do
      if observing or not viewer or viewer.id ~= pid then
        local p, record = self:getPlayerById(pid), snapshot.players[pid]
        if record then
          local marks
          for name, hidden in pairs(names) do
            if hidden(p) then
              marks = marks or cbor.decode(record.mark)
              marks[name] = nil
            end
          end
          if marks then record.mark = cbor.encode(marks) end
        end
      end
    end
    if observing or not viewer then return snapshot end
    local data = snapshot.players[viewer.id]
    local marks
    for name, reader in pairs(readers) do
      local value = reader(self, viewer)
      if value ~= nil then
        marks = marks or cbor.decode(data.mark)
        marks[name] = value
      end
    end
    if marks then data.mark = cbor.encode(marks) end
    return snapshot
  end
  local tellRoomToObserver = room.tellRoomToObserver
  function room:tellRoomToObserver(observer)
    local previous = observing
    observing = true
    local ok, err = pcall(tellRoomToObserver, self, observer)
    observing = previous
    if not ok then error(err, 0) end
  end
end

-- read(room, viewer) 只返回该座位重连时应补回的值。公开标记仍由引擎同步。
function M.register(room, mark, read)
  install(room)
  room.qiaoPrivateMarkReaders[mark] = read
end

function M.registerSnapshotFilter(room, filter)
  install(room)
  room.qiaoMarkSnapshotFilters = room.qiaoMarkSnapshotFilters or {}
  table.insertIfNeed(room.qiaoMarkSnapshotFilters, filter)
end

-- 引擎自己的暗将身份需存在玩家标记中。同步时只发持有者，重连时仍按位置可见性投递。
function M.setStored(room, owner, mark, value, hidden)
  room.qiaoPrivateStoredMarks = room.qiaoPrivateStoredMarks or {}
  local byOwner = room.qiaoPrivateStoredMarks
  byOwner[owner.id] = byOwner[owner.id] or {}
  byOwner[owner.id][mark] = hidden
  M.register(room, mark, function(_, viewer) return viewer:getMark(mark) end)
  owner:setMark(mark, value)
  M.notify(owner, mark, value)
end

return M
