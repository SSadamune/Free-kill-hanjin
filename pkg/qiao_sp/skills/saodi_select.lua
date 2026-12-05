-- WEI085 田豫 · 扫狄：同一最短路径多选追加目标辅助技能。
local skill = fk.CreateSkill {
  name = "#qiao__skill_wei085_1_select",
}

local function candidatePaths(extra)
  if type(extra) ~= "table" then return {}, {} end
  return extra.cw or {}, extra.ccw or {}
end

skill:addEffect("active", {
  min_card_num = 0,
  max_card_num = 0,
  min_target_num = 1,
  max_target_num = function(self, player)
    local cw, ccw = candidatePaths(self.extra_data)
    return math.max(#cw, #ccw)
  end,
  card_filter = Util.FalseFunc,
  target_filter = function(self, player, to_select, selected)
    local cw, ccw = candidatePaths(self.extra_data)
    local inCw = table.contains(cw, to_select.id)
    local inCcw = table.contains(ccw, to_select.id)
    if not inCw and not inCcw then return false end
    if #selected == 0 then return true end
    local allCw = inCw
    local allCcw = inCcw
    for _, p in ipairs(selected) do
      if not table.contains(cw, p.id) then allCw = false end
      if not table.contains(ccw, p.id) then allCcw = false end
    end
    return allCw or allCcw
  end,
  feasible = function(self, player, selected, selected_cards)
    return #selected >= 1 and #selected_cards == 0
  end,
})

return skill
