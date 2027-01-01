local skill = fk.CreateSkill { name = "ziqiao__xiansi_other&" }
skill.ziqiaoImplemented = true
local root, pile = "ziqiao__skill_shu030_1", "ziqiao_fa_ni"

local function available(p)
  local ids = {}
  for _, holder in ipairs(Fk:currentRoom():getPresentPlayers()) do
    if holder ~= p and holder:hasShownSkill(root) then
      local cards = holder:getPile(pile)
      for _, id in ipairs(cards) do
        local color = Fk:getCardById(id).color
        if color ~= Card.NoColor and table.find(cards, function(other)
          return other ~= id and Fk:getCardById(other).color == color
        end) then table.insert(ids, id) end
      end
    end
  end
  return ids
end

local function owner(p, cards)
  if #cards ~= 2 or cards[1] == cards[2] then return end
  local color = Fk:getCardById(cards[1]).color
  if color == Card.NoColor or color ~= Fk:getCardById(cards[2]).color then return end
  return table.find(Fk:currentRoom():getPresentPlayers(), function(to)
    return to ~= p and to:hasShownSkill(root) and table.contains(to:getPile(pile), cards[1])
      and table.contains(to:getPile(pile), cards[2])
  end)
end

skill:addEffect("viewas", {
  card_num = 2,
  pattern = "slash", prompt = "#ziqiao-xiansi-slash",
  expand_pile = function(self, p) return available(p) end,
  card_filter = function(self, p, id, selected)
    if #selected == 0 then return table.contains(available(p), id) end
    return #selected == 1 and owner(p, { selected[1], id }) ~= nil
  end,
  view_as = function(self, p, cards)
    local to = owner(p, cards)
    if not to then return end
    local card = Fk:cloneCard("ziqiao__slash")
    card:addSubcards(cards)
    card.skillName = skill.name
    card.ziqiaoXiansiTarget = to.id
    return card
  end,
  before_use = function(self, p, use)
    local to = owner(p, use.card.subcards)
    if not to or #use.tos ~= 1 or use.tos[1] ~= to then return skill.name end
  end,
  enabled_at_play = function(self, p) return #available(p) > 0 end,
  enabled_at_response = function(self, p, response) return not response and #available(p) > 0 end,
})
skill:addEffect("prohibit", {
  is_prohibited = function(self, from, to, card)
    return card and card.ziqiaoXiansiTarget and card.ziqiaoXiansiTarget ~= to.id
  end,
})
skill:addEffect(fk.PreCardUse, {
  global = true, mute = true, is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    return p == target and table.contains(data.card.skillNames, skill.name)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    local card = data.card
    local to = owner(p, card.subcards)
    return not to or #data.tos ~= 1 or data.tos[1] ~= to or p:prohibitUse(card)
      or not card:getSkill(p):targetFilter(p, to, {}, card.subcards, card, data.extra_data)
  end,
})
Fk:loadTranslationTable {
  [skill.name] = "陷嗣",
  [":" .. skill.name] = "其他角色需要对你使用【杀】时，其可以将两张同颜色的“逆”当【杀】对你使用。",
  ["#ziqiao-xiansi-slash"] = "陷嗣：选择同一名刘封的两张同色“逆”，当【杀】对其使用",
}
return skill
