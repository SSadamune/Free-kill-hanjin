local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local M = { mark = "@qiao_buchen_jian" }

-- 〖荐极〗整理时依全桌势力，〖摄诏〗以被变更者局中可用的本籍及客籍为准。
function M.kingdoms(room, name, target)
  local entry = Guest.factionsOf(room, name, target, target ~= nil)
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
