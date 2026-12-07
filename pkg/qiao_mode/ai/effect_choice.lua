local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"
local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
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

function values.damage(ai, target, amount, effect)
  local card = effect.cardId and Fk:getCardById(effect.cardId, true)
  local result = Damage.assess(ai, target, amount, effect.nature or fk.NormalDamage, { source = ai.player, card = card })
  return Damage.value(result)
end

local function outcome(ai, effects)
  if not effects then return end
  local score = 0
  for _, effect in ipairs(effects) do
    local value = values[effect.kind](ai, effect.target or ai.player, effect.amount or 1, effect)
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

function M.invoke(ai, effects)
  return outcome(ai, effects) > 0
end

-- Effects that apply independently to each selected character may share
-- this selector. The request handler still checks targets and quantities.
function M.targetReply(ai, data)
  local skill, _, cancelable, extra = table.unpack(data)
  local effect = extra and extra.extra_data and extra.extra_data.qiao_ai_target_effect
  if skill ~= "choose_players_skill" or not effect then return end
  local function score(target)
    return values[effect.kind](ai, target, effect.amount or 1, effect)
  end
  local cancelValue = 0
  if cancelable and effect.cancelUsesFirst then
    local fallback = ai.room:getPlayerById(extra.targets[1])
    if fallback then cancelValue = score(fallback) end
  end

  local value = 0
  for index = 1, extra.num do
    local targets = ai:getEnabledTargets()
    table.sort(targets, function(a, b) return a.seat < b.seat end)
    local best, gain = Requests.bestOutcome(targets, score, index > extra.min_num and 0 or nil)
    if not best then break end
    ai:selectTarget(best, true)
    value = value + gain
  end
  if cancelable and value <= cancelValue then return "" end
  return Requests.reply(ai)
end

return M
