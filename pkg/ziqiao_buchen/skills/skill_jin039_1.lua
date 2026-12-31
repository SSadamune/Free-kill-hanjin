local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_jin039_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
skill:addEffect(fk.DamageCaused, {
  can_trigger = function(self, event, target, player, data)
    return data.from and B.same(data.from, data.to) and player:hasSkill(skill.name) and Discard.discardableCount(player, {include_equip = true, skill_name = skill.name}) > 0
  end,
  on_cost = function(self, event, target, player)
    local cards = player.room:askToDiscard(player, {
      min_num = 1, max_num = 1, include_equip = true,
      cancelable = true, skip = true, skill_name = skill.name,
      prompt = "#ziqiao_shante-damage",
    })
    if #cards == 1 then event:setCostData(self, {cards = cards}); return true end
  end,
  on_use = function(self, event, target, player, data)
    player.room:throwCard(event:getCostData(self).cards, skill.name, player, player)
    data:changeDamage(1)
  end,
})

return skill
