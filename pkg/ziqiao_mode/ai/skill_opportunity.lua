local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"

local M = {}

-- The first entry is the regular turn already in progress, including when
-- an extra turn is taken at its end. The list is absent before the first
-- regular turn and empty at RoundEnd.
function M.remainingTurns(ai)
  local event = ai.room.logic:getCurrentEvent()
  local round = event and event:findParent(GameEvent.Round, true)
  if not round then return {} end
  local scheduled = round.data and round.data.turn_table
  local seats = scheduled or ai.room.players
  local turns = {}
  for i = scheduled and 2 or 1, #seats do
    local player = seats[i]
    if player:isAlive() and not player:isRemoved() and player.faceup then
      table.insert(turns, player)
    end
  end
  return turns
end

-- With k uses left, spending now gives up the kth best available future
-- window. Approximate the availability of separate windows as independent.
function M.reserve(ai, windows, uses)
  uses = uses or 1
  if uses <= 0 or uses > #windows then return 0 end
  local ranked = table.simpleClone(windows)
  table.sort(ranked, function(a, b) return a.value > b.value end)
  local seen = { [0] = 1 }
  local outcomes, probabilities, total = {}, {}, 0
  for _, window in ipairs(ranked) do
    local chance = window.chance
    local probability = (seen[uses - 1] or 0) * chance
    if probability > 0 then
      table.insert(outcomes, window.value)
      table.insert(probabilities, probability)
      total = total + probability
    end
    for count = uses - 1, 1, -1 do
      seen[count] = (seen[count] or 0) * (1 - chance) + (seen[count - 1] or 0) * chance
    end
    seen[0] = seen[0] * (1 - chance)
  end
  if total == 0 then return 0 end
  table.insert(outcomes, 0)
  table.insert(probabilities, math.max(0, 1 - total))
  return math.min(outcomes[1], Personality.waitingValue(ai, outcomes, probabilities))
end

function M.worth(ai, now, windows, uses)
  return now > 0 and (uses == nil or uses > 0) and now >= M.reserve(ai, windows, uses)
end

-- Public pressure discounts the chance that this seat can afford to wait.
function M.nextTurnChance(ai, chance)
  local player = ai.player
  local pressure = 0
  for _, other in ipairs(ai.room:getPresentPlayers()) do
    if other ~= player and ai:isEnemy(other) and other.faceup and other:inMyAttackRange(player) then
      pressure = pressure + 1
    end
  end
  local endurance = math.max(1, player.hp + player.shield)
  return chance * (player.faceup and 1 or 0.6) / (1 + 0.25 * pressure / endurance)
end

return M
