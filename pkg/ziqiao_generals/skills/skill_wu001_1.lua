local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
-- WU001 孙权 · 制衡
--
-- 规则基线：docs/rules/standard-generals.md 吴区 WU001。
-- 出牌阶段限一次：弃置至多 X 张牌（X 为体力上限），摸等量的牌；若因此
-- 弃置了所有手牌，多摸一张。牌可来自手牌或装备区；弃置全部手牌指发动前
-- 的手牌均被本次弃置，发动前没有手牌时不视为“弃置了所有手牌”。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu001_1",
}
skill.ziqiaoImplemented = true

local payment = {include_equip = true, skill_name = skill.name}

skill:addEffect("active", {
  anim_type = "drawcard",
  prompt = function(self, player)
    return "#ziqiao__skill_wu001_1-prompt:::" .. player.maxHp
  end,
  max_phase_use_time = 1,
  target_num = 0,
  min_card_num = 1,
  max_card_num = function(self, player)
    return player.maxHp
  end,
  include_equip = true,
  expand_pile = Discard.discardSkillPile,
  card_filter = function(self, player, to_select, selected)
    if #selected >= player.maxHp then return false end
    return table.contains(Discard.discardableCards(player, payment), to_select)
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local cards = effect.cards or {}
    if player == nil or player.dead or #cards == 0 or #cards > player.maxHp then return end
    -- 弃光奖励只核对发动前的手牌。改移的牌计入，被防止移动的牌不计入。
    local hand = table.simpleClone(player:getCardIds(Player.Hand))
    local count, discarded = Discard.discardForCost(player, cards, payment)
    if count == 0 or player.dead then return end
    local allHand = #hand > 0 and table.every(hand, function(id) return discarded[id] end)
    player:drawCards(count + (allHand and 1 or 0), skill.name)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu001_1-prompt"] = "制衡：弃置至多 %arg 张牌，然后摸等量的牌",
}

return skill
