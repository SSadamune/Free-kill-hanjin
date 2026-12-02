local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "qiao__buchen_jiezhao_support" }
skill.qiaoImplemented = true

skill:addEffect("active", {
  card_num = 1,
  target_num = 0,
  interaction = function(self)
    return UI.ComboBox { choices = { "qiao_jiezhao_top", "qiao_jiezhao_discard" } }
  end,
  card_filter = function(self, p, id, selected)
    if #selected > 0 or not M.own(p, id) then
      return false
    end
    if self.interaction.data == "qiao_jiezhao_top" then
      return true
    end
    return table.contains(p:getCardIds("h"), id)
      and not p:prohibitDiscard(id)
      and Fk:getCardById(id):getTypeString() == self.support_type
  end,
})
Fk:loadTranslationTable {
  [skill.name] = "截诏助战",
  qiao_jiezhao_top = "置于牌堆顶助战",
  qiao_jiezhao_discard = "弃置同类别手牌助战",
}

return skill
