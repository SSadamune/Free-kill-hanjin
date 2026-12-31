local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
local skill = fk.CreateSkill { name = "ziqiao__skill_wei058_2", tags = { Skill.Compulsory } }

skill:addEffect(fk.PindianResultConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return data.winner and data.winner ~= p and (data.from == p or data.to == p) and p:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, p, data)
    local room = p.room
    room:damage { from = data.winner, to = p, damage = 1, skillName = skill.name }
    if p.dead then return end
    p:drawCards(3, skill.name)
    for _, who in ipairs(room.players) do room:setPlayerMark(who, Z.gusheLimit, 1) end
  end,
})

return skill
