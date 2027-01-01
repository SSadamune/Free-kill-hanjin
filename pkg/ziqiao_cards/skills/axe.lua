local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
-- 贯石斧：使用【杀】被目标角色使用【闪】抵消后，可以弃置两张牌并令此【杀】
-- 依然生效。复核两张牌均可支付且以此法弃置。改移去向仍计入，取消移动不计入。
local skill = fk.CreateSkill {
  name = "ziqiao__axe_skill",
  attached_equip = "ziqiao__axe",
}

local function paymentFor(player)
  local equipped = player:getEquipments(Card.SubtypeWeapon)
  local excluded = table.filter(equipped, function(id)
    return (player:getVirtualEquip(id) or Fk:getCardById(id)).name == skill.attached_equip
  end)
  return {min_num = 2, max_num = 2, discard_mode = "cost", include_equip = true,
    exclude_ids = excluded, skill_name = skill.name}
end

skill:addEffect(fk.CardEffectCancelledOut, {
  can_trigger = function(self, event, target, player, data)
    return (self.ziqiao_borrowed or player:hasSkill(skill.name)) and data.from == player
      and data.card.trueName == "slash" and not data.to.dead
      and Discard.check(player, paymentFor(player)).executable
  end,
  on_cost = function(self, event, target, player, data)
    local payment = paymentFor(player)
    payment.cancelable = true
    payment.prompt = "#axe-invoke::" .. data.to.id
    payment.skip = true
    local cards = player.room:askToDiscard(player, payment)
    if Discard.canPay(player, cards, payment) then
      event:setCostData(self, { cards = cards })
      return true
    end
  end,
  on_use = function(self, event, target, player, data)
    local cost = event:getCostData(self)
    local cards = cost and cost.cards
    if not cards or Discard.discardForCost(player, cards, paymentFor(player)) ~= 2 then return end
    data.isCancellOut = false
    data.disresponsive = true
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__axe_skill"] = "贯石斧",
}

return skill
