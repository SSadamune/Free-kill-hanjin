local skill = fk.CreateSkill { name = "ziqiao__skill_qun050_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return target == p
      and p:hasSkill(skill.name)
      and data.use:isOnlyTarget(p)
      and data.card.color == Card.Red
      and (data.card.type == Card.TypeBasic or data.card:isCommonTrick())
  end,
  on_use = function(self, event, target, p, data) data.use:changeEffectTimes(p, 1) end,
})
skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p)
    return p == target
      and p:hasSkill(skill.name)
      and #p.room.logic:getActualDamageEvents(2, function(e) return e.data.to == p end, Player.HistoryTurn) == 1
  end,
  on_use = function(self, event, target, p, data)
    data:preventDamage()
    local position = H.inGeneralSkills(p, skill.name)
    if position then H.removeGeneral(p, position == "d") end
  end,
})

return skill
