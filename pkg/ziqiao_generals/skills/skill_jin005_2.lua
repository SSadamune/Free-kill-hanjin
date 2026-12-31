-- JIN005 羊祜 · 顺流
--
-- 规则基线：docs/rules/generals/jin005-yanghu.md（含 2026-11-15 用户裁定）。
-- 副将技；体力贡献 -1 已由 data/standard.lua 的 deputyHpAdjust 提供，本技能
-- 不另发标记。造成属性伤害后，先弃受伤角色一张，再弃所有当时横置角色各一张：
-- 受伤者通常已在 ChangeHp 的连环重置中解除横置，但若仍横置，后一部分仍会再次
-- 纳入，不做全局去重。读取当前横置状态，不使用伤害前快照，也不使用
-- DamageFinished 时机。弃牌由羊祜选择，目标只提供自己的牌。
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_chain"
local From = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.discard_from"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin005_2",
  tags = { Skill.DeputyPlace },
}
skill.ziqiaoImplemented = true

local function canDiscardFrom(player, owner)
  if not owner or owner.dead or owner:isRemoved() then return false end
  -- 他人不能自行弃置的牌仍可由羊祜弃置。自弃时还须检查代弃。
  if owner ~= player then return From.canDiscardFrom(player, owner) end
  return Discard.check(player, {
    min_num = 1, max_num = 1, include_equip = true, skill_name = skill.name,
  }).executable
end

local function hasDiscardableCard(player, victim)
  if canDiscardFrom(player, victim) then return true end
  return table.find(J.chainedAlivePlayers(player.room), function(owner)
    return canDiscardFrom(player, owner)
  end) ~= nil
end

--- 羊祜从一名角色手牌或装备区选择一张可弃置的牌弃置。
---@param room Room
---@param player ServerPlayer @ 羊祜
---@param target ServerPlayer
local function discardOne(room, player, target)
  if not canDiscardFrom(player, target) then return end
  if target == player then
    room:askToDiscard(player, {
      min_num = 1, max_num = 1, include_equip = true, cancelable = false,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin005_2-discard-self",
    })
    return
  end
  local id = From.choose(room, player, target, skill.name, "#ziqiao__skill_jin005_2-discard::" .. target.id)
  if not id or target.dead or target:isRemoved() then return end
  room:throwCard({ id }, skill.name, target, player)
end

skill:addEffect(fk.Damage, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target == player and not player.dead and player:hasSkill(skill.name)
      and data ~= nil and data.from == player
      and J.isAttributeDamage(data.damageType)
      and hasDiscardableCard(player, data.to)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin005_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    -- “所有当时横置的角色”以造成伤害后、第一次弃牌前的状态为准；先固定名单，
    -- 再先弃受伤角色、后弃名单中的每名横置角色。受伤者若仍在名单中，不做去重。
    local chained = J.chainedAlivePlayers(room)
    room:sortByAction(chained)
    discardOne(room, player, data.to)
    for _, p in ipairs(chained) do
      discardOne(room, player, p)
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_jin005_2"] = "顺流",
  [":ziqiao__skill_jin005_2"] = "副将技（☯️-1），当你造成属性伤害后，你可以依次弃置受伤角色和所有横置的角色各一张牌。",
  ["#ziqiao__skill_jin005_2-invoke"] = "顺流：你可以依次弃置受伤角色和所有横置角色各一张牌",
  ["#ziqiao__skill_jin005_2-discard"] = "顺流：选择 %dest 的一张牌弃置",
  ["#ziqiao__skill_jin005_2-discard-self"] = "顺流：弃置自己的一张手牌或装备牌",
}

return skill
