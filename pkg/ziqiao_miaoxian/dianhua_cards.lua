-- 借用装备转化牌。候选表只用于界面，每次确认后再按当时的手牌和目标重建。
local FreeUse = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.free_use"
local M = {}
local spear, fan, cup = "ziqiao__spear", "ziqiao__five_elements_fan", "ziqiao__xuehai_mowangzun"
local active = { ziqiao__luminous_pearl = true, ziqiao__wooden_ox = true, ziqiao__sihai_liuqian = true }
local function canProvide(player, card, request)
  if not card or (request.pattern and not Exppattern:Parse(request.pattern):match(card)) then return false end
  if request.response then return not player:prohibitResponse(card) end
  if request.extra and request.extra.fix_user and request.extra.fix_user ~= player.id then return false end
  return #card:getAvailableTargets(player, request.extra) > 0
end

local function conversions(player, item, request, ids)
  if #ids ~= item.count or not table.every(ids, function(id)
    return table.contains(request.hand, id)
  end) then return {} end
  local cards
  if item.name == fan then
    cards = Fk.skill_skels[item.skill.name].conversions(player, ids[1])
  else
    cards = { item.skill:viewAs(player, ids) }
  end
  return table.filter(cards, function(card) return canProvide(player, card, request) end)
end

local function possibleActive(player, item)
  local skill = item.skill
  if not skill:canUse(player) then return false end
  if item.name == "ziqiao__sihai_liuqian" then
    return table.find(Fk:currentRoom():getPresentPlayers(), function(to)
      return skill:targetFilter(player, to, {}, {})
    end) ~= nil
  end
  local cards = player:getCardIds("he")
  if skill.expand_pile and type(skill.expand_pile) == "function" then
    table.insertTableIfNeed(cards, skill:expand_pile(player) or {})
  end
  return table.find(cards, function(id) return skill:cardFilter(player, id, {}) end) ~= nil
end

function M.canOffer(player, item, request)
  if active[item.name] then return request.play and possibleActive(player, item) end
  local hand = request.hand
  if item.name == cup then
    item.count = 0
    return not request.response and #conversions(player, item, request, {}) > 0
  end
  if item.name ~= spear and (item.name ~= fan or request.response) then return false end
  item.count, item.materials = item.name == spear and 2 or 1, {}
  if #hand < item.count then return false end
  if item.count == 1 then
    for _, id in ipairs(hand) do
      if #conversions(player, item, request, { id }) > 0 then item.materials[tostring(id)] = true end
    end
  else
    -- 逐对验证，保留本次请求的花色、禁用/禁打出和合法目标限制。
    for i, id in ipairs(hand) do
      for j = i + 1, #hand do
        local second = hand[j]
        if #conversions(player, item, request, { id, second }) > 0 then
          if request.probe then return true end
          local a, b = tostring(id), tostring(second)
          item.materials[a], item.materials[b] = item.materials[a] or {}, item.materials[b] or {}
          table.insert(item.materials[a], second)
          table.insert(item.materials[b], id)
        end
      end
    end
  end
  return next(item.materials) ~= nil
end

local function activeCost(player, item)
  local skill = item.skill
  local ok, cost = player.room:askToUseActiveSkill(player, {
    skill_name = skill.name, cancelable = true, skip = true,
  })
  if not ok or not cost or not skill:canUse(player) then return end
  local selected = {}
  for _, id in ipairs(cost.cards) do
    if table.contains(selected, id) or not skill:cardFilter(player, id, selected) then return end
    table.insert(selected, id)
  end
  if item.name == "ziqiao__sihai_liuqian" then
    if #selected ~= 0 or #cost.targets ~= 1
      or not skill:targetFilter(player, cost.targets[1], {}, {}) then return end
  elseif #cost.targets > 0 or #selected == 0 then
    return
  end
  return { from = player, cards = selected, tos = cost.targets }
end

function M.prepare(player, item, request, ids)
  if active[item.name] then return activeCost(player, item) end
  request.hand = player:getHandlyIds()
  local choices = conversions(player, item, request, ids)
  if #choices == 0 then return end
  local result = { from = player, card = choices[1], cards = ids, tos = {} }
  if request.response or item.name == cup then return result end
  local names = table.map(choices, function(card) return card.name end)
  local use = player.room:askToUseVirtualCard(player, {
    name = #names > 1 and names or names[1], subcards = ids, skill_name = item.skill.name,
    extra_data = request.extra, ziqiao_regular_use = request.play, cancelable = true, skip = true,
  })
  if not use or not use.card or not table.contains(names, use.card.name) or not use.tos or #use.tos == 0 then return end
  -- 选目标期间手牌、目标和可使用次数都可能变化，付法箓前按本次请求完整复核。
  request.hand = player:getHandlyIds()
  local current = table.find(conversions(player, item, request, ids), function(card)
    return card.name == use.card.name
  end)
  if not current then return end
  use.card = current
  if not FreeUse.validate(player.room, player, use, request.pattern, request.extra) then return end
  result.use, result.card, result.tos = use, use.card, use.tos
  return result
end

function M.execute(player, item, request, cost)
  local room = player.room
  if active[item.name] then
    room:useSkill(player, item.skill, function() item.skill:onUse(room, cost) end, cost)
    return
  end
  local result
  room:useSkill(player, item.skill, function()
    if item.name == cup then
      local params
      if not request.play then params = { pattern = request.pattern, extra_data = request.extra } end
      result = item.skill:onUse(room, { from = player, ziqiao_borrowed = true }, cost.card, params)
    else
      result = cost.use or { from = player, card = cost.card }
    end
  end, { from = player, cards = cost.cards, tos = cost.tos })
  if type(result) ~= "table" or not result.card then return end
  if request.play then room:useCard(result) else return result end
end

return M
