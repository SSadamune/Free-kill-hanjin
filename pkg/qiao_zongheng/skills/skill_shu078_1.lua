local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "qiao__skill_shu078_1" }

skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.from ~= p and not data.from.dead
      and not H.compareKingdomWith(p, data.from) and not data.from:isNude() and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0
  end,
  on_use = function(self, event, target, p, data)
    local room = p.room
    local id = room:askToChooseCard(p, {
      target = data.from, flag = "he", skill_name = skill.name,
      prompt = "#qiao_qiao-first-discard::" .. data.from.id .. ":" .. skill.name,
    })
    room:throwCard(id, skill.name, data.from, p)
    if not p.dead then room:askToDiscard(p, {
      min_num = 1, max_num = 1, include_equip = true,
      cancelable = false, skill_name = skill.name,
      prompt = "#qiao_qiao-self-discard",
    }) end
  end,
})

return skill
