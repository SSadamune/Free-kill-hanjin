local skill = fk.CreateSkill { name = "ziqiao__skill_jin026_2" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local function candidates(data)
  return table.filter(data.tos, function(to)
    return not to.dead and not to:isKongcheng() and not (data.damageDealt and data.damageDealt[to])
  end)
end
skill:addEffect(fk.CardUseFinished, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and D.isDamageCard(data.card) and #candidates(data) > 0
  end,
  on_cost = function(self, event, target, player, data) return B.chooseCost(self, event, player, candidates(data), "#ziqiao_yidu-target") end,
  on_use = function(self, event, target, player)
    local to = event:getCostData(self).tos[1]
    local ids = player.room:askToChooseCards(player, {
      target = to, min = 1, max = math.min(2, to:getHandcardNum()),
      flag = "h", skill_name = skill.name,
      prompt = "#ziqiao_yidu-reveal::" .. to.id .. ":" .. skill.name,
    })
    if #ids == 0 then return end
    to:showCards(ids)
    if table.every(ids, function(id) return Fk:getCardById(id).color == Fk:getCardById(ids[1]).color end) then
      local remaining = table.filter(ids, function(id) return table.contains(to:getCardIds("h"), id) end)
      if #remaining > 0 then player.room:throwCard(remaining, skill.name, to, player) end
    end
  end,
})

return skill
