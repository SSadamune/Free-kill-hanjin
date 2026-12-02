local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "qiao__skill_shuqun038_2" }
skill.qiaoImplemented = true

skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.card.type == Card.TypeEquip
  end,
  on_cost = function(self, event, target, p)
    local to = M.choose(p, p.room:getPresentPlayers(), skill.name, "#qiao_hengzi-remove")
    if to then
      event:setCostData(self, { tos = { to } })
      return true
    end
  end,
  on_use = function(self, event, target, p)
    M.removeForTurn(event:getCostData(self).tos[1])
  end,
})

return skill
