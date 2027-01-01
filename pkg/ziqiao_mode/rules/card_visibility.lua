local V = {}

-- ServerPlayer:doNotify 会转发给跟随该座位的旁观者。禁止旁观手牌时单独投递公开版本。
-- controllerOnly 用于专属请求的增量数据。即使允许旁观手牌，也不能把选将操作转给旁观者。
function V.notifySeats(room, seats, command, payload, publicPayload, controllerOnly)
  if #seats == 0 then return end
  if #room.observers == 0 or (not controllerOnly and room:getSettings("enableObserverViewCard")) then
    room:doBroadcastNotify(command, payload, seats)
    return
  end
  local bytes = cbor.encode(payload)
  local publicBytes = publicPayload and cbor.encode(publicPayload)
  for _, seat in ipairs(seats) do
    for _, controller in ipairs(seat._observers) do
      if controller:getState() ~= fk.Player_Robot then controller:doNotify(command, bytes) end
    end
    if publicBytes then
      for _, entry in ipairs(room.observers) do
        local id, observer = table.unpack(entry)
        if id == seat.id and room.room:hasObserver(observer) and observer:getState() ~= fk.Player_Robot then
          observer:doNotify(command, publicBytes)
        end
      end
    end
  end
end

function V.privatePile(pile)
  return {
    card_visible = function(self, viewer, card)
      local room = Fk:currentRoom()
      local owner = room:getCardOwner(card.id)
      if owner and owner:getPileNameOfId(card.id) == pile then
        return not room.observing and viewer == owner
      end
    end,
    move_visible = function(self, viewer, info, move)
      if move.toArea == Card.PlayerSpecial and move.specialName == pile then
        return not Fk:currentRoom().observing and viewer == move.to
      end
    end,
  }
end

-- 公开效果只声明在哪个座位、哪张牌、哪个位置生效。
-- 手牌转手时客户端已更新牌主；移牌通知保留了原牌主、原区域和移动前的牌面标记。
---@param visibleAt fun(viewer: Player, owner: Player?, area: CardArea, card: Card?, id: integer): boolean?
function V.atLocation(visibleAt)
  return {
    card_visible = function(self, viewer, card)
      local room = Fk:currentRoom()
      if room and card then
        return visibleAt(viewer, room:getCardOwner(card.id), room:getCardArea(card.id), card, card.id) or nil
      end
    end,
    move_visible = function(self, viewer, info, move)
      if info.fromArea ~= Card.PlayerHand or move.toArea ~= Card.PlayerHand then return end
      local room = Fk:currentRoom()
      -- 引擎只在 card_visible 入口检查旁观设置；移动时也遵从同一查看权限。
      if room.observing and not room:getSettings("enableObserverViewCard") then return end
      return visibleAt(viewer, move.from, info.fromArea, info.beforeCard, info.cardId) or nil
    end,
  }
end

V.ZHAORAN_OPEN = "ziqiao_jin003_1_open-phase"
V.zhaoran = V.atLocation(function(viewer, owner, area)
  return area == Card.PlayerHand and owner and owner:getMark(V.ZHAORAN_OPEN) > 0
end)

V.WUDU_OPEN = "@ziqiao_jin018_wudu"
V.XIYUAN_OPEN = "ziqiao_retinue_xiyuanjun_visible-turn"
V.wudu = V.atLocation(function(viewer, owner, area)
  return area == Card.PlayerHand and owner and owner:getMark(V.WUDU_OPEN) > 0
end)

return V
