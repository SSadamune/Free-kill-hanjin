local Quan = require "packages.qiao.pkg.qiao_generals.util.quan_common"
local BattleRoyal = require "packages.qiao.pkg.qiao_mode.rules.battle_royal"
local SkillEffects = require "packages.qiao.pkg.qiao_mode.ai.skill_effects"

local M = {}

M.pointsPerHp = 6
local damageBias = { aggressive = 1, conservative = -0.5 }
local recoveryBias = { aggressive = -0.5, conservative = 1, supportive = 1 }
local peachReserveMargin = { aggressive = 2, conservative = 3, supportive = 0.5 }

function M.baseUnit(ai)
  return M.pointsPerHp + (BattleRoyal.inBattleRoyal(ai.room, ai.player) and 4 or 0)
end

function M.damage(ai, amount)
  return amount * (M.baseUnit(ai) + (damageBias[ai.personality] or 0))
end

function M.recoveryUnit(ai)
  return M.baseUnit(ai) + (recoveryBias[ai.personality] or 0)
end

local function recoveryAllowed(player)
  return player and player:isAlive() and not player:isRemoved()
    and player:getMark("@@command5_effect-turn") == 0 and player:getMark(Quan.WUDANG_PENDING_MARK) == 0
end

function M.canRecover(player)
  return recoveryAllowed(player) and player:isWounded()
end

function M.selfRescueCards(player)
  if not M.canRecover(player) then return {} end
  return table.filter(player:getHandlyIds(true), function(id)
    local card = Fk:getCardById(id)
    return (card.trueName == "peach" or card.trueName == "analeptic")
      and not player:prohibitUse(card) and not player:isProhibited(player, card)
  end)
end

local function skillVisible(ai, player, name)
  return (player == ai.player or player:hasShownSkill(name)) and SkillEffects.effectable(player, name)
end

local function recoveryDiscounts(ai, player)
  local reaction, protection = 0, 0
  for name, effect in pairs(SkillEffects.recoveryReactions) do
    if skillVisible(ai, player, name)
      and (not effect.draws or not player:isHandAreaSealed())
      and (not effect.needsHand or not player:isKongcheng())
      and (not effect.oncePerTurn or player:usedSkillTimes(name, Player.HistoryTurn) == 0) then
      reaction = math.max(reaction, effect.value)
    end
  end
  for name, value in pairs(SkillEffects.dyingProtection) do
    if skillVisible(ai, player, name) then protection = math.max(protection, value(player, ai)) end
  end
  return reaction, protection
end

local function pointValue(ai, player, hp, reaction, protection)
  local base = M.recoveryUnit(ai)
  if hp < 0 then return base + 3 end
  if hp == 0 then return base + 6 end
  local endurance = hp + player.shield
  local urgency = endurance == 1 and 3 or endurance == 2 and 1 or 0
  return base + math.max(0, urgency - protection) - reaction
end

function M.recovery(ai, player, amount)
  if not M.canRecover(player) then return 0 end
  local reaction, protection = recoveryDiscounts(ai, player)
  local value = 0
  for point = 0, math.min(amount, player:getLostHp()) - 1 do
    value = value + pointValue(ai, player, player.hp + point, reaction, protection)
  end
  return value
end

local function bestPeachAlly(ai, card)
  local player = ai.player
  if player:prohibitUse(card) then return end
  local best, value
  for _, target in ipairs(ai.room:getPresentPlayers()) do
    if target ~= player and target.hp + target.shield <= 2 and ai:isFriend(target)
      and recoveryAllowed(target) and not player:isProhibited(target, card) then
      -- A one-HP ally can need a rescue even when already at their maximum.
      local reaction, protection = recoveryDiscounts(ai, target)
      local score = pointValue(ai, target, target.hp, reaction, protection)
      if not value or score > value then best, value = target, score end
    end
  end
  return best, value
end

function M.peachValue(ai, card)
  local _, rescue = bestPeachAlly(ai, card)
  return math.max(M.recoveryUnit(ai), M.recovery(ai, ai.player, 1), rescue or 0)
end

function M.spendPeach(ai, card)
  local player = ai.player
  local own = M.recovery(ai, player, 1)
  if own <= 0 then return false end
  local inHand = ai.room:getCardArea(card.id) == Card.PlayerHand
  if inHand and player:getHandcardNum() >= player:getMaxCards() then return true end
  local ally, rescue = bestPeachAlly(ai, card)
  if not rescue or rescue - own <= (peachReserveMargin[ai.personality] or 1.5) then return true end
  return table.find(player:getHandlyIds(true), function(id)
    local spare = Fk:getCardById(id)
    return id ~= card.id and spare.trueName == "peach" and not player:prohibitUse(spare)
      and not player:isProhibited(ally, spare)
  end) ~= nil
end

-- Shield absorbs damage before the dying check. Later HP loss bypasses shield.
function M.harm(ai, player, damage, hpLoss)
  local hpLost = math.max(0, damage - player.shield) + (hpLoss or 0)
  local dying = hpLost > 0 and hpLost >= player.hp
  return M.damage(ai, damage + (hpLoss or 0)) + (dying and 4 or 0), dying
end

return M
