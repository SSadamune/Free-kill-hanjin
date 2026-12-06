local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "qiao__skill_hanwu071_1" }
skill.qiaoImplemented = true

skill:addEffect(fk.PindianCardsDisplaying, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name) and (data.from == p or data.results[p] ~= nil)
  end,
  on_use = function(self, event, target, p, data)
    local card = data.from == p and data.fromCard or data.results[p].toCard
    if not card then
      return
    end
    data.qiao_jusang = data.qiao_jusang or {}
    data.qiao_jusang[p.id] = card:getEffectiveId()
    p.room:changePindianNumber(data, p, -3, skill.name)
  end,
})
skill:addEffect(fk.PindianFinished, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    local id = data.qiao_jusang and data.qiao_jusang[p.id]
    return M.present(p) and id ~= nil and p.room:getCardArea(id) == Card.Processing
  end,
  on_trigger = function(self, event, target, p, data)
    local id = data.qiao_jusang[p.id]
    p.room:obtainCard(p, id, true, fk.ReasonPindian, p, skill.name)
  end,
})

return skill
