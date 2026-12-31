local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local Defense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local Timing = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local WuProtection = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"

local M = {}

local singleAttack = {
  slash = true, duel = true, fire_attack = true,
  unexpectation = true, drowning = true,
}

local function attacks(ai)
  local player = ai.player
  local cards = {}
  for _, id in ipairs(player:getHandlyIds()) do
    local card = Fk:getCardById(id)
    if singleAttack[card.trueName] and not player:prohibitUse(card)
      and (card.trueName ~= "slash" or player:canUse(card, { bypass_distances = true })) then
      table.insert(cards, card)
    end
  end
  return cards
end

local function forecast(ai, card, target, options)
  options = Damage.attackOptions(ai, target, options)
  if not options then return 0 end
  if Protection.cardImmune(ai, target, card) or Defense.armorBlocks(ai.player, card, target) then return 0 end
  options.source, options.card = ai.player, card
  options.ignoreTargetArmor = Defense.ignoresArmor(ai.player, card)
  local outcome = Damage.assess(ai, target, Damage.cardAmount(card, nil, ai.player), Damage.cardNature(card), options)
  if not Damage.worth(outcome) then return 0 end
  local value = Defense.expectedDamage(ai, Damage.value(outcome), ai.player, card, target)
  return ai:hostileScore(target, value) or 0
end

local function gainFrom(ai, target, options, candidateCards)
  local best = 0
  for _, card in ipairs(candidateCards) do
    if ai.player:canUseTo(card, target, { bypass_distances = options.inAttackRange })
      and Protection.zhuanpeng(ai, ai.player, target, card) ~= "cancel" then
      local before = ai.player:canUseTo(card, target) and forecast(ai, card, target, {}) or 0
      local after = forecast(ai, card, target, options)
      best = math.max(best, after - before)
    end
  end
  return best
end

local function weaponRange(player, card)
  local base = 0
  for _, id in ipairs(player:getEquipments(Card.SubtypeWeapon)) do
    base = math.max(base, (player:getVirtualEquip(id) or Fk:getCardById(id)):getAttackRange(player))
  end
  return player:getAttackRange() + card:getAttackRange(player) - math.max(1, base)
end

function M.prepare(ai)
  local player = ai.player
  local weapons = table.filter(ai:getEnabledCards(), function(id)
    local card = Fk:getCardById(id)
    return card.sub_type == Card.SubtypeWeapon and weaponRange(player, card) > player:getAttackRange()
  end)
  if #weapons == 0 then return end
  local candidateCards = attacks(ai)
  if #candidateCards == 0 then return end
  local enemies = table.filter(ai.room:getPresentPlayers(), function(to) return Diplomacy.canAttack(ai, to) end)
  local best, reply = 0, nil
  for _, card in ipairs(candidateCards) do
    for _, to in ipairs(enemies) do
      if player:canUseTo(card, to) then best = math.max(best, Cards.attackValue(ai, card, to) or 0) end
    end
  end
  for _, id in ipairs(weapons) do
    local range = weaponRange(player, Fk:getCardById(id))
    ai:selectCard(id, true)
    if ai:okButtonEnabled() then
      for _, to in ipairs(enemies) do
        if not player:inMyAttackRange(to) and player:distanceTo(to) <= range then
          local gain = gainFrom(ai, to, { inAttackRange = true }, candidateCards)
          if gain > best then best, reply = gain, { card = id, targets = {} } end
        end
      end
    end
    ai:selectCard(id, false)
  end
  return reply
end

function M.multiTarget(ai)
  local player = ai.player
  if not table.find(ai.room:getPresentPlayers(), function(to)
    return ai:isEnemy(to) and Protection.visible(ai, to, Protection.zhuanPeng)
  end) then return end
  for _, card in ipairs(attacks(ai)) do
    if table.contains(ai:getEnabledCards(), card.id) and card.skill:getMaxTargetNum(player, card) > 1 then
      ai:selectCard(card.id, true)
      for _, to in ipairs(ai:getEnabledTargets()) do
        local guard = ai:isEnemy(to) and Protection.zhuanpeng(ai, player, to, card)
        if guard and forecast(ai, card, to, {}) > 0 then
          ai:selectTarget(to, true)
          local use = {from = player, card = card, tos = {to}}
          local other = Cards.bestTarget(ai, function(p)
            return Cards.extraTarget(ai, use, p, function(target)
              local value = forecast(ai, card, target, {})
              if value > 0 then return value end
            end)
          end)
          if other then
            ai:selectTarget(other, true)
            if ai:okButtonEnabled() then
              ai:unSelectAll()
              return { card = card.id, targets = { to.id, other.id } }
            end
          end
          ai:unSelectAllTargets()
        end
      end
      ai:selectCard(card.id, false)
    end
  end
end

function M.pressure(ai)
  local player = ai.player
  local candidates = attacks(ai)
  if #candidates < 2 then return end
  for _, card in ipairs(candidates) do
    if table.contains(ai:getEnabledCards(), card.id) then
      ai:selectCard(card.id, true)
      local target = Cards.bestTarget(ai, function(to)
        if not Diplomacy.canAttack(ai, to) or (Cards.attackValue(ai, card, to) or 0) > 0 or to:getHandcardNum() > 0 then return end
        local shield = Protection.yinbing(ai, to) + WuProtection.pending(to)
        if shield ~= 1 then return end
        local hit = Defense.hitChance(player, card, to)
        if hit < 0.75 then return end
        local follow
        for _, next in ipairs(candidates) do
          if next.id ~= card.id and (next.trueName ~= "slash" or card.trueName ~= "slash"
            or Timing.remainingUses(player, Player.HistoryPhase) > 1)
            and player:canUseTo(next, to) then
            follow = math.max(follow or 0, forecast(ai, next, to, { skipWard = true }))
          end
        end
        if follow and hit * follow > Cost.value(ai, card.id) + Income.unknown(ai, player) then return follow end
      end)
      if target then
        ai:selectTarget(target, true)
        if ai:okButtonEnabled() then
          ai:unSelectAll()
          return { card = card.id, targets = { target.id } }
        end
      end
      ai:unSelectAllTargets()
      ai:selectCard(card.id, false)
    end
  end
end

function M.reveal(ai, choices, also)
  if not Protection.hidden(ai.player) then return end
  if not also and ai.player.general == "anjiang" and ai.player.deputyGeneral == "anjiang"
    and (ai.player:prohibitReveal(false) or ai.player:prohibitReveal(true)) then return end
  local candidateCards = attacks(ai)
  if #candidateCards == 0 then return end
  local good = table.find(ai.room:getPresentPlayers(), function(to)
    return Diplomacy.canAttack(ai, to) and gainFrom(ai, to, { revealedSource = true }, candidateCards) >= Income.unknown(ai, ai.player)
  end)
  if not good then return end
  return table.find(choices, function(option)
    return option:startsWith("revealDeputy:::") or option:startsWith("ziqiao_turn_reveal_deputy:::")
  end) or table.find(choices, function(option)
    return option:startsWith("revealMain:::") or option:startsWith("ziqiao_turn_reveal:::")
      or (also and option:startsWith("ziqiao_turn_reveal_also_"))
  end)
end

return M
