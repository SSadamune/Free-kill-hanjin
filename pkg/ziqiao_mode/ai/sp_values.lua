local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"

local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"

local M = {}

function M.player(ai, fields, index)
  local id = tonumber(fields[index])
  return id and ai.room:getPlayerById(id)
end

function M.event(ai, kind)
  local event = ai.room.logic:getCurrentEvent()
  local parent = event and event:findParent(kind, true)
  return parent and parent.data
end

function M.trigger(ai, name)
  local event, data = Requests.context(ai, name)
  return data or (event and event.data), event
end

function M.draw(ai, target, n)
  return Income.drawScore(ai, target, n or 1)
end

function M.help(ai, target)
  if ai:isFriend(target) then
    return ai:supportScore(target, Income.drawValue(ai, target, 1) + 1 / (1 + target:getHandcardNum()))
  end
end

function M.damage(ai, target, source, amount, nature)
  local result = Damage.assess(ai, target, amount or 1, nature or fk.NormalDamage, { source = source or ai.player })
  return Damage.positionValue(ai, result)
end

function M.remove(ai, target, flags, obtain)
  return Removal.optionScore(ai, target, flags, obtain) or 0
end

function M.card(ai, card, target, use)
  if Protection.youyouCancels(ai, target, card) then return M.draw(ai, target) end
  local name = card.trueName
  if name == "peach" or name == "god_salvation" then
    return Diplomacy.resourceScore(ai, target, Health.recovery(ai, target, 1))
  end
  if name == "amazing_grace" then return M.draw(ai, target) end
  if name == "ex_nihilo" or name == "foresight" or name == "strengthen_state" then
    return M.draw(ai, target, 2)
  end
  if name == "await_exhausted" then return M.draw(ai, target) * 0.65 end
  if name == "befriend_attacking" then
    use = use or { from = ai.player, card = card, tos = { target } }
    if table.contains(use.tos or {}, target) then return -Nullification.prevent(ai, use, { target }) end
    -- For an added target the caster's three draws are already available.
    return Diplomacy.resourceScore(ai, target, Income.drawValue(ai, target, 1))
  end
  if name == "known_both" then
    return target ~= ai.player and not ai:isFriend(target) and
      ((target.general == "anjiang" or target.deputyGeneral == "anjiang") and 2.5 or 0.6) or 0
  end
  if name == "fight_together" then
    return target.chained and M.draw(ai, target) or Diplomacy.resourceScore(ai, target, -1)
  end
  if name == "alliance_feast" then
    return Diplomacy.resourceScore(ai, target, math.max(Income.unknown(ai, target), Health.recovery(ai, target, 1)))
  end
  if name == "lure_tiger" then
    return Diplomacy.resourceScore(ai, target, -0.5 * target:getHandcardNum())
  end
  if card.type == Card.TypeEquip then return target == ai.player and Cost.gainValue(ai, target, card) or 0 end
  if card.is_damage_card and ai:isFriend(target) then
    local source = use and use.from or ai.player
    local Defense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
    if Defense.armorBlocks(source, card, target, use) then return 0 end
    local amount = Damage.cardAmount(card, use, source) + Damage.targetBonus(ai.room, use, target)
    return math.min(0, Damage.assess(ai, target, amount, Damage.cardNature(card, use), {
      source = source, card = card, ignoreTargetArmor = Defense.ignoresArmor(source, card, use),
    }).balance)
  end
  return Cards.scoreTarget(ai, card, target, use) or 0
end

function M.extraTarget(ai, use, to)
  return Cards.extraTarget(ai, use, to, function(p) return M.card(ai, use.card, p, use) end) or 0
end

function M.positive(score)
  return function(target)
    local value = score(target)
    if value and value > 0 then return value end
  end
end

function M.selectCardTargets(ai, card, limit, minimum)
  local fixed = card:getFixedTargets(ai.player, ai.handler.extra_data)
  if fixed and #fixed > 0 then
    local value = 0
    for _, target in ipairs(fixed) do value = value + M.card(ai, card, target) end
    if value > (minimum or 0) and ai:okButtonEnabled() then return Requests.reply(ai), value end
  else
    local score = M.positive(function(target) return M.card(ai, card, target) end)
    local value = 0
    for _ = 1, limit or 1 do
      local target, gain = Cards.bestTarget(ai, score)
      if not target then break end
      ai:selectTarget(target, true)
      value = value + gain
    end
    if value > (minimum or 0) and ai:okButtonEnabled() then return Requests.reply(ai), value end
  end
  ai:unSelectAllTargets()
end

function M.pindianCard(ai, ids)
  return Requests.bestCard(ids, function(id)
    local card = Fk:getCardById(id)
    return card.number - 0.45 * Cost.value(ai, id)
  end)
end

function M.winPindian(ai, target)
  local id = M.pindianCard(ai, ai.player:getCardIds("h"))
  if not id or not target or target:isKongcheng() then return 0 end
  local number = Fk:getCardById(id).number
  return ((number - 1) / 13) ^ math.min(4, target:getHandcardNum()), Cost.value(ai, id)
end

local function shuoshanConsolation(ai, loser, loserHand, winnerHand)
  local cards = math.min(5, winnerHand) - loserHand
  if cards <= 0 then return Health.recovery(ai, loser, 1) end
  return cards * Income.unknown(ai, loser) + Income.handChange(ai, loser, cards, loserHand)
end

function M.shuoshanPindian(ai, other, ids)
  local player = ai.player
  local ownHand, otherHand = player:getHandcardNum() - 1, other:getHandcardNum() - 1
  local win = Diplomacy.resourceScore(ai, other, shuoshanConsolation(ai, other, otherHand, ownHand))
  local lose = shuoshanConsolation(ai, player, ownHand, otherHand)
  local tie = Diplomacy.actionScore(ai, {
    [other] = Health.recovery(ai, other, 1),
  }, Health.recovery(ai, player, 1))

  -- Estimate unrevealed ranks from the public hand count. An ally can aim for
  -- the same result, while other opponents are assumed to favor higher ranks.
  local n = math.max(1, math.min(4, otherHand + 1))
  local function atMost(rank)
    local fraction = rank / 13
    if ai:isFriend(other) and win > lose then return 1 - (1 - fraction) ^ n end
    return fraction ^ n
  end
  return Requests.bestCard(ids, function(id)
    local number = Fk:getCardById(id).number
    local winChance, avoidLoss = atMost(number - 1), atMost(number)
    return winChance * win + (avoidLoss - winChance) * tie + (1 - avoidLoss) * lose
      - 0.5 * Cost.value(ai, id)
  end)
end

return M
