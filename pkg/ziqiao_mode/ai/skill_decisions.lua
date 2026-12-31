local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"

local H = require "packages.hegemony.util"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local M = {}

function M.player(ai, field)
  if tonumber(field) then return ai.room:getPlayerById(tonumber(field)) end
end

function M.draw(ai, to, n)
  return Income.drawScore(ai, to, n or 1)
end

function M.damage(ai, to, nature)
  return Damage.enemyValue(ai, to, 1, nature or fk.NormalDamage, {source = ai.player})
end

function M.slash(ai, to, source)
  return Cards.attackValue(ai, Fk:cloneCard("ziqiao__slash"), to, nil, source)
end

-- Mandatory selections retain a least harmful legal fallback. Re-read candidates
-- after each click, including requests where selecting a card changes the targets.
function M.targets(ai, score, min, max)
  for i = 1, max or 1 do
    local best = Requests.bestOutcome(ai:getEnabledTargets(), function(to)
      local value = score(to)
      if value ~= nil then return value end
      if i <= (min or 0) then return -1000 end
    end, i > (min or 0) and 0 or nil)
    if not best then break end
    ai:selectTarget(best, true)
  end
  if #ai:getSelectedTargets() == 0 then return "" end
  return Requests.reply(ai)
end

function M.pay(ai, count, budget, price)
  local sum = 0
  for _ = 1, count do
    local id, value = Cost.cheapest(ai, nil, nil, price and function(_, cid) return price(cid) end)
    if not id then return end
    sum = sum + value
    if budget and sum > budget then return end
    ai:selectCard(id, true)
  end
  return sum
end

function M.payment(ai, count, budget, price)
  if M.pay(ai, count, budget, price) then return Requests.reply(ai) end
  return ""
end

function M.bestFriend(ai, score)
  return Requests.bestOutcome(ai.room:getPresentPlayers(), function(to)
    if to ~= ai.player and ai:isFriend(to) then return score(to) end
  end, 0)
end

function M.feast(ai, representative)
  local p = ai.player
  local changes, count = {}, 0
  local feast = Fk:cloneCard("ziqiao__alliance_feast")
  for _, to in ipairs(ai.room:getOtherPlayers(p)) do
    if (to == representative or H.compareKingdomWith(to, representative))
      and not p:isProhibited(to, feast) then
      count = count + 1
      local chance = 1 - 0.8 ^ (to:getHandcardNum() + 1)
      local hit = Personality.binaryValue(ai, chance, Health.damage(ai, 1))
      changes[to] = Income.drawValue(ai, to, 1) - hit
    end
  end
  local recover = math.min(count, p:getLostHp())
  local self = Health.recovery(ai, p, recover) + Income.drawValue(ai, p, count - recover)
  return Diplomacy.actionScore(ai, changes, self)
end

function M.exchange(ai, to)
  local p = ai.player
  local diff = p:getHandcardNum() - to:getHandcardNum()
  local own = 0
  for _, id in ipairs(p:getCardIds("h")) do own = own + Cost.value(ai, id) end
  local gain = Income.unknown(ai, p) * to:getHandcardNum() - own + Income.handChange(ai, p, -diff)
  return Diplomacy.actionScore(ai, {[p] = gain, [to] = diff * Income.unknown(ai, to) + Income.handChange(ai, to, diff)}, 0)
end

return M
