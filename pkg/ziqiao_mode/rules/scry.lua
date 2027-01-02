-- 在读取牌堆之前结算“即将卜算”。不拦截单纯的看牌、亮牌或排列其他区域。
local M = { Before = TriggerEvent:subclass("ZiqiaoBeforeScry") }

function M.cards(room, player, n)
  local data = { n = n }
  room.logic:trigger(M.Before, player, data)
  return room:getNCards(data.n)
end

-- 原生卜算将顶行逆序压入、底行顺序追加。保留 Top / Bottom 行名和各技能的张数限制。
M.direction = "牌堆顶在左，牌堆底在右"

function M.ask(room, player, params)
  params.prompt = params.prompt or (#params.cards == 1 and "#ziqiao-scry-single" or "#ziqiao-scry-order")
  return room:askToGuanxing(player, params)
end

Fk:loadTranslationTable {
  ["#ziqiao-scry-single"] = "卜算：置顶或置底",
  ["#ziqiao-scry-order"] = "卜算：" .. M.direction,
}

return M
