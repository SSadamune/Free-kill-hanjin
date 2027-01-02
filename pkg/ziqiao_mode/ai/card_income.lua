local SkillEffects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local Heg = require "packages.hegemony.util"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Same = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"

local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"

local M = {}

local function visibleSkill(ai, player, name)
  return (player == ai.player or player:hasShownSkill(name)) and SkillEffects.effectable(player, name)
end

local function turnTiming(ai, player)
  local current = ai.room.current
  if not current or current.phase == Player.NotActive then return 0 end
  if player == current and current.phase <= Player.Play then return 0.5 end

  local nextPlayer = current
  for waiting = 0, #ai.room:getPresentPlayers() - 1 do
    nextPlayer = nextPlayer:getNextAlive()
    if nextPlayer == player then return -0.05 * waiting end
    if nextPlayer == current then break end
  end
  return 0
end

function M.unknown(ai, player)
  if player:isHandAreaSealed() then return 0 end
  local value = 3 + turnTiming(ai, player)
  local side = Diplomacy.sideValue(ai, player)
  if side > 0 then
    value = value * (1 - Personality.resourcePressure(ai))
  end
  for name, bonus in pairs(SkillEffects.incomeAffinity) do
    if visibleSkill(ai, player, name) then
      value = value + (side == 0 and bonus or Personality.skillValue(ai, bonus, side < 0))
    end
  end
  return value * Delayed.playReadiness(ai, player) * Diplomacy.supportWeight(ai, player)
end

function M.handChange(ai, player, delta, before)
  return Protection.handChange(ai, player, delta, before)
end

function M.received(ai, player, materialValue, count)
  if count <= 0 or player:isHandAreaSealed() then return 0 end
  return materialValue + M.handChange(ai, player, count)
end

function M.drawValue(ai, player, count)
  return M.received(ai, player, count * M.unknown(ai, player), count)
end

-- 单独选一人摸牌时，把公开的望气收益归到实际受益者，不改变收牌者的手牌估价。
function M.drawScore(ai, to, count)
  local value = M.drawValue(ai, to, count)
  if count <= 0 or to:isHandAreaSealed() or to == ai.room.current then
    return Diplomacy.resourceScore(ai, to, value)
  end
  local changes = {[to] = value}
  local name = "ziqiao__skill_han059_1"
  for _, owner in ipairs(ai.room:getPresentPlayers()) do
    if owner ~= to and visibleSkill(ai, owner, name) and owner:usedSkillTimes(name, Player.HistoryTurn) == 0
      and Heg.isBigKingdomPlayer(to) then
      changes[owner] = M.drawValue(ai, owner, 1)
    end
  end
  return Diplomacy.actionScore(ai, changes, 0)
end

function M.befriendChanges(ai, source, targets, sourceAlreadyDrew)
  local changes = {}
  for _, target in ipairs(targets) do changes[target] = M.drawValue(ai, target, 1) end
  if #targets > 0 and source and source:isAlive() and not sourceAlreadyDrew then
    changes[source] = (changes[source] or 0) + M.drawValue(ai, source, 3)
  end
  return changes
end

function M.equipmentLossDraw(ai, player)
  if not visibleSkill(ai, player, "ziqiao__skill_wu008_2") then return 0 end
  local count = ai.room.current == player and 1 or 2
  return M.drawValue(ai, player, count)
end

function M.baseDrawCount(ai, player)
  if player:isHandAreaSealed() then return 0 end
  local count = 2 + player:getMark("ziqiao_zhoujun_draw") + player:getMark("ziqiao_wei024_extra_draw")
    + player:getMark(Quan.JUEYAN_DRAW_MARK)
  count = count + Same.shownCount(player, "ziqiao__skill_wu005_1")
  if visibleSkill(ai, player, "ziqiao__xuwang_zhimian_skill") then count = count + 2 end
  if Heg.isBigKingdomPlayer(player) and (visibleSkill(ai, player, "ziqiao__jade_seal_skill")
    or visibleSkill(ai, player, "ziqiao__skill_qun021_2") and Quan.virtualJadeSealActive(player, ai.room)) then
    count = count + 1
  end
  return math.max(0, count)
end

-- 只按公开手牌数选接收者。最少手牌并列时也要比较受牌后的利用价值。
function M.haoshiTarget(ai, to, count)
  local gain = M.drawValue(ai, to, count)
  if ai:isFriend(to) then
    return 0.8 * gain + (to.hp <= 2 and math.min(1, gain) or 0)
  end
  return math.min(0, Diplomacy.resourceScore(ai, to, gain))
end

local function transferCost(ai, player, hand, pending)
  if hand <= 5 or pending == 0 then return 0 end
  local sizes, cost = {}, 0
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    if to ~= player then sizes[to] = to:getHandcardNum() end
  end
  for _ = 1, pending do
    if hand <= 5 then break end
    local count, smallest, best, gain = math.floor(hand / 2), math.huge, nil, -math.huge
    for _, to in ipairs(ai.room:getPresentPlayers()) do
      if sizes[to] and sizes[to] <= smallest then
        local value = M.haoshiTarget(ai, to, count)
        if sizes[to] < smallest or value > gain then smallest, best, gain = sizes[to], to, value end
      end
    end
    if not best then break end
    cost = cost + count * M.unknown(ai, player) - gain
    hand, sizes[best] = hand - count, sizes[best] + count
  end
  return cost
end

function M.haoshiGain(ai, player, draws, pending)
  if player:isHandAreaSealed() then return 0 end
  local hand = player:getHandcardNum() + draws
  local extra = 2 * M.unknown(ai, player)
  if player ~= ai.player then return hand + 2 <= 5 and extra or 0 end
  return extra + transferCost(ai, player, hand, pending) - transferCost(ai, player, hand + 2, pending + 1)
end

function M.drawPlan(ai, player, yingzi, haoshi)
  local count = M.baseDrawCount(ai, player) + yingzi
  local value = yingzi > 0 and yingzi * M.unknown(ai, player) or 0
  for i = 1, Same.shownCount(player, "ziqiao__skill_wu014_1") + haoshi do
    local gain = M.haoshiGain(ai, player, count, i - 1)
    if gain <= 0 then break end
    count, value = count + 2, value + gain
  end
  return count, value
end

function M.drawPhaseCount(ai, player)
  return (M.drawPlan(ai, player, 0, 0))
end

function M.blockDraw(ai, player)
  local count = M.drawPhaseCount(ai, player)
  if ai:isEnemy(player) then
    local base = math.min(count, 2)
    count = (base + Personality.skillValue(ai, count - base, true)) * (1 + Personality.resourcePressure(ai))
  end
  return Personality.expectedValue(ai, 0.75 * count * M.unknown(ai, player) * Delayed.phaseWeight(ai, player))
end

return M
