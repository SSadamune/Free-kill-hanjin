local D = require "packages.qiao.pkg.qiao_miaoxian.dianhua"
local skill = fk.CreateSkill { name = D.attached }
skill:addEffect("active", D.active())
return skill
