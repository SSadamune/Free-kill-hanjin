local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Values = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.pindian_values"
local Jinglan = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"

local M = {}
local rankBonus = "ziqiao__skill_han017_2-bonus-turn"
local youque = "ziqiao__skill_qun139_2"
local luyi = "ziqiao__skill_jinwu055_1"
local zhengjing = "ziqiao__skill_em_wu010_3"

local function limit(rank)
  return math.max(1, math.min(13, rank))
end

local function bonus(ai, player)
  local lord = player.kingdom == "wu" and Jinglan.lord(ai.room)
  return player:getMark(rankBonus) + (lord and #lord:getPile(Jinglan.pile) * 3 or 0)
end

local function score(own, other, win, lose, tie)
  if own > other then return win end
  if own < other then return lose end
  return tie
end

local function forecast(ai, other, high)
  local visible, unknown = {}, 0
  for _, id in ipairs(other:getCardIds("h")) do
    if ai.player:cardVisible(id, nil, true) then
      table.insert(visible, limit(Fk:getCardById(id).number))
    else
      unknown = unknown + 1
    end
  end
  local minRank = #visible > 0 and math.min(table.unpack(visible)) or 13
  local maxRank = #visible > 0 and math.max(table.unpack(visible)) or 1
  local count = unknown + #visible
  if count == 0 then return function(rank) return rank / 13 end end
  return function(rank)
    if rank <= 0 then return 0 end
    if rank >= 13 then return 1 end
    if high > 0 then return rank < maxRank and 0 or (rank / 13) ^ unknown end
    if high < 0 then return rank >= minRank and 1 or 1 - (1 - rank / 13) ^ unknown end
    local seen = #table.filter(visible, function(point) return point <= rank end)
    return (seen + unknown * rank / 13) / count
  end
end

local function pairsFor(ai, pd)
  local player, sides = ai.player, {}
  local ownStart = pd.from == player
  local others = ownStart and pd.tos or { pd.from }
  if not ownStart and not table.contains(pd.tos, player) then return sides end
  for _, other in ipairs(others) do
    local target = ownStart and other or player
    local win, lose, tie = Values.outcomes(ai, pd.from, target, pd.reason, 8, 8)
    if not ownStart then win, lose = lose, win end
    local preference = (lose - win) * Diplomacy.sideValue(ai, other)
    local high = preference > 0 and 1 or (preference < 0 and -1 or 0)
    local distribution = forecast(ai, other, high)
    local weights = {}
    for raw = 1, 13 do weights[raw] = distribution(raw) - distribution(raw - 1) end
    table.insert(sides, {
      target = target, weights = weights, bonus = bonus(ai, other),
      win = win, lose = lose, tie = tie,
    })
  end
  return sides
end

local function rankSensitive(reason)
  return reason == youque or reason == "ziqiao__skill_han013_1"
end

local function cost(ai, card)
  local retains = card.trueName == "slash" and Protection.visible(ai, ai.player, "ziqiao__skill_wu012_2")
  return Cost.value(ai, card.id) * (retains and 0.25 or 0.65)
end

-- A request can fill in a sealed submission before another seat replies.
-- Only the public participants, visible hand cards and public bonuses enter this forecast.
function M.best(ai, pd, ids, pointChange)
  if not pd or not pd.from or not pd.tos or not pd.reason or not Values.supports(pd.reason) then return end
  local player, ownStart, matches = ai.player, pd.from == ai.player, pairsFor(ai, pd)
  if #matches == 0 then return end
  local ownBonus = bonus(ai, player)
  return Requests.bestCard(ids, function(id)
    local card = Fk:getCardById(id)
    local rank = limit(limit(card.number + (pointChange or 0)) + ownBonus)
    local total = Values.cardBonus(ai, pd, card) - cost(ai, card)
    for _, match in ipairs(matches) do
      local outcomes = {}
      for raw, weight in ipairs(match.weights) do
        if weight > 0 then
          local other = limit(raw + match.bonus)
          local win, lose, tie = match.win, match.lose, match.tie
          if rankSensitive(pd.reason) then
            local fromRank, toRank = rank, other
            if not ownStart then fromRank, toRank = other, rank end
            win, lose, tie = Values.outcomes(ai, pd.from, match.target, pd.reason, fromRank, toRank, id)
            if not ownStart then win, lose = lose, win end
          end
          outcomes[raw] = score(rank, other, win, lose, tie)
        end
      end
      total = total + Personality.distributionValue(ai, outcomes, match.weights)
    end
    return total
  end)
end

local function eventData(ai, kind)
  local current = ai.room.logic:getCurrentEvent()
  local event = current and current:findParent(kind, true)
  return event and event.data
end

function M.reply(ai, key)
  local pd
  if key == "#askForPindian" then
    pd = eventData(ai, GameEvent.Pindian)
  elseif key == "#ziqiao_luyi-pindian" then
    local skill = eventData(ai, GameEvent.SkillEffect)
    local tos = skill and skill.skill_data and skill.skill_data.tos
    local other = tos and table.find(tos, function(to) return to ~= ai.player end)
    if other then pd = { from = ai.player, tos = { other }, reason = luyi } end
  end
  local id = pd and M.best(ai, pd, ai:getEnabledCards())
  if not id then return end
  ai:selectCard(id, true)
  return Requests.reply(ai)
end

-- 争竞 fixes the source card in its active request. Group by the actual same-HP restriction.
function M.zhengjing(ai, button)
  local player, best, bestValue = ai.player, nil, 0
  ai:selectSkill(button or zhengjing, true)
  for _, id in ipairs(ai:getEnabledCards()) do
    ai:selectCard(id, true)
    local groups, hps = {}, {}
    local payment = cost(ai, Fk:getCardById(id))
    for _, target in ipairs(ai:getEnabledTargets()) do
      local pd = { from = player, tos = { target }, reason = zhengjing }
      local _, value = M.best(ai, pd, { id })
      if value then
        local gain = value + payment
        if gain > 0 then
          if not groups[target.hp] then
            groups[target.hp] = { targets = {}, value = -payment }
            table.insert(hps, target.hp)
          end
          local group = groups[target.hp]
          table.insert(group.targets, target)
          group.value = group.value + gain
        end
      end
    end
    for _, hp in ipairs(hps) do
      local group = groups[hp]
      if group.value > bestValue then
        for _, target in ipairs(group.targets) do
          if table.contains(ai:getEnabledTargets(), target) then ai:selectTarget(target, true) end
        end
        local reply = Requests.reply(ai)
        if reply ~= "" then best, bestValue = reply, group.value end
        ai:unSelectAllTargets()
      end
    end
    ai:selectCard(id, false)
  end
  ai:unSelectAll()
  return best
end

local function offeredCard(pd, player)
  if pd.from == player then return pd.fromCard end
  local result = pd.results[player]
  return result and result.toCard
end

function M.jusang(ai)
  local pd = eventData(ai, GameEvent.Pindian)
  if not pd then return false end
  local card = offeredCard(pd, ai.player)
  local id = card and card:getEffectiveId()
  if not id then return false end
  local _, before = M.best(ai, pd, { id })
  local _, after = M.best(ai, pd, { id }, -3)
  local returnValue = Cost.gainValue(ai, ai.player, Fk:getCardById(id))
  return before == nil or after + returnValue > before
end

function M.jinchong(ai, watched)
  local pd = eventData(ai, GameEvent.Pindian)
  if not pd or not watched or not Values.supports(pd.reason) then return end
  local player = ai.player
  local viewed = offeredCard(pd, watched)
  if not viewed then return end
  local watchingSource = pd.from == watched
  local matches = watchingSource and pd.tos or { pd.from }
  local watchBonus = bonus(ai, watched)
  local expectedDraw = Income.unknown(ai, player)
  local known = pd.ziqiao_jinchong and pd.ziqiao_jinchong[player.id] or {}
  local forecasts = {}
  for _, other in ipairs(matches) do
    local card = (other == player or known[other.id]) and offeredCard(pd, other)
    forecasts[other] = { card = card, cdf = forecast(ai, other, 0) }
  end
  local function value(number)
    local own, total = limit(number + watchBonus), 0
    for _, other in ipairs(matches) do
      local data = forecasts[other]
      local otherDraw = known[other.id] and expectedDraw or 0
      local function evaluate(raw)
        local rank = limit(raw + bonus(ai, other))
        local fromRank, toRank = own, rank
        if not watchingSource then fromRank, toRank = rank, own end
        local win, lose, tie = Values.outcomes(ai, pd.from, watchingSource and other or watched,
          pd.reason, fromRank, toRank)
        if not watchingSource then win, lose = lose, win end
        return score(own, rank, win + expectedDraw, lose + otherDraw, tie)
      end
      if data.card then
        total = total + evaluate(data.card.number)
      else
        for rank = 1, 13 do total = total + (data.cdf(rank) - data.cdf(rank - 1)) * evaluate(rank) end
      end
    end
    return total
  end
  local before = value(viewed.number)
  local gain = Cost.gainValue(ai, player, viewed)
  local id, scoreValue = Requests.bestCard(ai:getEnabledCards(), function(id)
    return value(Fk:getCardById(id).number) - before + gain - Cost.value(ai, id)
  end)
  if not id or scoreValue <= 0 then return "" end
  ai:selectCard(id, true)
  return Requests.reply(ai)
end

function M.yingyang(ai, pd)
  if not pd or not pd.fromCard or not Values.supports(pd.reason) then return end
  local player = ai.player
  local own = pd.from == player and pd.fromCard or pd.results[player] and pd.results[player].toCard
  if not own then return end
  local function outcome(rank)
    local total = 0
    for _, target in ipairs(pd.tos) do
      local other = pd.results[target] and pd.results[target].toCard
      if other and (pd.from == player or target == player) then
        local fromRank = pd.from == player and rank or pd.fromCard.number
        local toRank = target == player and rank or other.number
        local win, lose, tie = Values.outcomes(ai, pd.from, target, pd.reason, fromRank, toRank, own:getEffectiveId())
        total = total + score(fromRank, toRank, win, lose, tie)
      end
    end
    return total
  end
  local current, up, down = outcome(own.number), outcome(limit(own.number + 3)), outcome(limit(own.number - 3))
  if up > current and up >= down then return "ziqiao__skill_wu010_2-plus3" end
  if down > current then return "ziqiao__skill_wu010_2-sub3" end
end

return M
