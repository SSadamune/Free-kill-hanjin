local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local SkillEffects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"

local M = {}

M.pointsPerHp = Diplomacy.pointsPerHp
function M.baseUnit(ai)
  return M.pointsPerHp + (BattleRoyal.inBattleRoyal(ai.room, ai.player) and 4 or 0)
end

function M.damage(ai, amount)
  return amount * (M.baseUnit(ai) + 0.75 * Personality.axis(ai, "tactics"))
end

function M.selfLoss(ai, amount)
  return amount * (M.baseUnit(ai) - Personality.axis(ai, "tactics"))
end

function M.recoveryUnit(ai, player)
  return (not player or player == ai.player) and M.selfLoss(ai, 1) or M.baseUnit(ai)
end

function M.recoveryAllowed(player)
  return player and player:isAlive() and not player:isRemoved()
    and player:getMark("@@command5_effect-turn") == 0 and player:getMark(Quan.WUDANG_PENDING_MARK) == 0
end

function M.canRecover(player)
  return M.recoveryAllowed(player) and player:isWounded()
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
  local base = M.recoveryUnit(ai, player)
  if hp < 0 then return base + 3 end
  if hp == 0 then return base + 6 end
  local endurance = hp + player.shield
  local urgency = endurance == 1 and 3 or endurance == 2 and 1 or 0
  return base + math.max(0, urgency - protection) - reaction
end

function M.recovery(ai, player, amount)
  if not M.canRecover(player) then return 0 end
  local dream = player:getMark("ziqiao_wumei-turn")
  if dream > 0 and player.hp > 0 then amount = math.min(amount, dream - player.hp) end
  local reaction, protection = recoveryDiscounts(ai, player)
  local value = 0
  for point = 0, math.min(amount, player:getLostHp()) - 1 do
    value = value + pointValue(ai, player, player.hp + point, reaction, protection)
  end
  return value * Diplomacy.supportWeight(ai, player)
end

local function bestPeachAlly(ai, card, excluded)
  local player = ai.player
  if player:prohibitUse(card) then return end
  local best, value
  for _, target in ipairs(ai.room:getPresentPlayers()) do
    if target ~= player and target ~= excluded and target.hp + target.shield <= 2 and ai:isFriend(target)
      and M.recoveryAllowed(target) and not player:isProhibited(target, card) then
      -- A one-HP ally can need a rescue even when already at their maximum.
      local reaction, protection = recoveryDiscounts(ai, target)
      local score = pointValue(ai, target, target.hp, reaction, protection) * Diplomacy.supportWeight(ai, target)
      if not value or score > value then best, value = target, score end
    end
  end
  return best, value
end

function M.peachValue(ai, card, excluded)
  local _, rescue = bestPeachAlly(ai, card, excluded)
  return math.max(M.recoveryUnit(ai), M.recovery(ai, ai.player, 1), rescue or 0)
end

function M.spendPeach(ai, card)
  local player = ai.player
  local own = M.recovery(ai, player, 1)
  if own <= 0 then return false end
  local inHand = ai.room:getCardArea(card.id) == Card.PlayerHand
  if inHand and player:getHandcardNum() >= player:getMaxCards() then return true end
  local ally, rescue = bestPeachAlly(ai, card)
  if not rescue or rescue - own <= 1.5 then return true end
  return table.find(player:getHandlyIds(true), function(id)
    local spare = Fk:getCardById(id)
    return id ~= card.id and spare.trueName == "peach" and not player:prohibitUse(spare)
      and not player:isProhibited(ally, spare)
  end) ~= nil
end

-- Shield absorbs damage before the dying check. Later HP loss bypasses shield.
function M.harm(ai, player, damage, hpLoss, enemy)
  local hpLost = math.max(0, damage - player.shield) + (hpLoss or 0)
  local dying = hpLost > 0 and hpLost >= player.hp
  local amount = damage + (hpLoss or 0)
  if enemy == nil then enemy = ai:isEnemy(player) end
  local value = player == ai.player and M.selfLoss(ai, amount)
    or (enemy and M.damage(ai, amount) or M.baseUnit(ai) * amount)
  if not dying and player:getMark("ziqiao_wumei-turn") > 0 and hpLost > 0 then
    -- 回合结束只还原体力，护甲的损失保留。
    value = value * (1 - 0.7 * hpLost / amount)
  end
  return value + (dying and 4 or 0), dying
end

return M
