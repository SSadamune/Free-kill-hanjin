local Materials = require "packages.qiao.pkg.qiao_mode.rules.card_materials"
local skill = fk.CreateSkill { name = "qiao__skill_weishu079_1", derived_piles = "qiao_mengda_letter" }
skill.qiaoImplemented = true
skill:addEffect(fk.DamageInflicted, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or #player:getPile("qiao_mengda_letter") > 0 or not data.card then return false end
    local ids = Materials.current(player.room, data.card)
    return #ids > 0
  end,
  on_use = function(self, event, target, player, data)
    local ids = Materials.current(player.room, data.card)
    if #ids == 0 then return end
    player:addToPile("qiao_mengda_letter", ids, true, skill.name)
    if table.every(ids, function(id) return table.contains(player:getPile("qiao_mengda_letter"), id) end) then data:preventDamage() end
  end,
})
Fk:loadTranslationTable { ["qiao_mengda_letter"] = "函" }

return skill
