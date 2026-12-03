local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "qiao__skill_weihan088_2" }
skill.qiaoImplemented = true
skill.qiaoCanPrelight = false -- 队列成员决定是否代受伤害，阎柔明置后才提供此选项。

skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p, data)
    return p:hasShownSkill(skill.name) and p:getMark(skill.name .. "-turn") == 0 and H.inFormationRelation(p, target)
  end,
  on_cost = function(self, event, target, p, data)
    local choices = H.getFormationRelation(target)
    p.room:sortByAction(choices)
    for _, to in ipairs(choices) do
      if M.invoke(to, skill.name, "#qiao_dizai-guard:" .. target.id) then
        event:setCostData(self, { tos = { to } })
        return true
      end
    end
  end,
  on_use = function(self, event, target, p, data)
    local to = event:getCostData(self).tos[1]
    p.room:setPlayerMark(p, skill.name .. "-turn", 1)
    local damage = {
      from = data.from,
      to = to,
      card = data.card,
      damage = data.damage,
      damageType = data.damageType,
      chain = data.chain,
      skillName = data.skillName,
      by_user = data.by_user,
    }
    data:preventDamage()
    p.room:damage(damage)
  end,
})
Fk:loadTranslationTable { ["#qiao_dizai-guard"] = "地载：是否将 %src 受到的伤害转移给自己？" }

return skill
