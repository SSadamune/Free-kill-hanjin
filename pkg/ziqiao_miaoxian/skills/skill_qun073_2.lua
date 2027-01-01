local D = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.dianhua"
local skill = fk.CreateSkill { name = D.name, attached_skill_name = D.attached }
skill.ziqiaoDeferredLog = true
skill:addEffect("active", D.active())
D.install(skill)
return skill
