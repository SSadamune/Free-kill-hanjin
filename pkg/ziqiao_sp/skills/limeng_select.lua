local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill { name = "#ziqiao__skill_jin058_2_select" }

skill:addEffect("active", {
  card_num = 1,
  target_num = 2,
  include_equip = true,
  expand_pile = function(self, player)
    return SharedDiscard.check(player, SP.LIMENG_COST).shared
  end,
  card_filter = function(self, player, to_select, selected)
    return SharedDiscard.canSelect(player, to_select, selected, SP.LIMENG_COST)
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
