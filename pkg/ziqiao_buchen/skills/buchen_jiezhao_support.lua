local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__buchen_jiezhao_support" }
skill.ziqiaoImplemented = true

skill:addEffect("active", {
  card_num = 1,
  target_num = 0,
  interaction = function(self)
    return UI.ComboBox { choices = { "ziqiao_jiezhao_top", "ziqiao_jiezhao_discard" } }
  end,
  card_filter = function(self, p, id, selected)
    if #selected > 0 or not M.own(p, id) then
      return false
    end
    if self.interaction.data == "ziqiao_jiezhao_top" then
      return true
    end
    return table.contains(p:getCardIds("h"), id)
      and not p:prohibitDiscard(id)
      and Fk:getCardById(id):getTypeString() == self.support_type
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_jiezhao-support"] = "截诏：你可以将一张牌置于牌堆顶，或弃置一张%arg手牌，为 %src 的应变牌助战",
  [skill.name] = "截诏助战",
  ziqiao_jiezhao_top = "置于牌堆顶助战",
  ziqiao_jiezhao_discard = "弃置同类别手牌助战",
}

return skill
