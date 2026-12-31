local D = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_decisions"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Marker = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"

local M = {}
M.stages = {
  ziqiao__skill_han006_1 = "attack_prep", ziqiao__skill_qun017_1 = "disrupt",
  ziqiao__skill_qun018_2 = "last", ziqiao__skill_wei011_1 = "attack_prep",
  ziqiao__skill_wu005_2 = "disrupt", ziqiao__skill_wu014_2 = "disrupt",
  ziqiao__skill_wu016_2 = "attack_prep", ziqiao__skill_han015_1 = "disrupt",
  ziqiao__skill_jin023_1 = "damage", ziqiao__skill_wu017_1 = "disrupt",
  ziqiao__skill_jin022b_1 = "damage", ziqiao__skill_shu021_2 = "support",
  ziqiao__skill_wu023_1 = "disrupt", ziqiao__skill_em_wu001_2 = "draw",
  ziqiao__skill_qun009_1 = "draw", ziqiao__skill_qunhan030_1 = "last",
}

local function hand(to) return to:getHandcardNum() end

local function pair(ai, score)
  local a, b, count, best = nil, nil, nil, 0
  for _, first in ipairs(ai:getEnabledTargets()) do
    ai:selectTarget(first, true)
    for _, second in ipairs(ai:getEnabledTargets()) do
      local value, n = score(first, second)
      if value and value > best then best, a, b, count = value, first, second, n end
    end
    ai:selectTarget(first, false)
  end
  if not a then return "" end
  ai:selectTarget(a, true)
  ai:selectTarget(b, true)
  if count and not D.pay(ai, count, best) then return "" end
  return R.reply(ai)
end

function M.duel(ai)
  return pair(ai, function(from, to)
    if not Diplomacy.canAttack(ai, to) or ai:isFriend(from) and hand(from) < hand(to) then return end
    local duel = Fk:cloneCard("ziqiao__duel")
    if from:isProhibited(to, duel) then return end
    return ai:hostileScore(to, Health.damage(ai, 1) / (1 + hand(to)) + (ai:isEnemy(from) and 2 or 0))
  end)
end

local function swap(ai)
  return pair(ai, function(a, b)
    local n = hand(a) - hand(b)
    if n <= 0 or not ai:isEnemy(a) or not ai:isFriend(b) then return end
    local gain = Diplomacy.actionScore(ai, {[a] = -Income.unknown(ai, a) * n, [b] = Income.drawValue(ai, b, n)}, 0)
    if gain > Removal.discardLoss(ai, ai.player, n) then return gain, n end
  end)
end

local function armed(ai, to)
  local best = 0
  for _, id in ipairs(to:getCardIds("e")) do
    best = math.max(best, Board.equipScore(to:getVirtualEquip(id) or Fk:getCardById(id)))
  end
  return best
end

function M.axe(ai, to)
  local loss = armed(ai, to) - Income.equipmentLossDraw(ai, to)
  local p, hit = ai.player, 0
  for _, other in ipairs(ai.room:getOtherPlayers(p)) do
    if D.slash(ai, other) then hit = math.max(hit, 0.8 ^ hand(other)) end
  end
  if to == p then return Personality.binaryValue(ai, hit, Income.drawValue(ai, p, 2)) - loss end
  if Diplomacy.canAttack(ai, to) then
    local value = ai:hostileScore(to, loss)
    return value and value - Personality.binaryValue(ai, 1 - hit, Removal.discardLoss(ai, p, 2))
  end
end

local function exchangeWeapons(ai)
  return pair(ai, function(a, b)
    if a ~= ai.player or not ai:isEnemy(b) then return end
    local value = D.slash(ai, b)
    if value then return value + armed(ai, b) - armed(ai, a) end
  end)
end

function M.chain(ai, to)
  if not to.chained and not to:isNude() then return ai:hostileScore(to, Removal.discardLoss(ai, to, 1)) end
end

local function fenming(ai, name)
  local p, net = ai.player, 0
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    if to.chained and not to:isNude() then
      net = net - Diplomacy.sideValue(ai, to) * Removal.discardLoss(ai, to, 1)
    end
  end
  if p.chained and p:getMark(name .. "-discard-phase") == 0 and net > 0 then
    ai.handler:updateInteraction(name .. "-discard-all")
  elseif p:getMark(name .. "-chain-phase") == 0 and R.bestOutcome(ai.room:getPresentPlayers(),
    function(to) return M.chain(ai, to) end, 0) then
    ai.handler:updateInteraction(name .. "-chain")
  else return end
  return R.reply(ai)
end

local function hasSlash(p)
  return table.find(p:getCardIds("h"), function(id)
    local c = Fk:getCardById(id)
    return c.trueName == "slash" and not p:prohibitUse(c)
  end)
end

