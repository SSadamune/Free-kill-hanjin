local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu074_1" }

skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target == p and p.phase == Player.Draw and p:hasSkill(skill.name)
      and table.every(p.room:getPresentPlayers(), function(other) return p:getHandcardNum() <= other:getHandcardNum() end)
  end,
  on_use = function(self, event, target, p)
    local allies = table.filter(p.room:getPresentPlayers(), function(other) return H.compareKingdomWith(p, other) end)
    p.room:sortByAction(allies)
    for _, other in ipairs(allies) do if not other.dead then other:drawCards(1, skill.name) end end
  end,
})

return skill
