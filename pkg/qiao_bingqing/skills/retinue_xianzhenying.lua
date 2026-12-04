local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local S = require "packages.qiao.pkg.qiao_bingqing.nu"
local skill = fk.CreateSkill { name = "qiao__retinue_skill_xianzhenying" }
local pattern = "peach,analeptic;.|.|.|.|.|equip"
local payment = {skill_name = skill.name, include_equip = true, pattern = pattern}
skill:addEffect(fk.DamageCaused, {
  on_trigger = S.each,
  can_trigger = function(self, event, target, p, data)
    return p == target and p:hasSkill(skill.name) and data.card and data.card.trueName == "slash"
      and (not p:isKongcheng() or #Discard.discardableCards(p, payment) > 0)
  end,
  on_cost = function(self, event, target, p)
    local cards = p.room:askToDiscard(p, { min_num = 1, max_num = 1, pattern = pattern,
      skill_name = skill.name, include_equip = true, cancelable = true, skip = true, prompt = "#qiao_xianzhenying-discard" })
    event:setCostData(self, { cards = cards })
    return #cards == 1 and Discard.canPay(p, cards, payment)
  end,
  on_use = function(self, event, target, p, data)
    if not Discard.payDiscardCost(p, event:getCostData(self).cards, payment) then return end
    data:changeDamage(1)
  end,
})
Fk:loadTranslationTable { ["#qiao_xianzhenying-discard"] = "陷阵营：你可以弃置一张【桃】、【酒】或装备牌，令此伤害+1" }
return skill
