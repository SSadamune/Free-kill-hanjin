-- JIN017 王浑 · 献捷（由遄征永久获得）
-- 一张非伤害牌当带〈富甲→目标+1〉的【铁索连环】使用；材料可为手牌或装备。
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin017_3",
}
skill.ziqiaoImplemented = true

local CHAIN = "ziqiao__iron_chain"

local function isMaterial(id)
  local card = Fk:getCardById(id)
  return card ~= nil and not Damage.isDamageCard(card)
end

skill:addEffect("viewas", {
  card_num = 1,
  pattern = "iron_chain|.|.|.|" .. CHAIN,
  prompt = "#ziqiao__skill_jin017_3-prompt",
  include_equip = true,
  card_filter = function(self, player, to_select, selected)
    return #selected == 0 and isMaterial(to_select)
  end,
  view_as = function(self, player, cards)
    if #cards ~= 1 or not isMaterial(cards[1]) then return nil end
    local card = Fk:cloneCard(CHAIN)
    if card == nil then return nil end
    card.skillName = skill.name
    card:addSubcard(cards[1])
    A.setCardEntries(card, {
      { condition = "fujia", effect = "add_target" },
    })
    return card
  end,
  enabled_at_play = function(self, player)
    return table.find(player:getCardIds("he"), isMaterial) ~= nil
  end,
  enabled_at_response = function(self, player, response)
    return not response and table.find(player:getCardIds("he"), isMaterial) ~= nil
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_jin017_3"] = "献捷",
  [":ziqiao__skill_jin017_3"] = "你可以将一张非伤害牌当【铁索连环】〈富甲→目标+1〉使用。",
  ["#ziqiao__skill_jin017_3-prompt"] = "献捷：将一张非伤害牌当【铁索连环】使用（富甲：目标+1）",
}

return skill
