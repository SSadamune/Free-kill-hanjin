local M = {}
local function names(predicate)
  local result = {}
  for name, card in pairs(Fk.all_card_types) do
    if name:startsWith("ziqiao__") and not card.is_derived and not card.shell and predicate(card) then
      table.insert(result, name)
    end
  end
  table.sort(result)
  return result
end
function M.available()
  return names(function(c) return c.type == Card.TypeBasic or c:isCommonTrick() end)
end
function M.singleTricks(player)
  return names(function(c)
    if not c:isCommonTrick() or table.contains({"nullification", "iron_chain", "burning_camps"}, c.trueName) then return false end
    return c.skill and not c.multiple_targets and c.skill:getMinTargetNum(player) == 1
      and (c.skill.target_num == 1 or c.skill.max_target_num == 1)
  end)
end
return M
