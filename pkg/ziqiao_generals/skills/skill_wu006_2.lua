-- WU006 大乔 · 流离
--
-- 当你成为其他角色使用【杀】的目标时，你可以弃置一张牌并将此【杀】转移
-- 给攻击范围内的另一名其他角色。
--
-- 转移目标只要求在大乔的攻击范围内，不要求在使用者的攻击范围内；排除
-- 【杀】的使用者本人。弃牌为发动消耗，取消选牌即不发动。目标变更通过
-- AimData:cancelCurrentTarget / addTarget 完成，是真实的目标转移。
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu006_2",
}
skill.ziqiaoImplemented = true

local W = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.wu_phases"
local CardTargetSelection = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.card_target_selection"

local function candidates(player, data, excludeIds)
  return table.filter(W.currentRoom(player):getPresentPlayers(), function(p)
    return p ~= player and p ~= data.from and not p:isRemoved()
      -- 转移目标不能是本次【杀】已指定的任何角色；这里不是追加目标。
      and not table.contains(data.use and data.use.tos or {}, p)
      -- 预判弃置该牌后的攻击范围（武器/坐骑）后再选目标，不先付费试探。
      and player:inMyAttackRange(p, nil, excludeIds)
      and not data.from:isProhibited(p, data.card)
  end)
end

local function discardableCards(player)
  return Discard.discardableCards(player, {include_equip = true, skill_name = skill.name})
end

--- 只有弃置后仍存在合法转移目标的牌才进入费用候选，取消不消耗。
local function eligibleCards(player, data)
  return table.filter(discardableCards(player), function(id)
    return #candidates(player, data, { id }) > 0
  end)
end

local SELECT = "#ziqiao__skill_wu006_2_select"

CardTargetSelection.add(skill, SELECT, {
  include_equip = true,
  expand_pile = Discard.discardSkillPile,
})

skill:addEffect(fk.TargetConfirming, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) then return false end
    if data.cancelled or data.card == nil or data.card.trueName ~= "slash" then return false end
    if data.from == nil or data.from == player then return false end
    return #eligibleCards(player, data) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local targetsByCard, targetIds = {}, {}
    for _, id in ipairs(discardableCards(player)) do
      local targets = candidates(player, data, { id })
      if #targets > 0 then
        targetsByCard[tostring(id)] = table.map(targets, Util.IdMapper)
        for _, to in ipairs(targets) do table.insertIfNeed(targetIds, to.id) end
      end
    end
    if next(targetsByCard) == nil then return false end
    local cardId, to = CardTargetSelection.ask(room, player, {
      skill_name = SELECT,
      prompt = "#ziqiao__skill_wu006_2-invoke",
      extra_data = { skillName = skill.name, targetsByCard = targetsByCard, targets = targetIds },
    })
    if cardId == nil then return false end
    if not table.contains(discardableCards(player), cardId)
      or not table.contains(candidates(player, data, { cardId }), to) then return false end
    event:setCostData(self, { card = cardId, to = to })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local cost = event:getCostData(self) or {}
    local cardId, to = cost.card, cost.to
    if cardId == nil or to == nil or to.dead or to:isRemoved() then return end
    if not table.contains(discardableCards(player), cardId) then return end
    if not table.contains(candidates(player, data, { cardId }), to) then return end
    player.room:throwCard({ cardId }, skill.name, player, player)
    if player.dead then return end
    if data:cancelCurrentTarget() then
      data:addTarget(to)
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wu006_2"] = "流离",
  ["#ziqiao__skill_wu006_2-invoke"] = "流离：弃置一张牌，将此【杀】转移给攻击范围内的另一名其他角色",
}

return skill
