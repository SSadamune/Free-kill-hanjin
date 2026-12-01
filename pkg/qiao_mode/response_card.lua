local ReqResponseCard = require "ltk.core.request_type.response_card"
-- 引擎按类名区分使用和打出，与汉晋的 ReqUseCard 处理器一样保留原名。
local QiaoResponseCard = ReqResponseCard:subclass(ReqResponseCard.name)

function QiaoResponseCard:expandPiles()
  ReqResponseCard.expandPiles(self)
  if self.skill_name or not (self.extra_data and self.extra_data.qiao_xuehai_equip) then return end

  local shown = self.scene:getAllItems("CardItem")
  local spades = table.filter(self.player:getCardIds("e"), function(id)
    return not shown[id] and Fk:getCardById(id).suit == Card.Spade
  end)
  if #spades > 0 then self:expandPile("_extra", spades, "$Equip") end
end

return QiaoResponseCard
