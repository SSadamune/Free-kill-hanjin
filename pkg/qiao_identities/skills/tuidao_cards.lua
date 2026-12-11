local OnlyAs = require "packages.qiao.pkg.qiao_mode.rules.only_as"
local skill = fk.CreateSkill {name = "qiao__tuidao_cards"}
OnlyAs.addViewAsEffect(skill, "tuidao", "#qiao__tuidao-use")
skill:addEffect(fk.TurnEnd, {
  late_refresh = true,
  can_refresh = function(self, event, target, p) return p:hasSkill(skill.name, true, true) end,
  on_refresh = function(self, event, target, p) p.room:handleAddLoseSkills(p, "-" .. skill.name, nil, false, true) end,
})
return skill
