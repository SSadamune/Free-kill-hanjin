local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Removal = require "packages.qiao.pkg.qiao_mode.ai.removal"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"

local values = {}

function values.draw(ai, target, amount)
  return Diplomacy.sideValue(ai, target) * Income.drawValue(ai, target, amount)
end

function values.recover(ai, target, amount)
  return Diplomacy.sideValue(ai, target) * Health.recovery(ai, target, amount)
end

function values.discard(ai, target, amount)
  return -Diplomacy.sideValue(ai, target) * Removal.discardLoss(ai, target, amount)
end

-- The option already specifies which known cards must be paid together.
function values.pay(ai, _, ids)
  local value = 0
  for _, id in ipairs(ids) do value = value - Cost.value(ai, id) end
  return value
end

local function outcome(ai, effects)
  if not effects then return end
  local score = 0
  for _, effect in ipairs(effects) do
    local value = values[effect.kind](ai, effect.target or ai.player, effect.amount or 1)
    score = score + value
  end
  return score
end

local M = {}

function M.choose(ai, choices, effects, preferred)
  local candidates = choices
  if preferred and table.contains(choices, preferred) then
    candidates = table.simpleClone(choices)
    table.removeOne(candidates, preferred)
    table.insert(candidates, 1, preferred)
  end
  local canCancel = table.contains(choices, "Cancel")
  local cancelValue = canCancel and (outcome(ai, effects.Cancel) or 0) or nil
  local best = Requests.bestOutcome(candidates, function(choice)
    if choice ~= "Cancel" then return outcome(ai, effects[choice]) end
  end, cancelValue)
  if not best and canCancel then return "Cancel" end
  return best
end

return M
