-- HAN088 刘曦 · 待旦：从本次弃置的【杀】中选择花色各不相同的牌置为“戈”。
local skill = fk.CreateSkill {
  name = "#ziqiao__skill_han088_1_select",
}

local function candidateIds(self)
  return type(self.candidates) == "table" and self.candidates or {}
end

skill:addEffect("active", {
  min_card_num = 1,
  max_card_num = function(self, player)
    local suits, count = {}, 0
    for _, cid in ipairs(candidateIds(self)) do
      local c = Fk:getCardById(cid, true)
      if c and c.suit ~= Card.NoSuit and not suits[c.suit] then
        suits[c.suit] = true
        count = count + 1
      end
    end
    return count
  end,
  target_num = 0,
  expand_pile = function(self, player)
    return candidateIds(self)
  end,
  card_filter = function(self, player, to_select, selected)
    if not table.contains(candidateIds(self), to_select) then return false end
    local card = Fk:getCardById(to_select, true)
    if card == nil or card.suit == Card.NoSuit then return false end
    for _, cid in ipairs(selected) do
      local chosen = Fk:getCardById(cid, true)
      if chosen and chosen.suit == card.suit then return false end
    end
    return true
  end,
  target_filter = Util.FalseFunc,
  feasible = function(self, player, selected, selected_cards)
    return #selected == 0 and #selected_cards >= 1
  end,
})

return skill
