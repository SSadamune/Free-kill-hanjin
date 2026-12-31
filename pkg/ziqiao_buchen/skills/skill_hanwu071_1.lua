local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_hanwu071_1" }
skill.ziqiaoImplemented = true

skill:addEffect(fk.PindianCardsDisplaying, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name) and (data.from == p or data.results[p] ~= nil)
  end,
  on_use = function(self, event, target, p, data)
    local card = data.from == p and data.fromCard or data.results[p].toCard
    if not card then
      return
    end
    data.ziqiao_jusang = data.ziqiao_jusang or {}
    data.ziqiao_jusang[p.id] = card:getEffectiveId()
    p.room:changePindianNumber(data, p, -3, skill.name)
  end,
})
skill:addEffect(fk.PindianFinished, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    local id = data.ziqiao_jusang and data.ziqiao_jusang[p.id]
    return M.present(p) and id ~= nil and p.room:getCardArea(id) == Card.Processing
  end,
  on_trigger = function(self, event, target, p, data)
    local id = data.ziqiao_jusang[p.id]
    p.room:obtainCard(p, id, true, fk.ReasonPindian, p, skill.name)
  end,
})

return skill
