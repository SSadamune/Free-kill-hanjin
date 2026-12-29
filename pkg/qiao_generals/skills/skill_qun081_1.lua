-- QUN081 徐荣 · 剽戮
--
-- 使用伤害牌指定目标后，选择其中一名目标，弃置自己或该目标一张坐骑/宝物，
-- 然后只令此牌对该目标伤害+1。加伤绑定本次 UseCardData 与所选目标，
-- 不改整张牌的全目标伤害。
local J = require "packages.qiao.pkg.qiao_generals.util.jin_adaptation"
local CardTargetSelection = require "packages.qiao.pkg.qiao_generals.util.card_target_selection"

local skill = fk.CreateSkill {
  name = "qiao__skill_qun081_1",
}
skill.qiaoImplemented = true

local USED = "qiao_qun081_1_used"
local TARGET = "qiao_qun081_1_target"
local SELECT = "#qiao__skill_qun081_1_select"

-- 只检查徐荣可见或确知仍在目标手中的牌，未知牌不进入请求。
local function eligibleEquipments(viewer, owner)
  local known = viewer.card_tracker and viewer.card_tracker:getPlayerKnownCards(owner, Player.Hand).known_cards or {}
  return table.filter(owner:getCardIds("he"), function(id)
    if viewer ~= owner and not viewer:cardVisible(id, nil, true) and not table.contains(known, id) then
      return false
    end
    local card = Fk:getCardById(id)
    if card == nil or (owner == viewer and viewer:prohibitDiscard(id)) then return false end
    return card.sub_type == Card.SubtypeOffensiveRide
      or card.sub_type == Card.SubtypeDefensiveRide
      or card.sub_type == Card.SubtypeTreasure
  end)
end

local function canChooseTarget(player, to, selfHas)
  return to ~= nil and to:isAlive() and not to:isRemoved() and (selfHas or #eligibleEquipments(player, to) > 0)
end

skill.qiaoTargetPreview = function(player, to, card)
  return J.isDamageCard(card) and canChooseTarget(player, to, #eligibleEquipments(player, player) > 0)
end

---@param player ServerPlayer
---@param use UseCardData
---@return ServerPlayer[]
local function eligibleTargets(player, use)
  local selfHas = #eligibleEquipments(player, player) > 0
  return table.filter(use.tos or {}, function(to)
    return canChooseTarget(player, to, selfHas)
  end)
end

CardTargetSelection.add(skill, SELECT, {
  expand_pile = function(self) return self._extra_data and self._extra_data.otherEquips or {} end,
})

skill:addEffect(fk.TargetSpecified, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and not player.dead and player:hasSkill(skill.name)
      and data ~= nil and data.use ~= nil and not data.use[USED]
      and J.isDamageCard(data.card) and #eligibleTargets(player, data.use) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local use = data.use
    use[USED] = true
    local targets = eligibleTargets(player, use)
    if #targets == 0 then return false end
    local targetIds = table.map(targets, Util.IdMapper)
    local targetsByCard, otherEquips = {}, {}
    for _, id in ipairs(eligibleEquipments(player, player)) do
      targetsByCard[tostring(id)] = targetIds
    end
    for _, to in ipairs(targets) do
      if to ~= player then
        for _, id in ipairs(eligibleEquipments(player, to)) do
          targetsByCard[tostring(id)] = { to.id }
          table.insert(otherEquips, id)
        end
      end
    end
    local id, to = CardTargetSelection.ask(room, player, {
      skill_name = SELECT,
      prompt = "#qiao__skill_qun081_1-invoke",
      extra_data = {
        skillName = skill.name, targets = targetIds,
        targetsByCard = targetsByCard, otherEquips = otherEquips,
      },
    })
    if id == nil then return false end
    if not table.contains(eligibleTargets(player, use), to) then return false end
    local owner = room:getCardOwner(id)
    if (owner ~= player and owner ~= to) or not table.contains(eligibleEquipments(player, owner), id) then
      return false
    end
    event:setCostData(self, { to = to, owner = owner, card = id })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local to, owner, id = cost.to, cost.owner, cost.card
    if to == nil or owner == nil or id == nil or player.dead then return end
    if not table.contains(eligibleEquipments(player, owner), id) then return end
    room:throwCard({ id }, skill.name, owner, player)
    data.use[TARGET] = to
  end,
})

-- 引擎会把 CardEffect.additionalDamage 同样加给反胜的【决斗】。
-- 在伤害修正前按当前效果及受伤人核对，每次直接命中均适用。
skill:addEffect(fk.PreDamage, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    if target ~= player or not data.card then return false end
    local logic = player.room.logic
    if not logic:damageByCardEffect(true) then return false end
    local effect = logic:getCurrentEvent():findParent(GameEvent.CardEffect).data
    return effect.to == data.to and effect.use and effect.use[TARGET] == data.to
  end,
  on_refresh = function(self, event, target, player, data)
    data:changeDamage(1)
  end,
})

Fk:loadTranslationTable {
  ["qiao__skill_qun081_1"] = "剽戮",
  [":qiao__skill_qun081_1"] = "当你使用伤害牌指定目标后，你可以选择一个目标并弃置你或其一张坐骑或宝物牌，然后令此牌对其伤害+1。",
  ["#qiao__skill_qun081_1-invoke"] = "剽戮：选择此牌的一名目标，并选择你或其一张坐骑或宝物弃置",
}

return skill
