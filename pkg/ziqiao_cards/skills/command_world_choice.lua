local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "#ziqiao__command_world_choice" }

local function enabledChoices(extra, cards)
  local options = {}
  if extra.canAttack and (extra.exempt or #cards == 1) then table.insert(options, extra.attack) end
  if extra.canTake then table.insert(options, extra.take) end
  return options
end

skill:addEffect("active", {
  expand_pile = Discard.discardSkillPile,
  target_num = 0,
  min_card_num = 0,
  max_card_num = 1,
  card_filter = function(self, player, id, selected)
    local extra = self._extra_data or {}
    return extra.canAttack and not extra.exempt and #selected == 0
      and table.contains(Discard.discardableCards(player, {include_equip = false, skill_name = skill.name}), id)
  end,
  interaction = function(self)
    local extra = self._extra_data or {}
    return UI.OptionBox {
      options = { extra.attack, extra.take },
      all_options = { extra.attack, extra.take },
      direct_send = true,
    }
  end,
  refresh_interaction = function(self, player, cards, targets, extra)
    return enabledChoices(extra, cards)
  end,
  feasible = function(self, player, targets, cards)
    return #targets == 0 and #cards <= 1
      and table.contains(enabledChoices(self._extra_data or {}, cards), self.interaction.data)
  end,
})

return skill
