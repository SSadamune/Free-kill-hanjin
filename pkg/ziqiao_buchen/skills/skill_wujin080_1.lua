local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_wujin080_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local payment = {include_equip = true, skill_name = skill.name, min_num = 1, max_num = 1,
  discard_mode = "cost", cancelable = true, skip = true}
skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name) and B.same(p, target) and not target.chained
      and Discard.check(p, payment).executable
  end,
  on_cost = function(self, event, target, p)
    local request = table.simpleClone(payment)
    request.prompt = "#ziqiao_pingjiang-discard::" .. target.id
    local ids = p.room:askToDiscard(p, request)
    if #ids == 1 and Discard.canPay(p, ids, payment) then
      event:setCostData(self, { cards = ids })
      return true
    end
  end,
  on_use = function(self, event, target, p, data)
    if not Discard.payDiscardCost(p, event:getCostData(self).cards, payment) then return end
    if target.dead or target.chained then return end
    target:setChainState(true)
    if target.chained then data:preventDamage() end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_pingjiang-discard"] = "屏江：弃置一张牌并令 %dest 横置，防止其受到的伤害",
}

return skill
