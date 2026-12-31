local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
-- 定澜夜明珠：出牌阶段限一次，弃置 1 至当前体力上限张自己的合法手牌或装备，
-- 然后按实际弃置张数摸牌。此牌本身不能用于该次弃置；与武将的制衡各自计次。
local skill = fk.CreateSkill {
  name = "ziqiao__luminous_pearl_skill",
  attached_equip = "ziqiao__luminous_pearl",
}

local payment = {include_equip = true, skill_name = skill.name}

local function isEquippedPearl(player, id)
  if not table.contains(player:getCardIds(Player.Equip), id) then return false end
  return (player:getVirtualEquip(id) or Fk:getCardById(id)).name == skill.attached_equip
end

skill:addEffect("active", {
  anim_type = "drawcard",
  prompt = function(self, player)
    return "#ziqiao__luminous_pearl-discard:::" .. player.maxHp
  end,
  max_phase_use_time = 1,
  can_use = function(self, player)
    return player:usedSkillTimes(skill.name, Player.HistoryPhase) == 0
  end,
  target_num = 0,
  min_card_num = 1,
  max_card_num = function(self, player) return player.maxHp end,
  include_equip = true,
  expand_pile = Discard.discardSkillPile,
  card_filter = function(self, player, to_select, selected)
    if #selected >= player.maxHp then return false end
    if isEquippedPearl(player, to_select) then return false end
    return table.contains(Discard.discardableCards(player, payment), to_select)
  end,
  on_use = function(self, room, effect)
    local from = effect.from
    local cards = effect.cards or {}
    if from == nil or from.dead or #cards == 0 or #cards > from.maxHp
      or table.find(cards, function(id) return isEquippedPearl(from, id) end) then return end
    local moved = Discard.discardForCost(from, cards, payment)
    if moved > 0 and not from.dead then from:drawCards(moved, skill.name) end
  end,
})

Fk:loadTranslationTable {
  [skill.name] = "定澜夜明珠",
  ["#ziqiao__luminous_pearl-discard"] = "定澜夜明珠：弃置至多 %arg 张其他牌，然后摸等量的牌",
  [":ziqiao__luminous_pearl_skill"] = "出牌阶段限一次，你可以弃置1至X张自己的手牌或装备"
    .. "（X为你的体力上限，此牌本身不能用于该次弃置），然后摸等量的牌。",
}

return skill
