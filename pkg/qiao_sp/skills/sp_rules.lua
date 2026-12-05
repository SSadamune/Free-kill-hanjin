-- SP 模式级房间监听：仅由 mode.lua 在汉晋房间 logic:start 安装。
-- 维护每名角色本回合失去牌次数（供朱然〖胆守〗在客户端与服务端同步读取）。
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = "qiao__sp_rules",
}

skill:addEffect(fk.AfterCardsMove, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return player.seat == 1 and player.room.current ~= nil and type(data) == "table"
  end,
  on_refresh = function(self, event, target, player, data)
    local room = player.room
    local lost = {}
    for _, move in ipairs(data) do
      local from = move.from
      if from and not lost[from] then
        local stayInHE = move.to == from
          and (move.toArea == Card.PlayerHand or move.toArea == Card.PlayerEquip)
        if not stayInHE then
          for _, info in ipairs(move.moveInfo or {}) do
            if info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip then
              lost[from] = true
              break
            end
          end
        end
      end
    end
    for who in pairs(lost) do
      room:addPlayerMark(who, SP.LOST_COUNT_MARK, 1)
    end
  end,
})

return skill
