-- 通常发牌和选将时提前发牌共用本局牌堆、房间修正与手气卡额度。
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local M = {
  MIN_COMPENSATION_SEAT = 7,
  seatLuckSetting = "ziqiao_late_seat_compensation",
  seatLuckCard = "ziqiao_late_seat_luck_card",
}

-- 与锁定引擎 ltk/server/events/gameflow.lua 保持一致的初始发牌与重抽辅助。
function M.draw(room, player, n, fix_ids)
  local cardIds = room:tableRandomPick(fix_ids or room.draw_pile, n)
  if fix_ids and #cardIds < n then
    local rest = table.filter(room.draw_pile, function(id) return not table.contains(cardIds, id) end)
    table.insertTable(cardIds, room:tableRandomPick(rest, n - #cardIds))
  end
  player:addCards(Player.Hand, cardIds)
  for _, id in ipairs(cardIds) do
    Fk:filterCard(id, player)
  end

  local move_to_notify = {
    moveInfo = {},
    to = player,
    toArea = Card.PlayerHand,
    moveReason = fk.ReasonDraw,
  }
  for _, id in ipairs(cardIds) do
    table.insert(move_to_notify.moveInfo, {
      cardId = id,
      fromArea = room:getCardArea(id),
    })
  end
  room:notifyMoveCards(nil, { move_to_notify })

  for _, id in ipairs(cardIds) do
    table.removeOne(room.draw_pile, id)
    room:setCardArea(id, Card.PlayerHand, player.id)
  end
  room:syncDrawPile()
  return cardIds
end

function M.discard(room, player, shown)
  local cardIds = player:getCardIds(Player.Hand)
  player:removeCards(Player.Hand, cardIds)

  local move_to_notify = {
    moveInfo = {},
    from = player,
    toArea = Card.DrawPile,
    moveReason = fk.ReasonJustMove,
  }
  local move_to_void_notify = {
    moveInfo = {},
    from = player,
    toArea = Card.Void,
    moveReason = fk.ReasonJustMove,
  }
  -- 禁用势力装备时，Cards.apply 会印出负 ID 的普通替换牌（如黑桃 4 过河拆桥）。
  -- 它们占正式牌堆的格子，重摸时仍须归堆。其余临时印牌沿用本体规则移回游戏外。
  local replacements = room:getBanner("ziqiao_card_replacements") or {}
  for _, id in ipairs(cardIds) do
    if id > 0 or table.find(replacements, function(entry) return entry.to == id end) then
      table.insert(move_to_notify.moveInfo, {
        cardId = id,
        fromArea = Card.PlayerHand,
      })
      table.insert(room.draw_pile, id)
    else
      table.insert(move_to_void_notify.moveInfo, {
        cardId = id,
        fromArea = Card.PlayerHand,
      })
      table.insert(room.void, id)
    end
  end

  for _, id in ipairs(cardIds) do
    Fk:filterCard(id, nil)
  end

  local moves = {}
  if #move_to_notify.moveInfo > 0 then table.insert(moves, move_to_notify) end
  if #move_to_void_notify.moveInfo > 0 then table.insert(moves, move_to_void_notify) end
  room:notifyMoveCards(nil, moves)

  for _, id in ipairs(cardIds) do
    room:setCardArea(id, table.contains(room.draw_pile, id) and Card.DrawPile or Card.Void, nil)
  end
  if shown then
    -- 展示会写入服务端记牌器。起手重摸不走 MoveCards 事件，须同步清除旧手牌的已知记录。
    for _, other in ipairs(room.players) do other.card_tracker:applyMoveDatas(moves) end
  end
  room:syncDrawPile()
end

function M.seatCompensation(room)
  local mode = room:getSettings("gameMode")
  if mode == Modes.free or Locked.isHumanVsAI(room) then
    return room:getSettings(M.seatLuckSetting)
  end
  if mode == Modes.collection then return M.seatLuckCard end
end

function M.luckTime(room, player, data)
  if player.id < 0 then return 0 end
  local base = room:getSettings("gameMode") == Modes.free and math.max(0, room:getSettings("luckTime") or 0) or 0
  local late = #room.players >= M.MIN_COMPENSATION_SEAT and player.seat >= M.MIN_COMPENSATION_SEAT
    and M.seatCompensation(room) == M.seatLuckCard
  return base + (late and 1 or 0) + math.max(0, tonumber(data.extra_luck_time) or 0)
end

function M.deal(room, player)
  local adjusted = room:getGameMode():getAdjustedProperty(player)
  local data = DrawInitialData:new { num = 4 + (adjusted.draw_init or 0) }
  room.logic:trigger(fk.DrawInitialCards, player, data)
  data.luckTime = M.luckTime(room, player, data)
  data.cards = data.num > 0 and M.draw(room, player, data.num, data.fix_ids) or Util.DummyTable
  return data
end

return M
