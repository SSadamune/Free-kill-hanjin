local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Hidden = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hidden_targets"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Rules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"
local Slots = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.data.slots"

local M = {}

-- A lost turn costs the draw and a full opportunity to act. Price the latter
-- at 1.5 HP before adjusting for usable resources and pending delayed tricks.
function M.turnValue(ai, target)
  local draw = Income.drawPhaseCount(ai, target) * Income.unknown(ai, target)
  if target:hasDelayedTrick("ziqiao__supply_shortage") or target:hasDelayedTrick("supply_shortage") then
    draw = draw * (1 - 0.75 * Delayed.phaseWeight(ai, target))
  end
  local resources = math.min(5, target:getHandcardNum()) + #target:getCardIds("e")
  local play = (1.5 * Health.baseUnit(ai) + 0.5 * resources) * Delayed.playReadiness(ai, target)
  return draw + play
end

-- Use only the published base deck for the distribution of unknown names.
-- No other seat's hand or the room's draw pile is sampled.
local lengths, totals = {}, { [0] = { [0] = 1 } }
for _, slot in ipairs(Slots.base) do
  local n = utf8.len(slot.display)
  lengths[n] = (lengths[n] or 0) + 1 / #Slots.base
end
for n = 1, 4 do
  local row = {}
  for size, chance in pairs(totals[n - 1]) do
    for length, weight in pairs(lengths) do
      local sum = math.min(8, size + length)
      row[sum] = (row[sum] or 0) + chance * weight
    end
  end
  totals[n] = row
end

-- Keep the cheapest payment for each count and name length. The response
-- uses only the actual enabled cards; forecasting starts with public equips.
local function plans(ids, price)
  local dp = { [0] = { [0] = { price = 0, ids = {} } }, {}, {}, {}, {} }
  for _, id in ipairs(ids) do
    local size = utf8.len(Fk:translate(Fk:getCardById(id).name))
    local value = price(id)
    for n = 4, 1, -1 do
      for length, plan in pairs(dp[n - 1]) do
        local sum = math.min(8, size + length)
        local cost = plan.price + value
        if not dp[n][sum] or dp[n][sum].price > cost then
          local cards = table.simpleClone(plan.ids)
          table.insert(cards, id)
          dp[n][sum] = { ids = cards, price = cost }
        end
      end
    end
  end
  return dp
end

function M.payment(ai)
  local player = ai.player
  local best, budget = nil, M.turnValue(ai, player)
  local dp = plans(ai:getEnabledCards(), function(id) return Cost.value(ai, id) end)
  for length = 4, 8 do
    local plan = dp[4][length]
    if plan and (length <= 7 or player.hp > 1) then
      local cost = plan.price + (length > 7 and Health.selfLoss(ai, 1) or 0)
      if cost < budget then best, budget = plan.ids, cost end
    end
  end
  return best
end

-- The recipient can always take the skipped turn instead of paying. Estimate
-- the cheaper outcome separately for short and overlong combinations.
function M.netToTarget(ai, target)
  if not target.faceup then return 0 end
  local draw = target:isHandAreaSealed() and 0 or 2
  local hand = target:getHandcardNum() + draw
  local turn = M.turnValue(ai, target)
  local loss = turn
  local equipment = target:getCardIds("e")
  if hand + #equipment >= 4 then
    local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
    local dp = plans(equipment, function(id)
      return Removal.equipmentLoss(ai, target, target:getVirtualEquip(id) or Fk:getCardById(id), id)
    end)
    local unit = math.max(Diplomacy.pointsPerCard, Income.unknown(ai, target))
    for n = math.max(0, 4 - hand), math.min(4, #equipment) do
      for length, plan in pairs(dp[n]) do
        local cost = plan.price + (4 - n) * unit - Income.handChange(ai, target, n - 4, hand)
        local expected = 0
        for extra, chance in pairs(totals[4 - n]) do
          local over = length + extra > 7
          local penalty = over and (target.hp <= 1 and math.huge or Health.baseUnit(ai)) or 0
          expected = expected + chance * math.min(turn, cost + penalty)
        end
        loss = math.min(loss, expected)
      end
    end
  end
  return Income.drawValue(ai, target, draw) - loss
end

function M.score(ai, target)
  if target == ai.player or target.dead or target:isRemoved() then return end
  local attitude = ai:attitude(target)
  -- Invoking from a hidden general reveals Cao Pi. Anticipate our own
  -- unambiguous faction and the public population cap, not anyone else's pick.
  local theirs = Diplomacy.publicFaction(target)
  if not Diplomacy.publicFaction(ai.player) and type(theirs) == "string" and theirs == Hidden.ownFaction(ai) then
    attitude = Rules.count_kingdom(ai.room, theirs) < Rules.max_kingdom_players(ai.room) and 1 or -1
  end
  local score = attitude * M.netToTarget(ai, target)
  if score > 0 then return score end
end

return M
