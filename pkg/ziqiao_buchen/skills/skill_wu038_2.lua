local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu038_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true

skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p, data)
    return target == p
      and p:hasSkill(skill.name)
      and p.chained
      and not data.chain
      and data.damageType ~= fk.NormalDamage
  end,
  on_use = function(self, event, target, p, data)
    local allies = table.filter(p.room:getOtherPlayers(p), function(to)
      return M.same(p, to)
    end)
    p.room:sortByAction(allies)
    local reset = false
    for _, to in ipairs(allies) do
      if M.present(to) and to.chained then
        to:setChainState(false)
        reset = reset or not to.chained
      end
    end
    if reset then
      data:changeDamage(1)
    end
  end,
})

return skill
