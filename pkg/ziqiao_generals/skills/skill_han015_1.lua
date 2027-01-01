-- HAN015 卢植 · 用良
--
-- 出牌阶段限一次：弃置自己一张牌，视为仅对一名其他角色使用【敕令】。
-- 无目标的限制，卢植仍须能使用【敕令】。
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han015_1",
}
skill.ziqiaoImplemented = true

local IMPERIAL = "ziqiao__imperial_order"

--- 可支付成本的牌；客户端也可只读自己的牌区。
---@param player ServerPlayer | ClientPlayer
---@return integer[]
local function discardableCards(player)
  return Discard.discardableCards(player, {include_equip = true, skill_name = skill.name})
end

--- 同一请求中只选一名在场的其他角色。
---@param player ServerPlayer | ClientPlayer
---@return Player[]
local function legalTargets(player)
  local room = Fk:currentRoom()
  local card = Fk:cloneCard(IMPERIAL)
  if room == nil or card == nil then return {} end
  card.skillName = skill.name
  if player:prohibitUse(card) then return {} end
  return table.filter(room:getPresentPlayers(), function(p)
    return p ~= player
  end)
end

skill:addEffect("active", {
  anim_type = "offensive",
  prompt = "#ziqiao__skill_han015_1-prompt",
  target_num = 1,
  card_num = 1,
  include_equip = true,
  expand_pile = Discard.discardSkillPile,
  card_filter = function(self, player, id, selected)
    return #selected == 0 and table.contains(discardableCards(player), id)
  end,
  max_phase_use_time = 1,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and table.contains(legalTargets(player), to_select)
  end,
  can_use = function(self, player)
    return self:withinTimesLimit(player, Player.HistoryPhase)
      and #discardableCards(player) > 0 and #legalTargets(player) > 0
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local target = effect.tos and effect.tos[1]
    if player == nil or target == nil or player.dead or target.dead or target:isRemoved() then return end
    if not table.contains(legalTargets(player), target) then return end
    local cards = effect.cards or {}
    if #cards ~= 1 or not table.contains(discardableCards(player), cards[1]) then return end
    room:throwCard(cards, skill.name, player, player)
    if target.dead or target:isRemoved() or player.dead then return end
    if not table.contains(legalTargets(player), target) then return end
    C.useVirtualCard(room, player, IMPERIAL, nil, { target }, skill.name, false, nil,
      C.explicit({ other_roles = true, ignore_target_prohibitions = true }, {
        fixed_targets = { target },
      }))
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_han015_1"] = "用良",
  [":ziqiao__skill_han015_1"] = "出牌阶段限一次，你可以弃置一张牌并视为仅对一名其他角色使用【敕令】（无视目标条件限制）。",
  ["#ziqiao__skill_han015_1-prompt"] = "用良：弃置一张牌，视为对一名其他角色使用【敕令】",
}

return skill
