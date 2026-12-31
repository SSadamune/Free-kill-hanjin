local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
local skill = fk.CreateSkill { name = "ziqiao__skill_qun073_1" }
local pile, used = "$ziqiao_falu", "ziqiao_zhenyi-turn"
Markers.register(skill.name, pile)

local function hasSuit(player, suit)
  return table.find(player:getPile(pile), function(id)
    return Fk:getCardById(id, true).suit == suit
  end) ~= nil
end

local function available(player, card)
  if card.suit == Card.NoSuit or hasSuit(player, card.suit) then return {} end
  return Materials.current(player.room, card)
end

skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and #available(player, data.card) > 0
  end,
  on_use = function(self, event, target, player, data)
    local source = Markers.chooseForSkill(player, self, skill.name)
    local ids = available(player, data.card)
    if source and #ids > 0 then Markers.put(player, source, skill.name, ids, true) end
  end,
})

local function natures(player)
  local selected = player:getTableMark(used)
  return table.filter({ fk.FireDamage, fk.ThunderDamage, fk.IceDamage }, function(nature)
    return not table.contains(selected, nature)
  end)
end

-- 先确定属性，随后由通用冰冻伤害规则处理防伤拆牌（包括非杀牌）。
skill:addEffect(fk.DamageCaused, {
  priority = 1,
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and data.damageType == fk.NormalDamage and data.card
      and hasSuit(player, data.card.suit) and #natures(player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local possible = natures(player)
    local choices = table.map(possible, function(n) return Fk:getDamageNatureName(n) end)
    table.insert(choices, "Cancel")
    local choice = player.room:askToChoice(player, {
      choices = choices, skill_name = skill.name, prompt = "#ziqiao-zhenyi::" .. data.to.id,
    })
    for _, n in ipairs(possible) do
      if choice == Fk:getDamageNatureName(n) then
        event:setCostData(self, { nature = n })
        return true
      end
    end
  end,
  on_use = function(self, event, target, player, data)
    local nature = event:getCostData(self).nature
    if data.damageType == fk.NormalDamage and table.contains(natures(player), nature) then
      data.damageType = nature
      player.room:addTableMark(player, used, nature)
    end
  end,
})

Fk:loadTranslationTable {
  [pile] = "法箓",
  ["#ziqiao-zhenyi"] = "真仪：可改变此次对 %dest 造成的普通伤害的属性",
}
return skill
