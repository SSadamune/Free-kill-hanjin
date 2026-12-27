-- HAN005 何进 · 谋诛
--
-- 规则依据：docs/rules/generals/han005-hejin.md。
-- 令对方交牌是消耗。明置前由对方选定手牌，明置后执行交牌。
local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local skill = fk.CreateSkill {
  name = "qiao__skill_han005_1",
}
skill.qiaoImplemented = true

local H = require "packages.hegemony.util"
local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"

local function canGive(player, target)
  return target and target ~= player and target:isAlive() and not target:isRemoved()
    and not target:isKongcheng()
end

skill:addEffect("active", {
  anim_type = "offensive",
  prompt = "#qiao__skill_han005_1-prompt",
  max_phase_use_time = 1,
  card_num = 0,
  target_num = 1,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and canGive(player, to_select)
  end,
  can_use = function(self, player)
    return self:withinTimesLimit(player, Player.HistoryPhase)
      and table.find(Fk:currentRoom():getPresentPlayers(), function(p)
        return canGive(player, p)
      end) ~= nil
  end,
  on_cost = function(self, player, use)
    local target = use.tos[1]
    if not canGive(player, target) then return end
    local chosen = player.room:askToCards(target, {
      min_num = 1,
      max_num = 1,
      include_equip = false,
      skill_name = skill.name,
      prompt = "#qiao__skill_han005_1-give::" .. player.id,
      cancelable = false,
    })
    -- 记录对方选定的牌，不将其作为何进的技能牌提交。
    return { gift = chosen[1] }
  end,
  on_use = function(self, room, effect)
    local player, target = effect.from, effect.tos[1]
    local gift = effect.cost_data and effect.cost_data.gift
    if player.dead or not canGive(player, target) or not gift
      or not table.contains(target:getCardIds(Player.Hand), gift) then return end
    room:moveCardTo({ gift }, Card.PlayerHand, player, fk.ReasonGive, skill.name, nil, false, target)
    if player.dead or target.dead or target:isRemoved() then return end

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
