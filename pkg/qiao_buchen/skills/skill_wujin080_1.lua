local skill = fk.CreateSkill { name = "qiao__skill_wujin080_1" }
skill.qiaoImplemented = true
local B = require "packages.qiao.pkg.qiao_buchen.util"
skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name) and B.same(p, target) and not target.chained and not p:isNude()
  end,
  on_cost = function(self, event, target, p)
    local ids = p.room:askToDiscard(
      p,
      {
        min_num = 1,
        max_num = 1,
        include_equip = true,
        cancelable = true,
        skill_name = skill.name,
        skip = true,
        prompt = "#qiao_pingjiang-discard::" .. target.id,
      }
    )
    if #ids > 0 then
      event:setCostData(self, { cards = ids })
      return true
    end
  end,
  on_use = function(self, event, target, p, data)
    p.room:throwCard(event:getCostData(self).cards, skill.name, p, p)
    if target.dead or target.chained then return end
    target:setChainState(true)
    if target.chained then data:preventDamage() end
  end,
})
Fk:loadTranslationTable {
  ["#qiao_pingjiang-discard"] = "屏江：弃置一张牌并令 %dest 横置，防止其受到的伤害",
}

return skill
