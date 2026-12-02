local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local M = { mark = "@qiao_buchen_jian" }

function M.kingdoms(room, name)
  local entry = Guest.factionsOf(room, name)
  if entry and #entry.kingdoms > 0 then
    return entry.kingdoms
  end
  local g = Fk.generals[name]
  local ret = { g.kingdom }
  if g.subkingdom then
    table.insertIfNeed(ret, g.subkingdom)
  end
  return ret
end
return M
