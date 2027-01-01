local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu078_1" }

skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.from ~= p and not data.from.dead
      and not H.compareKingdomWith(p, data.from) and not data.from:isNude()
      -- 卡面条件“若你有牌”只看宗预本人手牌区和装备区；“薪”/“奇珍”可以
      -- 补足通过条件后的弃牌，但不能把无牌变成有牌。
      and not p:isNude()
      and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0
  end,
  on_use = function(self, event, target, p, data)
    local room = p.room
    local id = room:askToChooseCard(p, {
      target = data.from, flag = "he", skill_name = skill.name,
      prompt = "#ziqiao_ziqiao-first-discard::" .. data.from.id .. ":" .. skill.name,
    })
    room:throwCard(id, skill.name, data.from, p)
    if not p.dead then room:askToDiscard(p, {
      min_num = 1, max_num = 1, include_equip = true,
      cancelable = false, skill_name = skill.name,
      prompt = "#ziqiao_ziqiao-self-discard",
    }) end
  end,
})

return skill
