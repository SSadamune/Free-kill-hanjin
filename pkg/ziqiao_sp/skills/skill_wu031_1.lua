-- WU031 朱然 · 胆守
-- 出牌阶段，你可以指定你攻击范围内的一名角色并弃置X张牌（X为你本回合失去牌次数，包含本次在内），
-- 若X为：1，你弃置其一张牌；2，其交给你一张牌；3，你对其造成1点伤害；4或以上，你与其各摸两张牌。
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu031_1",
}
skill.ziqiaoImplemented = true

local function costCount(player)
  return (player:getMark(SP.LOST_COUNT_MARK) or 0) + 1
end

local function paymentFor(n)
  return {
    skill_name = skill.name,
    discard_mode = "cost",
    include_equip = true,
    min_num = n,
    max_num = n,
  }
end

local function inRangeTarget(player, to)
  return to ~= nil and to ~= player
    and to:isAlive() and not to:isRemoved()
    and player:inMyAttackRange(to)
end

skill:addEffect("active", {
  anim_type = "control",
  prompt = function(self, player)
    local x = costCount(player)
    if x == 1 then return "#ziqiao__skill_wu031_1-p1" end
    if x == 2 then return "#ziqiao__skill_wu031_1-p2" end
    if x == 3 then return "#ziqiao__skill_wu031_1-p3" end
    return "#ziqiao__skill_wu031_1-p4:::" .. x
  end,
  min_card_num = function(self, player) return costCount(player) end,
  max_card_num = function(self, player) return costCount(player) end,
  target_num = 1,
  include_equip = true,
  expand_pile = SharedDiscard.discardSkillPile,
  card_filter = function(self, player, to_select, selected)
    return SharedDiscard.canSelect(player, to_select, selected, paymentFor(costCount(player)))
  end,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and inRangeTarget(player, to_select)
  end,
  can_use = function(self, player)
    local room = Fk:currentRoom()
    if room == nil then return false end
    local x = costCount(player)
    if not SharedDiscard.check(player, paymentFor(x)).executable then return false end
    return table.find(room:getPresentPlayers(), function(other)
      return inRangeTarget(player, other)
    end) ~= nil
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local target = effect.tos and effect.tos[1]
    local cards = effect.cards or {}
    if not SP.present(player) or not SP.present(target) or not inRangeTarget(player, target) then return end
    local x = costCount(player)
    if #cards ~= x or not SharedDiscard.payDiscardCost(player, cards, paymentFor(x)) then return end
    if x == 1 then
      if SP.present(player) and SP.present(target) and not target:isNude() then
        local id = room:askToChooseCard(player, {
          target = target,
          flag = "he",
          skill_name = skill.name,
          prompt = "#ziqiao__skill_wu031_1-discard::" .. target.id,
        })
        if id ~= nil and table.contains(target:getCardIds("he"), id) then
          room:throwCard({ id }, skill.name, target, player)
        end
      end
    elseif x == 2 then
      if SP.present(player) and SP.present(target) and not target:isNude() then
        local give = room:askToCards(target, {
          min_num = 1,
          max_num = 1,
          include_equip = true,
          skill_name = skill.name,
          cancelable = false,
          prompt = "#ziqiao__skill_wu031_1-give:" .. player.id,
        })
        if #give > 0 then
          room:obtainCard(player, give, false, fk.ReasonGive, target, skill.name)
        end
      end
    elseif x == 3 then
      if SP.present(target) then
        room:damage {
          from = player,
          to = target,
          damage = 1,
          skillName = skill.name,
        }
      end
    else
      if SP.present(player) then player:drawCards(2, skill.name) end
      if SP.present(target) then target:drawCards(2, skill.name) end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu031_1-p1"] = "胆守：弃置 1 张牌，弃置攻击范围内一名角色的一张牌",
  ["#ziqiao__skill_wu031_1-p2"] = "胆守：弃置 2 张牌，令攻击范围内一名角色交给你一张牌",
  ["#ziqiao__skill_wu031_1-p3"] = "胆守：弃置 3 张牌，对攻击范围内一名角色造成1点伤害",
  ["#ziqiao__skill_wu031_1-p4"] = "胆守：弃置 %arg 张牌，与攻击范围内一名角色各摸两张牌",
  ["#ziqiao__skill_wu031_1-discard"] = "胆守：弃置 %dest 的一张牌",
  ["#ziqiao__skill_wu031_1-give"] = "胆守：选择一张牌交给 %src",
}

return skill
