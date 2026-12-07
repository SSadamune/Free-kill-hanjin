local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
-- HAN005 何进 · 谋诛
--
-- 规则基线：docs/rules/standard-generals.md 汉区 HAN005、docs/rules/general-principles.md、
-- docs/development/implementation/card-use-targets.md。出牌阶段限一次：令一名
-- 其他角色交给你一张手牌；交牌后若其手牌数小于你，其视为使用一张【杀】或
-- 【决斗】。此牌按其正常牌面目标条件选择目标，不设技能指定的目标例外。
-- 若该牌的目标与何进势力相同，使用者弃置一张牌。
--
-- 交牌是被令角色的效果，不是何进的发动消耗；何进不因此弃牌。交牌后即使
-- 其无法使用牌，也不返还牌或追加其他代价。
local skill = fk.CreateSkill {
  name = "qiao__skill_han005_1",
}
skill.qiaoImplemented = true

local H = require "packages.hegemony.util"
local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"

--- 其他存活角色；技能只要求一名其他角色，不把“交牌能否执行”当作
--- 发动者消耗或目标限制。
---@param player ServerPlayer | ClientPlayer
---@return ServerPlayer[]
local function eligibleTargets(player)
  local room = Fk:currentRoom()
  return table.filter(room:getPresentPlayers(), function(p)
    return p ~= player and p:isAlive() and not p:isRemoved()
  end)
end

skill:addEffect("active", {
  anim_type = "offensive",
  prompt = "#qiao__skill_han005_1-prompt",
  max_phase_use_time = 1,
  card_num = 0,
  target_num = 1,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and to_select ~= player
      and to_select:isAlive() and not to_select:isRemoved()
  end,
  can_use = function(self, player)
    return self:withinTimesLimit(player, Player.HistoryPhase)
      and #eligibleTargets(player) > 0
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local target = effect.tos and effect.tos[1]
    if player == nil or target == nil or player.dead
      or target.dead or target:isRemoved() then
      return
    end
    if target == player then return end

    -- 由被令角色选择交给哪一张手牌；这是其效果，不是何进的消耗。
    -- 目标没有手牌时交牌不能执行，但不否定已发动的技能：继续“然后”的
    -- 手牌比较与后续能执行的效果。
    if #target:getCardIds(Player.Hand) > 0 then
      local chosen = room:askToCards(target, {
        min_num = 1,
        max_num = 1,
        include_equip = false,
        skill_name = skill.name,
        prompt = "#qiao__skill_han005_1-give::" .. player.id,
        cancelable = false,
      })
      local give = chosen and chosen[1]
      if give ~= nil and table.contains(target:getCardIds(Player.Hand), give) then
        room:moveCardTo({ give }, Card.PlayerHand, player, fk.ReasonGive,
          skill.name, nil, false, target)
        if player.dead then return end
      end
    end

    -- 交牌之后再比较双方当前手牌数。
    if #target:getCardIds(Player.Hand) >= #player:getCardIds(Player.Hand) then
      return
    end

    -- 其视为使用【杀】或【决斗】；目标由其按正常牌面条件选择。
    local use = C.selectVirtualCard(room, target, {
      name = { "qiao__slash", "qiao__duel" },
      skill_name = skill.name,
      prompt = "#qiao__skill_han005_1-use",
      cancelable = false,
      extra_data = {
        skillName = skill.name,
        qiao_ai_virtual_attack = { discardForFactionOf = player.id },
      },
    })
    if use == nil then return end
    use.extra_data = use.extra_data or {}
    use.extra_data.qiao_mouzhu_source = player.id
    room:useCard(use)
  end,
})

local discard = {
  min_num = 1,
  max_num = 1,
  discard_mode = "effect",
  include_equip = true,
  skill_name = skill.name,
  prompt = "#qiao__skill_han005_1-discard",
  cancelable = false,
}

skill:addEffect(fk.CardUsing, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, player, data)
    if target ~= player or player.dead or player:isRemoved() then return false end
    local sourceId = (data.extra_data or {}).qiao_mouzhu_source
    local source = sourceId and player.room:getPlayerById(sourceId)
    return source ~= nil
      and table.find(data.tos, function(to) return H.compareKingdomWith(source, to) end) ~= nil
      and Discard.discardableCount(player, discard) > 0
  end,
  on_trigger = function(self, event, target, player, data)
    data.extra_data.qiao_mouzhu_source = nil
    player.room:askToDiscard(player, table.simpleClone(discard))
  end,
})

Fk:loadTranslationTable {
  ["qiao__skill_han005_1"] = "谋诛",
  [":qiao__skill_han005_1"] = "出牌阶段限一次，你可以令一名其他角色交给你一张手牌，然后若其手牌数小于你，其视为使用一张【杀】或【决斗】，若此牌目标与你势力相同，其弃置一张牌。",
  ["#qiao__skill_han005_1-prompt"] = "谋诛：令一名其他角色交给你一张手牌",
  ["#qiao__skill_han005_1-give"] = "谋诛：请交给 %dest 一张手牌",
  ["#qiao__skill_han005_1-use"] = "谋诛：视为使用一张【杀】或【决斗】",
  ["#qiao__skill_han005_1-discard"] = "谋诛：此牌目标与何进势力相同，请弃置一张牌",
}

return skill
