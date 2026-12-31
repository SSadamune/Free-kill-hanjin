local skill = fk.CreateSkill { name = "ziqiao__skill_jin045_1" }

local lure, arrows = "ziqiao__lure_tiger", "ziqiao__archery_attack"
--- 【万箭齐发】的合法目标只计存活且未移出的其他角色。
local function legalTargets(p, card)
  return table.filter(card:getAvailableTargets(p), function(to)
    return to:isAlive() and not to:isRemoved()
  end)
end
local function convert(p, id, name)
  if name ~= lure and name ~= arrows then return nil end
  local material = Fk:getCardById(id)
  if name == lure then
    if not table.contains(p:getCardIds("h"), id) then return nil end
  elseif material.sub_type ~= Card.SubtypeWeapon or not table.contains(p:getCardIds("he"), id) then
    return nil
  end
  local card = Fk:cloneCard(name)
  card:addSubcard(id)
  card.skillName = skill.name
  if name == arrows then
    local targets = legalTargets(p, card)
    if #targets == 0 or #targets > material:getAttackRange() then return nil end
  end
  return card
end

skill:addEffect("viewas", {
  card_num = 1,
  prompt = "#ziqiao_jizhan-activate",
  pattern = lure .. "," .. arrows, include_equip = true,
  interaction = function(self, p)
    local names = p:getViewAsCardNames(self.name, { lure, arrows })
    return UI.CardNameBox { choices = names, all_choices = { lure, arrows } }
  end,
  card_filter = function(self, p, id, selected)
    return #selected == 0 and convert(p, id, self.interaction.data) ~= nil
  end,
  view_as = function(self, p, ids)
    if #ids == 1 then return convert(p, ids[1], self.interaction.data) end
  end,
  before_use = function(self, p, use)
    if use.card.name ~= arrows then return end
    local ids = use.card.subcards
    if #ids ~= 1 or not convert(p, ids[1], arrows) then return skill.name end
    -- 空目标由引擎自动指定全体。带显式目标的用牌请求同样须覆盖全部合法角色。
    if #use.tos > 0 then
      local legal = legalTargets(p, use.card)
      if #use.tos ~= #legal or not table.every(legal, function(to) return table.contains(use.tos, to) end) then
        return skill.name
      end
    end
  end,
  enabled_at_response = function(self, p, response) return not response end,
})
skill:addEffect(fk.TargetSpecified, {
  is_delay_effect = true,
  can_refresh = function(self, event, target, p, data)
    return p == target and table.contains(data.card.skillNames, skill.name)
  end,
  on_refresh = function(self, event, target, p, data) data.to:addQinggangTag(data) end,
})

return skill
