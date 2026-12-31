local D = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.dianhua"
local skill = fk.CreateSkill { name = D.attached }
skill:addEffect("active", D.active())
return skill
