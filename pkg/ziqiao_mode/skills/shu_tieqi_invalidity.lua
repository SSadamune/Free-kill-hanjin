local Tieqi = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.tieqi"
local skill = fk.CreateSkill { name = "ziqiao__shu_tieqi_invalidity" }

skill:addEffect("invalidity", {
  invalidity_func = function(_, from, target) return Tieqi.invalidates(from, target) end,
})

return skill
