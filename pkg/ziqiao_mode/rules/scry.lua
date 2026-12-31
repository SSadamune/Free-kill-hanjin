-- 在读取牌堆之前结算“即将卜算”。不拦截单纯的看牌、亮牌或排列其他区域。
local M = { Before = TriggerEvent:subclass("ZiqiaoBeforeScry") }

function M.cards(room, player, n)
  local data = { n = n }
  room.logic:trigger(M.Before, player, data)
  return room:getNCards(data.n)
end

return M
