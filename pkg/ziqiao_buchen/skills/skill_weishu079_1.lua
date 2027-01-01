local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local skill = fk.CreateSkill { name = "ziqiao__skill_weishu079_1", derived_piles = "ziqiao_mengda_letter" }
skill.ziqiaoImplemented = true
skill:addEffect(fk.DamageInflicted, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or #player:getPile("ziqiao_mengda_letter") > 0 or not data.card then return false end
    local ids = Materials.current(player.room, data.card)
    return #ids > 0
  end,
  on_use = function(self, event, target, player, data)
    local ids = Materials.current(player.room, data.card)
    if #ids == 0 then return end
    player:addToPile("ziqiao_mengda_letter", ids, true, skill.name)
    if table.every(ids, function(id) return table.contains(player:getPile("ziqiao_mengda_letter"), id) end) then data:preventDamage() end
  end,
})
Fk:loadTranslationTable { ["ziqiao_mengda_letter"] = "函" }

return skill
