local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local skill = fk.CreateSkill { name = "ziqiao__skill_hanwu071_2" }
skill.ziqiaoImplemented = true

skill:addEffect(fk.TargetConfirming, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name)
      and (target == p or target.hp == 1)
      and J.isDamageCard(data.card)
      and data:isOnlyTarget(target)
      and p:canPindian(data.from)
      and p:getMark(skill.name .. "-turn") == 0
  end,
  on_use = function(self, event, target, p, data)
    local pd = p:pindian({ data.from }, skill.name)
    if pd.results[data.from].winner == p then
      data:cancelTarget(target)
    else
      p.room:setPlayerMark(p, skill.name .. "-turn", 1)
    end
  end,
})

return skill
