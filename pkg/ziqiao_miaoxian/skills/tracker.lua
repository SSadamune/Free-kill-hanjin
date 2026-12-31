local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local skill = fk.CreateSkill { name = "#ziqiao_miaoxian_moves" }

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
          room:setCardMark(Fk:getCardById(info.cardId, true), "ziqiao_shangqing-turn", 1)
        end
      end
      -- 上限只看仍在弃牌堆的牌，阶段结束的摸牌则看是否执行过弃置。
      local who = move.proposer or move.from
      if who and who.phase == Player.Discard and move.moveReason == fk.ReasonDiscard and #move.moveInfo > 0 then
        room:setPlayerMark(who, "ziqiao_shangqing-phase", 1)
      end
    end
  end,
})

return skill
