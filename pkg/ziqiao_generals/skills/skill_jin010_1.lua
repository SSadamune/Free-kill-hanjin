-- JIN010 张春华 · 伤逝
--
-- 任一角色结束阶段，张春华选择：1. 若其手牌数大于张春华，将任意张张春华自己
-- 的手牌当一张冰【杀】对其使用；2. 摸牌至张春华已损失的体力值。目标由效果
-- 明确指定，使用显式目标策略，不叠加默认攻击距离。两项均不可执行时不发动。
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin010_1",
}
skill.ziqiaoImplemented = true

local ICE = "ziqiao__ice__slash"
local SLASH = "#ziqiao__skill_jin010_1-slash"
local DRAW = "#ziqiao__skill_jin010_1-draw"

local function lostHp(player)
  return math.max(0, player.maxHp - player.hp)
end

local function canUseIceSlash(player, target, cards)
  if target.dead or target:isRemoved() then return false end
  local card = Fk:cloneCard(ICE)
  card.skillName = skill.name
  card:addSubcards(cards)
  return not player:prohibitUse(card) and not player:isProhibited(target, card)
end

local function canSlash(player, target)
  if target.dead or target:isRemoved() then return false end
  if target:getHandcardNum() <= player:getHandcardNum() then return false end
  -- “辎”等只参与转化，不计入双方的手牌数。
  local materials = player:getHandlyIds()
  for _, id in ipairs(materials) do
    if canUseIceSlash(player, target, { id }) then return true end
  end
  -- 两张材料会改变冰杀的花色，单张均不可用时仍可能有合法组合。
  -- 当前牌面与材料限制下，再增加材料不会产生新的花色或解除对子集中的禁用。
  for i, id in ipairs(materials) do
    for j = i + 1, #materials do
      if canUseIceSlash(player, target, { id, materials[j] }) then return true end
    end
  end
  return false
end

local function validMaterials(player, cards)
  if cards == nil or #cards == 0 then return false end
  local materials = player:getHandlyIds()
  local seen = {}
  for _, id in ipairs(cards) do
    if seen[id] or not table.contains(materials, id) then return false end
    seen[id] = true
  end
  return true
end

skill:addEffect(fk.EventPhaseStart, {
  global = true,
  can_trigger = function(self, event, target, player, data)
    return target ~= nil and not target.dead and not player.dead
      and target.phase == Player.Finish
      and player:hasSkill(skill.name)
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local choices = {}
    if canSlash(player, target) then table.insert(choices, SLASH) end
    -- 补至可执行，即使无需摸牌。
    table.insert(choices, DRAW)
    local choice = Selection.askOption(room, player, {
      choices = choices,
      all_choices = { SLASH, DRAW },
      cancelable = true,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin010_1-choice::" .. target.id,
    })
    if choice == DRAW then
      event:setCostData(self, { choice = DRAW })
      return true
    end
    if choice ~= SLASH or not canSlash(player, target) then return false end

    local materials = player:getHandlyIds()
    local cards = room:askToCards(player, {
      min_num = 1,
      max_num = #materials,
      expand_pile = player:getHandlyIds(false),
      pattern = Selection.cardPattern(materials),
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin010_1-cards:" .. target.id,
      cancelable = true,
    })
    if not validMaterials(player, cards) or not canUseIceSlash(player, target, cards) then
      return false
    end
    event:setCostData(self, { choice = SLASH, cards = cards })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local cost = event:getCostData(self)
    if cost.choice == DRAW then
      local need = lostHp(player) - #player:getCardIds("h")
      if need > 0 then player:drawCards(need, skill.name) end
    elseif target:getHandcardNum() > player:getHandcardNum() and validMaterials(player, cost.cards)
      and canUseIceSlash(player, target, cost.cards) then
      C.useVirtualCard(player.room, player, ICE, cost.cards, { target }, skill.name, nil,
        nil, C.explicit({}, { names = { ICE }, min_targets = 1, max_targets = 1 }))
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_jin010_1"] = "伤逝",
  ["#ziqiao__skill_jin010_1-choice"] = "伤逝：在 %dest 的结束阶段，你可以选择一项",
  ["#ziqiao__skill_jin010_1-slash"] = "将任意张手牌当冰【杀】对其使用",
  ["#ziqiao__skill_jin010_1-draw"] = "摸牌至已损失的体力值",
  ["#ziqiao__skill_jin010_1-cards"] = "伤逝：选择合成冰【杀】的手牌",
}

return skill
