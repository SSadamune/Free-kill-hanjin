local skill = fk.CreateSkill { name = "ziqiao__skill_jin026_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local effect = {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and player.room.current ~= player
      and data.card.type == Card.TypeBasic and not table.find(player.room.alive_players, function(p) return p.dying end)
  end,
  on_cost = function(self, event, target, player, data)
    return B.chooseCost(self, event, player, table.filter(player.room.alive_players, function(p) return p.hp >= player.hp end), "#ziqiao_zhefu-target:::" .. data.card.trueName)
  end,
  on_use = function(self, event, target, player, data)
    local room, to = player.room, event:getCostData(self).tos[1]
    local paid = room:askToDiscard(to, { min_num = 1, max_num = 1, include_equip = true,
      skill_name = skill.name, pattern = data.card.trueName, cancelable = true,
      prompt = "#ziqiao-zhefu-discard:::" .. data.card.trueName })
    if #paid == 0 and not to.dead then room:damage { from = player, to = to, damage = 1, skillName = skill.name } end
  end,
}
skill:addEffect(fk.CardUseFinished, effect)
skill:addEffect(fk.CardRespondFinished, effect)
Fk:loadTranslationTable { ["#ziqiao-zhefu-discard"] = "哲妇：弃置一张【%arg】，否则受到1点伤害" }

return skill
