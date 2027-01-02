local S = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local G = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_value"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local M = {}
local skill = "ziqiao__skill_am_wu122_1"
local change, draw = "ziqiao_shilu_change", "ziqiao_shilu_draw"

-- One more faction funds future redraws, but exposes us to stronger Slashes.
local function factionValues(ai)
  local p, values = ai.player, {}
  for _, k in ipairs(ai.room:getBanner("all_kingdoms") or {}) do values[k] = Income.unknown(ai, p) end
  if not Cost.effectable(p, "ziqiao__skill_am_wu122_2") then return values end
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    local k = to.kingdom
    if values[k] and ai:isEnemy(to) then
      if p:inMyAttackRange(to) then values[k] = values[k] + Health.damage(ai, 0.35) end
      if to:inMyAttackRange(p) and not to:isKongcheng() then
        values[k] = values[k] - Health.selfLoss(ai, p.hp + p.shield <= 2 and 0.65 or 0.3)
      end
      -- Non-Slash damage from this enemy is reduced even outside attack range.
      values[k] = values[k] + Health.selfLoss(ai, 0.15)
    end
  end
  return values
end

-- Only conflicting cards can be removed. Try each legal removal until the
-- remaining cards are disjoint. A multi-faction card occupies all its factions.
local function evaluate(ai, values)
  local memo, kingdoms = {}, {}
  local function solve(cards)
    local key = table.concat(cards, "|")
    if memo[key] then return table.unpack(memo[key]) end
    local seen, conflicts, value = {}, {}, 0
    for _, name in ipairs(cards) do
      kingdoms[name] = kingdoms[name] or Guest.availableKingdoms(ai.room, name)
      for _, k in ipairs(kingdoms[name]) do
        if seen[k] then
          conflicts[name], conflicts[seen[k]] = true, true
        else
          seen[k] = name
          value = value + (values[k] or 0)
        end
      end
    end
    local best, gain = R.bestOutcome(cards, function(name)
      if conflicts[name] then
        local rest = table.simpleClone(cards)
        table.removeOne(rest, name)
        return solve(rest)
      end
    end)
    memo[key] = {gain or value, best}
    return gain or value, best
  end
  return solve
end

function M.remove(ai, offered)
  local _, remove = evaluate(ai, factionValues(ai))(offered)
  return remove or offered[1]
end

function M.deputy(ai, component)
  local prop = component and component.prop
  if not prop or not prop.aiReplacement or not prop.isDeputy then return end
  local current = ai.room.logic:getCurrentEvent()
  local event = current and current:findParent(GameEvent.SkillEffect, true)
  if not event or event.data.skill:getSkeleton().name ~= skill then return end
  local p, score = ai.player, evaluate(ai, factionValues(ai))
  local pile = table.simpleClone(p:getTableMark(S.pile))
  table.insert(pile, Exchange.actualGeneral(p, true))
  local best = R.bestOutcome(prop.candidates, function(name)
    local cards = table.simpleClone(pile)
    for _, other in ipairs(prop.candidates) do
      if other ~= name then table.insert(cards, other) end
    end
    return G.value(ai, name, p, true) * Income.unknown(ai, p) + score(cards)
  end)
  if best then return {general = best} end
end

local function changeValue(ai)
  local p = ai.player
  -- An empty replacement pool leaves the option unmarked. Don't retry it.
  if p:usedSkillTimes(skill, Player.HistoryPhase) > #p:getTableMark("ziqiao_shilu-phase") then return 0 end
  local old = Exchange.actualGeneral(p, true)
  if not Fk.generals[old] or Exchange.isSoldier(old) or Exchange.isLordPosition(p, true) then return 0 end
  local values, known = factionValues(ai), p:getTableMark(S.factions)
  local score = evaluate(ai, values)
  local cards = table.simpleClone(p:getTableMark(S.pile))
  local before = score(cards)
  table.insert(cards, old)
  local gain = score(cards) - before
  -- Before the offer, approximate two unchosen cards from enabled factions.
  -- Do not read the unrevealed general pool.
  local n = #(ai.room:getBanner("all_kingdoms") or {})
  local oldFactions = Guest.availableKingdoms(ai.room, old)
  for k, value in pairs(values) do
    if not table.contains(known, k) and not table.contains(oldFactions, k) then
      gain = gain + Personality.binaryValue(ai, 1 - (1 - 1 / n) ^ 2, value)
    end
  end
  return gain + (4 - G.value(ai, old, p, true)) * Income.unknown(ai, p)
end

function M.option(ai, choices)
  local p, cycle = ai.player, 0
  if table.contains(choices, draw) then
    cycle = #p:getTableMark(S.factions) * Income.unknown(ai, p)
    for _, id in ipairs(p:getCardIds("h")) do cycle = cycle - Cost.value(ai, id) end
  end
  -- Both actions can be taken. Grow the pile before cashing it in.
  if table.contains(choices, change) and changeValue(ai) > 0 then return change end
  if cycle > 0 then return draw end
end

return M
