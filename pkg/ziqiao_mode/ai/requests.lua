local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local ActiveSkillLimits = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.active_skill_limits"

local M = {}

function M.context(ai, name)
  local frame = Selection.currentCost(ai.player)
  if frame and frame.skill:getSkeleton().name == name then return frame end
  local event = ai.room.logic:getCurrentEvent()
  local effect = event and event:findParent(GameEvent.SkillEffect, true)
  if effect and effect.data.skill:getSkeleton().name == name then
    return effect.data.skill_data.trigger_event, effect.data.skill_data
  end
end

-- A cancellation is a real option only when the caller supplies its outcome.
-- Equal scores retain the caller's candidate order, with cancellation first.
function M.bestOutcome(candidates, score, cancelValue)
  local best, value = nil, cancelValue
  for _, candidate in ipairs(candidates) do
    local gain = score(candidate)
    if gain ~= nil and (value == nil or gain > value) then
      best, value = candidate, gain
    end
  end
  return best, value
end

function M.bestCard(ids, score)
  local best, value
  for _, id in ipairs(ids) do
    local candidate = score(id)
    if candidate and (not value or candidate > value or (candidate == value and id < best)) then
      best, value = id, candidate
    end
  end
  return best, value
end

function M.publicCards(areas)
  local ids = {}
  for _, group in ipairs(type(areas) == "table" and areas.card_data or {}) do
    table.insertTable(ids, group[2])
  end
  return ids
end

function M.discardPoxi(ai, data, budget)
  local count = data.extra_data.min
  if budget <= 0 then return {} end
  local ids = M.publicCards({ card_data = data.data })
  if #ids < count then return {} end
  local costs = {}
  for _, id in ipairs(ids) do costs[id] = Cost.value(ai, id) end
  table.sort(ids, function(a, b) return costs[a] == costs[b] and a < b or costs[a] < costs[b] end)
  local selected = table.slice(ids, 1, count + 1)
  for _, id in ipairs(selected) do budget = budget - costs[id] end
  return budget >= 0 and selected or {}
end

function M.reply(ai)
  if not ai:okButtonEnabled() then return "" end
  local name = ai.handler.skill_name
  local skill = name and Fk.skills[name]
  local reply = {
    card = { skill = name, subcards = ai:getSelectedCards() },
    targets = table.map(ai:getSelectedTargets(), Util.IdMapper),
    interaction_data = skill and skill.interaction and skill.interaction.data,
  }
  if ai.command == "PlayCard" and not ActiveSkillLimits.validReply(ai.room, ai.player, reply) then return "" end
  return reply
end

function M.targets(ai, score, limit)
  for _ = #ai:getSelectedTargets() + 1, limit or 1 do
    local target = Cards.bestTarget(ai, score)
    if not target then break end
    ai:selectTarget(target, true)
  end
  if table.every(ai:getSelectedTargets(), function(target) return score(target) ~= nil end) then
    return M.reply(ai)
  end
  return ""
end

return M
