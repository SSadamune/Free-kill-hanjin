local ReqResponseCard = require "ltk.core.request_type.response_card"
-- 引擎按类名区分使用和打出，与汉晋的 ReqUseCard 处理器一样保留原名。
local QiaoResponseCard = ReqResponseCard:subclass(ReqResponseCard.name)

function QiaoResponseCard:skillButtonValidity(name)
  -- 珠联璧合和野心家只能当【桃】使用。
  if name == "companion_skill&" or name == "wild_skill&" then return false end
  return ReqResponseCard.skillButtonValidity(self, name)
end

function QiaoResponseCard:expandPiles()
  ReqResponseCard.expandPiles(self)
  if self.skill_name then return end

  -- “打出”默认可以使用自己装备区的牌。请求的 pattern 仍负责牌名、花色、
  -- 手牌限制等筛选；这里只把当前确实可打出的装备补进候选。
  local shown = self.scene:getAllItems("CardItem")
  local equips = table.filter(self.player:getCardIds("e"), function(id)
    return not shown[id] and self:cardValidity(id)
  end)
  if #equips > 0 then self:expandPile("_extra", equips, "$Equip") end
end

require("packages.qiao.pkg.qiao_mode.request_selection").install(QiaoResponseCard, { cardRequest = true, response = true })

return QiaoResponseCard
