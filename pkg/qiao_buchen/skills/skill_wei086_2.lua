local skill = fk.CreateSkill { name = "qiao__skill_wei086_2" }
skill.qiaoImplemented = true
local H = require "packages.hegemony.util"

local function price(p, to) return p:distanceTo(to) - 1 end

local function discardable(player)
  return table.filter(player:getCardIds("he"), function(id)
    return not player:prohibitDiscard(id)
  end)
end

local function legalTarget(player, to)
  if to == nil or to == player or to.dead or to:isRemoved() then return false end
  local n = price(player, to)
  return n > 0
    and H.compareKingdomWith(player, to, true)
    and #discardable(player) >= n
end

--- 可选的最大弃牌数；客户端查询与服务端复核共用同一范围。
local function maxPrice(player)
  local room = Fk:currentRoom()
  if room == nil then return 0 end
  local max = 0
  for _, to in ipairs(room:getPresentPlayers()) do
    if legalTarget(player, to) then
      max = math.max(max, price(player, to))
    end
  end
  return max
end

skill:addEffect("active", {
  prompt = "#qiao_daoyun-activate",
  target_num = 1,
  min_card_num = 0,
  max_card_num = function(self, player) return maxPrice(player) end,
  include_equip = true,
  max_phase_use_time = 1,
  target_filter = function(self, player, to_select, selected, cards)
    if #selected > 0 or not legalTarget(player, to_select) then return false end
    -- 已先选牌时，目标所需张数须与已选牌数一致；先选目标时由 card_filter 限制牌数。
    return #cards == 0 or #cards == price(player, to_select)
  end,
  card_filter = function(self, player, to_select, selected, targets)
    local card = Fk:getCardById(to_select)
    if card == nil or player:prohibitDiscard(card) then return false end
    local limit = #targets == 1 and price(player, targets[1]) or maxPrice(player)
    return #selected < limit
  end,
  feasible = function(self, player, targets, cards)
    return #targets == 1 and #cards == price(player, targets[1])
  end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos and effect.tos[1]
    local cards = effect.cards or {}
    if p == nil or to == nil or not legalTarget(p, to) then return end
    local n = price(p, to)
    if #cards ~= n then return end
    for _, id in ipairs(cards) do
      local card = Fk:getCardById(id)
      if card == nil or not table.contains(p:getCardIds("he"), id)
        or p:prohibitDiscard(card) then return
      end
    end
    room:throwCard(cards, skill.name, p, p)
    if p.dead or to.dead or to:isRemoved() then return end
    room:damage { from = p, to = to, damage = 1, skillName = skill.name }
    room:addTableMarkIfNeed(p, "qiao_daoyun-turn", to.id)
  end,
})
skill:addEffect("distance", {
  fixed_func = function(self, from, to)
    if table.contains(from:getTableMark("qiao_daoyun-turn"), to.id) then return 1 end
  end,
})

return skill
