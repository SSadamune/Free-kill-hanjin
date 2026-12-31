local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu038_1" }
skill.ziqiaoImplemented = true

local types = skill.name .. "-turn"
local function subtypes(card)
  if Fk.packages.ziqiao_cards.ziqiao_cards.isDualMount(card) then
    return { Card.SubtypeOffensiveRide, Card.SubtypeDefensiveRide }
  end
  return { card.sub_type }
end
local function valid(p, id)
  local card = Fk:getCardById(id)
  return M.own(p, id)
    and card.type == Card.TypeEquip
    and table.every(subtypes(card), function(t)
      return not table.contains(p:getTableMark(types), t)
    end)
end
skill:addEffect("active", {
  prompt = "#ziqiao_xingzhu-activate",
  card_num = 1,
  interaction = function()
    return UI.ComboBox { choices = { "ziqiao_xingzhu_use", "recast" } }
  end,
  card_filter = function(self, p, id, selected)
    return #selected == 0 and valid(p, id)
  end,
  target_filter = function(self, p, to, selected, ids)
    if self.interaction.data ~= "ziqiao_xingzhu_use" or #ids ~= 1 then
      return false
    end
    local card = M.card("fight_together", skill.name, ids)
    return card.skill:targetFilter(p, to, selected, ids, card)
  end,
  feasible = function(self, p, targets, cards)
    if #cards ~= 1 then
      return false
    end
    if self.interaction.data == "recast" then
      return #targets == 0
    end
    local card = M.card("fight_together", skill.name, cards)
    return not p:prohibitUse(card) and card.skill:feasible(p, targets, cards, card)
  end,
  on_use = function(self, room, effect)
    local p, id = effect.from, effect.cards[1]
    if not valid(p, id) then
      return
    end
    for _, t in ipairs(subtypes(Fk:getCardById(id))) do
      room:addTableMarkIfNeed(p, types, t)
    end
    if self.interaction.data == "recast" then
      room:recastCard({ id }, p, skill.name)
    else
      room:useCard { from = p, tos = effect.tos, card = M.card("fight_together", skill.name, { id }) }
    end
  end,
})
Fk:loadTranslationTable { ziqiao_xingzhu_use = "当【勠力同心】使用" }

return skill
