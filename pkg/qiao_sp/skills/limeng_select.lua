local SharedDiscard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill { name = "#qiao__skill_jin058_2_select" }

skill:addEffect("active", {
  card_num = 1,
  target_num = 2,
  card_filter = function(self, player, to_select, selected)
    if #selected ~= 0 then return false end
    local card = Fk:getCardById(to_select)
    if not card or card.type == Card.TypeBasic then return false end
    if not table.contains(player:getCardIds("he"), to_select) then return false end
    return not player:prohibitDiscard(to_select)
      and SharedDiscard.check(player, {
        skill_name = "qiao__skill_jin058_2",
        discard_mode = "cost",
        include_equip = true,
        pattern = tostring(Exppattern { id = { to_select } }),
        min_num = 1,
        max_num = 1,
      }).executable
  end,
  target_filter = function(self, player, to_select, selected)
    local room = Fk:currentRoom()
    if #selected == 0 then
      for _, other in ipairs(room:getPresentPlayers()) do
        if other ~= to_select and SP.areLimengPair(room, to_select, other) then
          return true
        end
      end
      return false
    elseif #selected == 1 then
      return SP.areLimengPair(room, selected[1], to_select)
    end
    return false
  end,
})

return skill
