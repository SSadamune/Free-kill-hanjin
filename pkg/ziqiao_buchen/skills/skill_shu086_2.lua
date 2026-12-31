local Distance = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.distance_corrections"
local skill = fk.CreateSkill { name = Distance.LANGJI, tags = {Skill.Compulsory} }
skill.ziqiaoImplemented = true
local mark = Distance.LANGJI_TARGETED
skill:addEffect(fk.TargetConfirming, {
  global = true,
  can_refresh = function(self, event, target, p) return p == target and p:getMark(mark) == 0 end,
  on_refresh = function(self, event, target, p)
    p.room:setPlayerMark(p, mark, 1)
  end,
})
skill:addEffect("distance", {
  correct_func = function(self, from, to)
    return Distance.correction(from, skill.name) + Distance.correction(to, skill.name)
  end,
})

return skill