local function paidTarget(ai, name)
  local p = ai.player
  local slash = hasSlash(p)
  local function price(id)
    if id == slash and name ~= "ziqiao__skill_wu005_2" then return 100 end
    return Cost.value(ai, id)
  end
  local cost = D.pay(ai, 1, nil, price)
  if not cost then return end
  return D.targets(ai, function(to)
    if not Diplomacy.canAttack(ai, to) then return end
    if name == "ziqiao__skill_han006_1" then
      if slash and p:canUseTo(Fk:getCardById(slash), to) then
        return (D.damage(ai, to) or 0) - cost - Income.unknown(ai, to)
      end
    elseif name == "ziqiao__skill_wu016_2" then
      if slash and not p:inMyAttackRange(to) then return (D.slash(ai, to) or 0) - cost end
    elseif name == "ziqiao__skill_wu005_2" then
      local hp = Health.damage(ai, 1) * (to.hp == 1 and 2 or 1)
      local match = 1 - 0.75 ^ hand(to)
      local value = ai:hostileScore(to, Personality.binaryValue(ai, match, Income.unknown(ai, to), hp - Income.unknown(ai, to)))
      return value and value - cost
    else
      local value = ai:hostileScore(to, math.min(Health.damage(ai, 1), 3 + armed(ai, to)))
      return value and value - cost
    end
  end)
end

local function action(ai, name)
  local p, room = ai.player, ai.room
  if name == "ziqiao__skill_wu014_2" then return swap(ai) end
  if name == "ziqiao__skill_jin023_1" then return exchangeWeapons(ai) end
  if name == "ziqiao__skill_wu023_1" then return fenming(ai, name) end
  if name == "ziqiao__skill_qun009_1" then return R.reply(ai) end
  if name == "ziqiao__skill_em_wu001_2" then
    local n = tonumber((ai:getPrompt() or ""):split(":")[4]) or 1
    return D.payment(ai, 1, 0, function(id)
      local kind = Fk:getCardById(id, true).type
      local frequency = kind == Card.TypeBasic and 0.5 or kind == Card.TypeTrick and 0.3 or 0.2
      return Cost.value(ai, id) - n * frequency * Income.unknown(ai, p)
    end)
  elseif name == "ziqiao__skill_qun017_1" then
    local owner = R.bestOutcome(room:getPresentPlayers(), function(to)
      if #to:getCardIds("e") > 0 then return M.axe(ai, to) end
    end, 0)
    if owner and table.find(room:getOtherPlayers(p), function(to) return D.slash(ai, to) end) then return R.reply(ai) end
  elseif name == "ziqiao__skill_qun018_2" then
    return D.targets(ai, function(to) return D.exchange(ai, to) end)
  elseif name == "ziqiao__skill_wei011_1" then
    if p.hp <= 2 then return end
    return D.targets(ai, function(to)
      local hit = D.slash(ai, to)
      if hit then
        local close = hasSlash(p) and not p:inMyAttackRange(to)
        return hit + (close and Health.damage(ai, 1) or 0) - Health.selfLoss(ai, 1)
      end
    end)
  elseif name == "ziqiao__skill_wu017_1" then
    return D.targets(ai, function(to) return ai:hostileScore(to, math.min(2, hand(to)) + 1) end)
  elseif name == "ziqiao__skill_jin022b_1" then
    if p.hp <= 1 then return end
    local fire = Fk:cloneCard("ziqiao__fire__slash")
    local victim = table.find(room:getOtherPlayers(p), function(to)
      if not ai:isEnemy(to) or p:distanceTo(to) > p:getAttackRange() + p:getLostHp() + 1 or p:isProhibited(to, fire) then return end
      local hit = Cards.attackValue(ai, fire, to)
      return hit and hit + (p:inMyAttackRange(to) and 0 or 2) > Health.selfLoss(ai, 1)
    end)
    if victim then return R.reply(ai) end
  elseif name == "ziqiao__skill_shu021_2" then
    return D.targets(ai, function(to)
      if ai:isFriend(to) then
        return Marker.companion + math.min(3, hand(to)) - (p.hp <= 1 and 4 or 8)
      end
    end)
  elseif name == "ziqiao__skill_qunhan030_1" then
    local cost = 0
    for _, id in ipairs(p:getCardIds("h")) do cost = cost + Cost.value(ai, id) end
    local card = Fk:cloneCard("ziqiao__alliance_feast")
    if table.find(card:getAvailableTargets(p), function(to)
      return to ~= p and D.feast(ai, to) > cost
    end) then return R.reply(ai) end
  else
    return paidTarget(ai, name)
  end
end

function M.play(ai, name, stage, button)
  if M.stages[name] ~= stage then return end
  ai:selectSkill(button, true)
  local result = action(ai, name)
  if type(result) == "table" then return result end
  ai:unSelectAll()
end

return M
