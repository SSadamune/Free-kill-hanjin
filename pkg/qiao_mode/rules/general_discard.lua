-- 武将弃牌堆：收纳变更换下的武将牌、客将重抽换下的牌及已消耗的“赐”。
--
-- A successfully redrawn guest leaves the game for the rest of the room's
-- game. Every later general draw must skip it and the return-to-pile flow must
-- not put it back. The engine has several draw entry points (`getNGenerals`,
-- `findGeneral`, `findGenerals`, `askToChooseIniticalGeneral`) and several
-- return paths, all of which eventually read or write `Room.general_pile`.
-- We keep the discard set in a room tag, remove discarded names from the pile,
-- and wrap the engine's generic entry points only in HanJin rooms.
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local M = {}

M.key = "qiao_general_discard_v1"
M.installed = false

local function active(room)
  return Modes.inRoom(room)
end

---@param room Room
---@return string[]
function M.list(room)
  return room:getTag(M.key) or {}
end

---@param room Room
---@param name string
---@return boolean
function M.contains(room, name)
  return table.contains(M.list(room), name)
end

---@param room Room
---@param names string[]
---@return string[]
function M.filter(room, names)
  local discarded = M.list(room)
  return table.filter(names, function(name) return not table.contains(discarded, name) end)
end

---Move names into the room's general discard pile. They are simultaneously
---hidden from same-name conversion and later random general requests.
---@param room Room
---@param names string[]
---@return string[] @ names newly discarded
function M.add(room, names)
  local discarded = M.list(room)
  local added = {}
  for _, name in ipairs(names) do
    if not table.contains(discarded, name) then
      table.insert(discarded, name)
      table.insert(added, name)
    end
    table.insertIfNeed(room.disabled_generals, name)
  end
  room:setTag(M.key, discarded)
  M.purge(room)
  return added
end

---Remove every discarded name from the live pile. Called before each draw in
---case another module inserted a name directly instead of using the return API.
---@param room Room
function M.purge(room)
  local discarded = M.list(room)
  if #discarded == 0 then return end
  for i = #room.general_pile, 1, -1 do
    if table.contains(discarded, room.general_pile[i]) then
      table.remove(room.general_pile, i)
    end
  end
end

---@param room Room
function M.reset(room)
  room:setTag(M.key, {})
end

--- 移除成功后把实际卸下的牌交给技能收纳。移除被阻止时不改动将池。
function M.removeTo(player, isDeputy, skillName, receive)
  local H = require "packages.hegemony.util"
  local removal = H.GameEvent.RemoveGeneral:create(H.GeneralRemoveData:new {
    who = player, isDeputy = isDeputy, skillName = skillName,
  })
  removal.qiaoReceiveRemoved = receive
  removal:exec()
end

---Install the engine entry-point guards once per process. The guards are inert
---outside HanJin rooms, so other modes and upstream regressions keep working.
function M.install()
  if M.installed then return true end
  -- The package entry point is also loaded in contexts where the server Room
  -- class does not exist yet. Installation is therefore deferred to the first
  -- server-side chooseGenerals call.
  if type(Room) ~= "table" or type(Room.returnToGeneralPile) ~= "function" then return false end
  M.installed = true

  local H = require "packages.hegemony.util"
  local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
  local Remove = H.GameEvent.RemoveGeneral
  local originalMain = Remove.main
  function Remove:main()
    local room, data = self.room, self.data
    if not active(room) then return originalMain(self) end
    local player, deputy = data.who, data.isDeputy == true
    if Exchange.isRemovalProtected(player, deputy) then return false end
    return originalMain(self)
  end

  local originalReturn = Room.returnToGeneralPile
  function Room:returnToGeneralPile(generals, position)
    if active(self) then
      -- 上游成功换成白板士兵后，在 RemoveGeneral 本事件内归还刚卸下的实体，
      -- 随即触发 GeneralRemoved。就在这一次归还时分流，避免其间可以抽到旧将。
      local event = self.logic and self.logic:getCurrentEvent()
      if event and event.event == H.GameEvent.RemoveGeneral and not event.qiaoRemovalSettled
        and #generals == 1 and position == nil then
        local data = event.data
        local occupant = data.isDeputy and data.who.deputyGeneral or data.who.general
        if Exchange.isWhiteSoldier(occupant) then
          event.qiaoRemovalSettled = true
          local name = generals[1]
          if Fk.generals[name] and not Exchange.isSoldier(name) then
            if event.qiaoReceiveRemoved then
              while table.removeOne(self.general_pile, name) do end
              event.qiaoReceiveRemoved(name)
            else
              M.add(self, { name })
            end
            return true
          end
        end
      end
      generals = M.filter(self, generals)
      if #generals == 0 then return true end
    end
    return originalReturn(self, generals, position)
  end

  local originalDraw = Room.getNGenerals
  function Room:getNGenerals(n, position)
    if active(self) then M.purge(self) end
    return originalDraw(self, n, position)
  end

  local originalFind = Room.findGeneral
  function Room:findGeneral(name)
    if active(self) then M.purge(self) end
    return originalFind(self, name)
  end

  local originalFindMany = Room.findGenerals
  function Room:findGenerals(func, n)
    if active(self) then M.purge(self) end
    return originalFindMany(self, func, n)
  end

  local originalInitial = Room.askToChooseIniticalGeneral
  function Room:askToChooseIniticalGeneral(player, params)
    if active(self) and params and params.generals then
      local copy = table.clone(params)
      copy.generals = M.filter(self, params.generals)
      return originalInitial(self, player, copy)
    end
    if active(self) then M.purge(self) end
    return originalInitial(self, player, params)
  end
end

return M
