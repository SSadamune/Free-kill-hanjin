local skill = fk.CreateSkill { name = "qiao__skill_am_wu122_2", tags = { Skill.Compulsory } }
skill.qiaoImplemented = true
local S = require "packages.qiao.pkg.qiao_buchen.sunchen"
local function listed(player, other)
  return other and other ~= player and table.contains(player:getTableMark(S.factions), other.kingdom)
end
skill:addEffect(fk.DamageCaused, {
  can_trigger = function(self, event, target, player, data)
    return data.from == player and listed(player, data.to) and player:hasSkill(skill.name)
      and data.card and data.card.trueName == "slash"
  end,
  on_use = function(self, event, target, player, data) data:changeDamage(1) end,
})
skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, player, data)
    return data.to == player and listed(player, data.from) and player:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, player, data)
    data:changeDamage(data.card and data.card.trueName == "slash" and 1 or -1)
  end,
})

return skill
