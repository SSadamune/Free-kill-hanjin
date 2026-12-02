local skill = fk.CreateSkill { name = "qiao__skill_wu122_1" }
skill.qiaoImplemented = true
local B = require "packages.qiao.pkg.qiao_buchen.util"
local D = require "packages.qiao.pkg.qiao_buchen.delayed"
local function legal(player, target, id)
  local card = Fk:getCardById(id)
  return card.color == Card.Black and card.type ~= Card.TypeTrick and D.canPlace(target, "supply_shortage")
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, player, data)
    return data.phase == Player.Start and player:hasSkill(skill.name) and B.same(target, player) and not player:isNude()
  end,
  on_cost = function(self, event, target, player)
    local room = player.room
    local cards = player:getCardIds("he")
    local slash = Fk:cloneCard("qiao__slash")
    local canSlash = target ~= player and not player:isProhibited(target, slash) and not player:prohibitUse(slash)
    local choices = {}
    if canSlash then table.insert(choices, "qiao_zhuanxing_slash") end
    local black = table.filter(cards, function(id) return legal(player, target, id) end)
    if #black > 0 then table.insert(choices, "qiao_zhuanxing_supply") end
    local action = require("packages.qiao.pkg.qiao_mode.rules.trigger_selection").askOption(room, player, {
      choices = choices, skill_name = skill.name, buttons = true,
    })
    if not action then return false end
    local ids = action == "qiao_zhuanxing_slash" and cards or black
    local selected = room:askToCards(player, {
      min_num = 1, max_num = 1, include_equip = true,
      pattern = tostring(Exppattern {id = ids}), skill_name = skill.name, cancelable = true,
      prompt = (action == "qiao_zhuanxing_slash" and "#qiao_zhuanxing-slash::" or "#qiao_zhuanxing-supply::") .. target.id,
    })
    if #selected == 1 then event:setCostData(self, { choice = action, cards = selected }); return true end
  end,
  on_use = function(self, event, target, player)
    local cost, room = event:getCostData(self), player.room
    if cost.choice == "qiao_zhuanxing_supply" then
      if D.place(room, player, target, cost.cards[1], "supply_shortage", skill.name) and not player.dead then
        player:drawCards(3, skill.name)
      end
    else
      local use = room:useVirtualCard("qiao__slash", cost.cards, player, target, skill.name, true)
      if not use or player.dead then return end
      local to = B.choose(player, room:getPresentPlayers(), skill.name, "#qiao_zhuanxing-damage", true)
      if to then room:damage { from = player, to = to, damage = 1, skillName = skill.name } end
    end
  end,
})
Fk:loadTranslationTable { qiao_zhuanxing_slash = "将一张牌当【杀】使用，再对一名角色造成1点伤害", qiao_zhuanxing_supply = "将一张黑色非锦囊牌置为【兵粮寸断】，然后摸三张牌",
  ["#qiao_zhuanxing-damage"] = "专行：选择一名角色造成1点伤害" }

return skill
