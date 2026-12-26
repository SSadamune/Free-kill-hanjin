local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local skill = fk.CreateSkill { name = "#qiao_miaoxian_moves" }

-- 明置或中途获得技能前的移牌也计入。只记录公开弃牌，回合结束由引擎清理。
skill:addEffect(fk.AfterCardsMove, {
  global = true,
  can_refresh = function(self, event, target, player)
    return player.seat == 1 and Modes.inRoom(player.room)
  end,
  on_refresh = function(self, event, target, player, moves)
    local room = player.room
    for _, move in ipairs(moves) do
      if move.toArea == Card.DiscardPile then
        for _, info in ipairs(move.moveInfo) do
          room:setCardMark(Fk:getCardById(info.cardId, true), "qiao_shangqing-turn", 1)
        end
        local who = move.proposer or move.from
        if who and who.phase == Player.Discard and move.moveReason == fk.ReasonDiscard and #move.moveInfo > 0 then
          room:setPlayerMark(who, "qiao_shangqing-phase", 1)
        end
      end
    end
  end,
})

return skill
