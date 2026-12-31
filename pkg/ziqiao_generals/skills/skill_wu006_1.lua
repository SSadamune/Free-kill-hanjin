-- WU006 大乔 · 国色
--
-- 出牌阶段各限一次，你可以：
--   1. 将一张方片牌当【乐不思蜀】使用；
--   2. 弃置一张方片牌和场上一张延时锦囊牌。
-- 然后摸一张牌。
--
-- 两分支在界面先选分支，再按分支过滤候选牌/目标：使用分支不要求牌可弃置，
-- 但目标须符合【乐不思蜀】原目标条件；弃置分支要求方片与目标判定区牌都能
-- 被弃置。两项费用在确认后一次性批量移动，避免两次移动之间状态变化只付
-- 半边。
local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.card_materials"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu006_1",
}
skill.ziqiaoImplemented = true

local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"

local USE_MARK = "ziqiao__skill_wu006_1_use-phase"
local DISCARD_MARK = "ziqiao__skill_wu006_1_discard-phase"
local OPT_USE = "ziqiao__skill_wu006_1-use"
local OPT_DISCARD = "ziqiao__skill_wu006_1-discard"

local function diamonds(player)
  return table.filter(Materials.withEquip(player), function(id)
    return Fk:getCardById(id).suit == Card.Diamond
  end)
end

local function discardableDiamonds(player)
  return Discard.discardableCards(player, {include_equip = true, pattern = ".|.|diamond", skill_name = skill.name})
end

local function discardableDelayed(owner, player)
  return table.filter(owner:getCardIds(Player.Judge), function(id)
    return not player:prohibitDiscard(id)
  end)
end

local function discardTargets(room, player)
  return table.filter(room:getPresentPlayers(), function(p)
    return not p:isRemoved() and #discardableDelayed(p, player) > 0
  end)
end

local function useTargets(player, id)
  local card = Fk:cloneCard("ziqiao__indulgence")
  card.skillName = skill.name
  card:addSubcard(id)
  if not player:canUse(card) then return {} end
  local cardSkill = card:getSkill(player)
  return table.filter(Fk:currentRoom():getPresentPlayers(), function(p)
    return p ~= player and not p:isRemoved()
      and not player:isProhibited(p, card)
      and cardSkill:targetFilter(player, p, {}, { id }, card, {})
  end)
end

local function branchAvailable(player, branch)
  local mark = branch == OPT_USE and USE_MARK or DISCARD_MARK
  return player:getMark(mark) == 0
end

local function choicesFor(player)
  local choices = {}
  if branchAvailable(player, OPT_USE) and table.find(diamonds(player), function(id)
    return #useTargets(player, id) > 0
  end) then
    table.insert(choices, OPT_USE)
  end
  if branchAvailable(player, OPT_DISCARD) and #discardableDiamonds(player) > 0
    and #discardTargets(Fk:currentRoom(), player) > 0 then
    table.insert(choices, OPT_DISCARD)
  end
  return choices
end

skill:addEffect("active", {
  anim_type = "control",
  prompt = "#ziqiao__skill_wu006_1-prompt",
  interaction = function(self, player)
    return UI.ComboBox { choices = choicesFor(player), all_choices = { OPT_USE, OPT_DISCARD } }
  end,
  handly_pile = true,
  min_card_num = 1,
  max_card_num = 1,
  target_num = 1,
  include_equip = true,
  expand_pile = Discard.discardSkillPile,
  card_filter = function(self, player, to_select, selected)
    if #selected >= 1 then return false end
    local branch = self.interaction and self.interaction.data
    if branch == nil or not branchAvailable(player, branch) then return false end
    if branch == OPT_DISCARD then
      return table.contains(discardableDiamonds(player), to_select)
    end
    return branch == OPT_USE and table.contains(diamonds(player), to_select)
      and #useTargets(player, to_select) > 0
  end,
  target_filter = function(self, player, to_select, selected, cards)
    if #selected > 0 or #cards ~= 1 then return false end
    local branch = self.interaction and self.interaction.data
    if branch ~= nil and not branchAvailable(player, branch) then return false end
    if branch == OPT_USE then
      return table.contains(useTargets(player, cards[1]), to_select)
    elseif branch == OPT_DISCARD then
      return #discardableDelayed(to_select, player) > 0
    end
    return false
  end,
  can_use = function(self, player)
    return player.phase == Player.Play and #choicesFor(player) > 0
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local branch = effect.interaction_data
    local cardId = effect.cards and effect.cards[1]
    local target = effect.tos and effect.tos[1]
    if player == nil or player.dead or branch == nil or cardId == nil then return end
    if not branchAvailable(player, branch) then return end

    if branch == OPT_USE then
      if not table.contains(diamonds(player), cardId) then return end
      if not table.contains(useTargets(player, cardId), target) then return end
      local use = C.useVirtualCard(room, player, "ziqiao__indulgence", { cardId }, { target }, skill.name)
      if use == nil then return end
      room:addPlayerMark(player, USE_MARK, 1)
      if player:isAlive() and not player:isRemoved() then player:drawCards(1, skill.name) end
      return
    end

    if branch ~= OPT_DISCARD then return end
    if target == nil or target.dead or target:isRemoved() then return end
    if not branchAvailable(player, OPT_DISCARD) then return end
    if not table.contains(discardableDiamonds(player), cardId) then return end
    local judgeCards = discardableDelayed(target, player)
    if #judgeCards == 0 then return end
    local trickId
    if #judgeCards == 1 then
      trickId = judgeCards[1]
    else
      local picked = room:askToChooseCards(player, {
        target = target,
        flag = { card_data = { { "$Judge", judgeCards } } },
        min = 1,
        max = 1,
        skill_name = skill.name,
        prompt = "#ziqiao__skill_wu006_1-judge_card",
        cancelable = true,
      })
      trickId = picked and picked[1]
    end
    if trickId == nil or not table.contains(discardableDelayed(target, player), trickId) then return end
    if not table.contains(discardableDiamonds(player), cardId) then return end

    -- 两份费用同一次 moveCards 调用（varargs）批量移动；中间不重判。
    if not Discard.discardSelfAndOther(player, cardId, target, trickId,
      {include_equip = true, pattern = ".|.|diamond", skill_name = skill.name}, Player.Judge) then return end
    room:addPlayerMark(player, DISCARD_MARK, 1)
    if player:isAlive() and not player:isRemoved() then player:drawCards(1, skill.name) end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wu006_1"] = "国色",
  ["#ziqiao__skill_wu006_1-prompt"] = "国色：选择一项并选择一张方片牌",
  ["#ziqiao__skill_wu006_1-use_target"] = "国色：选择【乐不思蜀】的目标",
  ["#ziqiao__skill_wu006_1-discard_target"] = "国色：选择一名判定区有可弃置牌的角色",
  ["#ziqiao__skill_wu006_1-judge_card"] = "国色：选择一张延时锦囊牌弃置",
  [OPT_USE] = "将一张方片牌当【乐不思蜀】使用",
  [OPT_DISCARD] = "弃置一张方片牌和场上一张延时锦囊牌",
}

return skill
