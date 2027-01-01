local skill = fk.CreateSkill { name = "ziqiao__skill_shuhan077_1" }
skill.ziqiaoImplemented = true
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local L = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.lower.util"
skill:addEffect(fk.TargetConfirming, {
  can_trigger = function(self, event, target, p, data)
    return not data.cancelled and p:hasSkill(skill.name) and (target == p or target.hp == 1) and data.card.type == Card.TypeTrick and J.isDamageCard(data.card)
  end,
  on_use = function(self, event, target, p, data)
    data:cancelTarget(target)
    if not data.from or data.from == p or data.from.dead or not L.askSlash(p.room, p, data.from, skill.name, "#ziqiao_juyi-slash::" .. data.from.id) then p.room:loseHp(p, 1, skill.name) end
  end,
})

return skill
