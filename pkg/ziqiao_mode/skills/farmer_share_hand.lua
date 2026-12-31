local Visibility = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_visibility"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local skill = fk.CreateSkill { name = "#ziqiao_farmer_share_hand" }

skill:addEffect("visibility", Visibility.atLocation(function(viewer, owner, area)
  return area == Card.PlayerHand and owner and viewer:getTableMark(Locked.shareHandKey).partner == owner.id
end))

-- 起手发牌只通知客户端，未走服务端的 MoveCards 记牌流程。重抽结束后只补同伴的记录。
skill:addEffect(fk.AfterDrawInitialCards, {
  can_refresh = function(self, event, target, player)
    return target and player:getTableMark(Locked.shareHandKey).partner == target.id
  end,
  on_refresh = function(self, event, target, player)
    for _, id in ipairs(target:getCardIds("h")) do
      player.card_tracker:setCardKnown(id, target, Card.PlayerHand)
    end
  end,
})

return skill
