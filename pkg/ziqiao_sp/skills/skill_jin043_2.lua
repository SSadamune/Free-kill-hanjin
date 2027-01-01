-- JIN043 邓艾 · 急袭
-- 主将技（☯️-1），你可以将一张“田”当【逐近弃远】<助战→执行两项>使用。
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin043_2",
  tags = { Skill.MainPlace },
}
skill.ziqiaoImplemented = true

skill:addEffect("viewas", {
  anim_type = "control",
  prompt = "#ziqiao__skill_jin043_2-use",
  pattern = "ziqiao__chasing_near",
  expand_pile = SP.TIAN_PILE,
  card_filter = function(self, player, to_select, selected)
    return #selected == 0 and table.contains(player:getPile(SP.TIAN_PILE), to_select)
  end,
  view_as = function(self, player, cards)
    if #cards ~= 1 then return nil end
    local card = Fk:cloneCard("ziqiao__chasing_near")
    card:addSubcards(cards)
    card.skillName = skill.name
    return card
  end,
  before_use = function(self, player, use)
    Adaptation.addEntry(use, { condition = "zhuzhan", effect = "execute_both" })
  end,
  enabled_at_play = function(self, player)
    return #player:getPile(SP.TIAN_PILE) > 0
  end,
  enabled_at_response = Util.FalseFunc,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin043_2-use"] = "急袭：你可以将一张“田”当【逐近弃远】<助战→执行两项>使用",
}

return skill
