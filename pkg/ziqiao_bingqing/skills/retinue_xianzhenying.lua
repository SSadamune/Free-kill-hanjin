local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.nu"
local skill = fk.CreateSkill { name = "ziqiao__retinue_skill_xianzhenying" }
local pattern = "peach,analeptic;.|.|.|.|.|equip"
local payment = {skill_name = skill.name, include_equip = true, pattern = pattern,
  discard_mode = "cost", min_num = 1, max_num = 1, cancelable = true, skip = true, prompt = "#ziqiao_xianzhenying-discard"}
skill:addEffect(fk.DamageCaused, {
  on_trigger = S.each,
  can_trigger = function(self, event, target, p, data)
    return p == target and p:hasSkill(skill.name) and data.card and data.card.trueName == "slash"
      and Discard.check(p, payment).executable
  end,
  on_cost = function(self, event, target, p)
    local cards = p.room:askToDiscard(p, table.simpleClone(payment))
    event:setCostData(self, { cards = cards })
    return #cards == 1 and Discard.canPay(p, cards, payment)
  end,
  on_use = function(self, event, target, p, data)
    if not Discard.payDiscardCost(p, event:getCostData(self).cards, payment) then return end
    data:changeDamage(1)
  end,
})
Fk:loadTranslationTable { ["#ziqiao_xianzhenying-discard"] = "陷阵营：你可以弃置一张【桃】、【酒】或装备牌，令此伤害+1" }
return skill
