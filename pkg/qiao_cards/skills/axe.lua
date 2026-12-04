local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
-- 贯石斧：使用【杀】被目标角色使用【闪】抵消后，可以弃置两张牌并令此【杀】
-- 依然生效。消耗与后续效果都以服务端真实状态复核：只有两张当前仍可由发动者支付、
-- 且本次实际完成“弃置→弃牌堆”的牌，才令【杀】继续生效；仅选中、被其他效果取消
-- 或被替换成非本人牌的选择都不能令【杀】继续生效。
local skill = fk.CreateSkill {
  name = "qiao__axe_skill",
  attached_equip = "qiao__axe",
}

local payment = {include_equip = true, skill_name = skill.name}

local function discardCandidates(player)
  local equipped = player:getEquipments(Card.SubtypeWeapon)
  return table.filter(Discard.discardableCards(player, payment), function(id)
    return not (table.contains(equipped, id) and (player:getVirtualEquip(id) or Fk:getCardById(id)).name == skill.attached_equip)
  end)
end

skill:addEffect(fk.CardEffectCancelledOut, {
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and data.from == player
      and data.card.trueName == "slash" and not data.to.dead
      and #discardCandidates(player) > 1
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local cards = room:askToDiscard(player, {
      min_num = 2,
      max_num = 2,
      include_equip = true,
      skill_name = skill.name,
      cancelable = true,
      pattern = tostring(Exppattern { id = discardCandidates(player) }),
      prompt = "#axe-invoke::" .. data.to.id,
      skip = true,
    })
    local permitted = discardCandidates(player)
    if #cards == 2 and cards[1] ~= cards[2] and table.every(cards, function(id) return table.contains(permitted, id) end) then
      event:setCostData(self, { cards = cards })
      return true
    end
  end,
  on_use = function(self, event, target, player, data)
    local cost = event:getCostData(self)
    local cards = cost and cost.cards
    if not cards or #cards ~= 2 then return end
    local permitted = discardCandidates(player)
    if not table.every(cards, function(id) return table.contains(permitted, id) end) then return end
    if Discard.discardForCost(player, cards, payment) ~= 2 then return end
    data.isCancellOut = false
    data.disresponsive = true
  end,
})

Fk:loadTranslationTable {
  ["qiao__axe_skill"] = "贯石斧",
}

return skill
