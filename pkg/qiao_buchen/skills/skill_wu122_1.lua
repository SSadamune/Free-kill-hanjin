local skill = fk.CreateSkill { name = "qiao__skill_wu122_1" }
skill.qiaoImplemented = true
local B = require "packages.qiao.pkg.qiao_buchen.util"
local D = require "packages.qiao.pkg.qiao_buchen.delayed"
-- useVirtualCard 在加入实体牌前检查禁用，这里必须用实际转化牌判断。
local function legalSlash(player, target, id)
  if target == player then return end
  local slash = Fk:cloneCard("qiao__slash")
  slash:addSubcard(id)
  slash.skillName = skill.name
  if not player:prohibitUse(slash) and not player:isProhibited(target, slash) then return slash end
end

local function materials(player, target)
  local slashes, black = {}, {}
  local canPlace = D.canPlace(target, "supply_shortage")
  for _, id in ipairs(player:getCardIds("he")) do
    local card = Fk:getCardById(id)
    if canPlace and card.color == Card.Black and card.type ~= Card.TypeTrick then
      table.insert(black, id)
    end
    if legalSlash(player, target, id) then table.insert(slashes, id) end
  end
  return slashes, black
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, player, data)
    if data.phase ~= Player.Start or not player:hasSkill(skill.name)
      or target.dead or target:isRemoved() or not B.same(target, player) then return false end
    local slashes, black = materials(player, target)
    return #slashes > 0 or #black > 0
  end,
  on_cost = function(self, event, target, player)
    local room = player.room
    local slashes, black = materials(player, target)
    local choices = {}
    if #slashes > 0 then table.insert(choices, "qiao_zhuanxing_slash") end
    if #black > 0 then table.insert(choices, "qiao_zhuanxing_supply") end
    local action = require("packages.qiao.pkg.qiao_mode.rules.trigger_selection").askOption(room, player, {
      choices = choices, skill_name = skill.name, buttons = true,
    })
    if not action then return false end
    local ids = action == "qiao_zhuanxing_slash" and slashes or black
    local selected = room:askToCards(player, {
      min_num = 1, max_num = 1, include_equip = true,
      pattern = tostring(Exppattern {id = ids}), skill_name = skill.name, cancelable = true,
      prompt = (action == "qiao_zhuanxing_slash" and "#qiao_zhuanxing-slash::" or "#qiao_zhuanxing-supply::") .. target.id,
    })
    if #selected == 1 and table.contains(ids, selected[1]) then
      event:setCostData(self, { choice = action, cards = selected })
      return true
    end
  end,
  on_use = function(self, event, target, player)
    local cost, room = event:getCostData(self), player.room
    if cost.choice == "qiao_zhuanxing_supply" then
      if D.place(room, player, target, cost.cards[1], "supply_shortage", skill.name) and not player.dead then
        player:drawCards(3, skill.name)
      end
    else
      local slash = legalSlash(player, target, cost.cards[1])
      if not slash then return end
      room:useCard { from = player, tos = {target}, card = slash, extraUse = true }
      if player.dead then return end
      local to = B.choose(player, room:getPresentPlayers(), skill.name, "#qiao_zhuanxing-damage", true)
      if to then room:damage { from = player, to = to, damage = 1, skillName = skill.name } end
    end
  end,
})
Fk:loadTranslationTable { qiao_zhuanxing_slash = "将一张牌当【杀】使用，再对一名角色造成1点伤害", qiao_zhuanxing_supply = "将一张黑色非锦囊牌置为【兵粮寸断】，然后摸三张牌",
  ["#qiao_zhuanxing-damage"] = "专行：选择一名角色造成1点伤害" }

return skill
