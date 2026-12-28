local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local Hermit = require "packages.qiao.pkg.qiao_yinshi.catalog"
local M = { mark = "@qiao_buchen_jian" }

-- 〖荐极〗整理时依全桌势力，〖摄诏〗以被变更者局中可用的本籍及客籍为准。
function M.kingdoms(room, name, target)
  if Hermit.renwo(target) then
    local entry = Guest.factionsOf(room, name, target, true)
    return entry and entry.kingdoms or {}
  end
  return Guest.availableKingdoms(room, name)
end
return M
