local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Opportunity = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_opportunity"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local Heg = require "packages.hegemony.util"
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"

local M = {}

local function add(windows, value, chance)
  if value and value > 0 and chance > 0 then
    table.insert(windows, { value = value, chance = chance })
  end
end

local function yuejianValue(ai, target)
  if not ai:isFriend(target) or not Heg.compareKingdomWith(target, ai.player) then return 0 end
  local cap = target:getMaxCards()
  if cap > target.maxHp then return 0 end
  -- Estimate cards reaching discard from current hand size and ordinary draw
  -- and play activity. Cards above the new limit still need to be discarded.
  local hand = target:getHandcardNum() + Income.drawPhaseCount(ai, target) - Delayed.playReadiness(ai, target)
  local saved = math.max(0, math.min(hand, target.maxHp) - cap)
  local drawChance = math.max(0, math.min(0.9, 0.7 + 0.2 * (target.maxHp - hand)))
  return ai:supportScore(target, (saved + drawChance) * Income.unknown(ai, target))
end

function M.yuejian(ai, target)
  if not target or not target:canSkip(Player.Discard) then return false end
  local now = yuejianValue(ai, target)
  local windows = {}
  for _, later in ipairs(Opportunity.remainingTurns(ai)) do
    add(windows, yuejianValue(ai, later), 0.8)
  end
  return Opportunity.worth(ai, now, windows)
end

local function equipmentGain(ai, target)
  if not ai:isEnemy(target) or not ai.player:inMyAttackRange(target) or not target:inMyAttackRange(ai.player) then return end
  local equips = table.filter(target:getCardIds("e"), function(id)
    return not Wu.isPubliclyProtectedTreasure(target, ai.player, id)
  end)
  local _, value = Removal.pick(ai, target, { card_data = { { "$Equip", equips } } }, true)
  return value
end

function M.hucheer(ai, target)
  if not target or ai.player:isHandAreaSealed() then return false end
  local now = equipmentGain(ai, target) or 0
  local windows = {}
  for _, later in ipairs(Opportunity.remainingTurns(ai)) do
    add(windows, equipmentGain(ai, later), 0.8 * Delayed.playReadiness(ai, later))
  end
  return Opportunity.worth(ai, now, windows)
end

function M.raoxi(ai)
  local frame = Selection.currentCost(ai.player)
  local target = frame and frame.target
  if not target or not ai:isEnemy(target) then return false end
  local skill = "ziqiao__skill_qunwu254_1"
  local slash = Fk:cloneCard("ziqiao__slash")
  slash.skillName = skill
  local now = Cards.attackValue(ai, slash, target) or 0
  local windows = {}
  for _, later in ipairs(Opportunity.remainingTurns(ai)) do
    if ai:isEnemy(later) and not ai.player:isProhibited(later, slash) then
      add(windows, Cards.attackValue(ai, slash, later), 0.75)
    end
  end
  return Opportunity.worth(ai, now, windows, 2 - ai.player:usedSkillTimes(skill, Player.HistoryRound))
end

-- Assess the public threat from a later seat. The count represents supply,
-- not knowledge of any particular hand card.
local function attackChance(ai, enemy, defender)
  if not ai:isEnemy(enemy) or not enemy:inMyAttackRange(defender) then return 0 end
  local supply = enemy:getHandcardNum() + Income.drawPhaseCount(ai, enemy)
  local slash = Fk:cloneCard("ziqiao__slash")
  if enemy:isProhibited(defender, slash) then return 0 end
  return math.min(0.65, 1 - 0.83 ^ supply) * Delayed.playReadiness(ai, enemy)
end

function M.zhuizhu(ai, target, damage)
  if not target or not damage or not ai:isFriend(target) then return false end
  local now, dying = Health.harm(ai, target, damage, 0)
  if target == ai.player and dying then return true end
  local windows = {}
  for _, later in ipairs(Opportunity.remainingTurns(ai)) do
    local best, chance = 0, 0
    for _, ally in ipairs(ai.room:getPresentPlayers()) do
      if ai:isFriend(ally) and ally.hp + ally.shield <= 1 then
        local threat = attackChance(ai, later, ally)
        local value = Health.harm(ai, ally, 1, 0)
        if value * threat > best * chance then best, chance = value, threat end
      end
    end
    add(windows, 0.7 * best, chance)
  end
  return Opportunity.worth(ai, 0.7 * now, windows)
end

function M.weijing(ai, now)
  local player = ai.player
  local windows = {}
  local jink = Fk:cloneCard("ziqiao__jink")
  local reserveJink = not player:prohibitUse(jink) and not player:isProhibited(player, jink)
    and not table.find(player:getHandlyIds(true), function(id) return Fk:getCardById(id).trueName == "jink" end)
  local slash = Fk:cloneCard("ziqiao__slash")
  local hasSlash = table.find(player:getHandlyIds(true), function(id)
    return Fk:getCardById(id).trueName == "slash"
  end)
  for _, later in ipairs(Opportunity.remainingTurns(ai)) do
    if reserveJink then
      add(windows, Health.harm(ai, player, 1, 0), attackChance(ai, later, player))
    end
    if later == player and not hasSlash then
      local best = 0
      for _, target in ipairs(ai.room:getPresentPlayers()) do
        if ai:isEnemy(target) and player:inMyAttackRange(target) and not player:isProhibited(target, slash) then
          best = math.max(best, Cards.attackValue(ai, slash, target) or 0)
        end
      end
      add(windows, best, 0.6 * Delayed.playReadiness(ai, player))
    end
  end
  return Opportunity.worth(ai, now, windows)
end

return M
