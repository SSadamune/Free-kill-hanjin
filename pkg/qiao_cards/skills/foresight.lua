local Scry = require "packages.qiao.pkg.qiao_mode.rules.scry"
local skill = fk.CreateSkill { name = "qiao__foresight_skill" }

skill:addEffect("cardskill", {
  prompt = "#qiao__foresight_skill",
  mod_target_filter = Util.TrueFunc,
  can_use = Util.CanUseToSelf,
  on_effect = function(self, room, effect)
    if effect.to.dead then return end
    room:askToGuanxing(effect.to, { cards = Scry.cards(room, effect.to, 2), skill_name = skill.name })
    room:drawCards(effect.to, 2, skill.name)
  end,
})

Fk:loadTranslationTable {
  ["qiao__foresight_skill"] = "洞烛先机",
  ["#qiao__foresight_skill"] = "观看牌堆顶两张牌，以任意顺序置于牌堆顶或牌堆底，然后摸两张牌",
}

return skill
