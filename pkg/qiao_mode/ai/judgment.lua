local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.trigger_selection"

local M = {}

local function eightDiagram(reason)
  return reason == "qiao__eight_diagram_skill" or reason == "eight_diagram_skill"
end

local function good(reason, suit, number)
  if reason == "indulgence_skill" or reason == "qiao__indulgence_skill" then return suit == Card.Heart end
  if reason == "supply_shortage_skill" or reason == "qiao__supply_shortage_skill" then return suit == Card.Club end
  if eightDiagram(reason) then
    return suit == Card.Heart or suit == Card.Diamond
  end
  if reason == "qiao__skill_wei007_2" then return suit == Card.Spade or suit == Card.Club end
end

local function leijiValue(ai, source, target, suit, attack)
  local amount = suit == Card.Spade and 2 or suit == Card.Club and 1 or 0
  local hit = Damage.assess(ai, target, amount, fk.ThunderDamage, attack or { source = source })
  if attack then
    return Damage.value(hit) + (suit == Card.Club and Health.recovery(ai, source, 1) or 0)
  end
  local changes = {}
  if suit == Card.Club then changes[source] = Health.recovery(ai, source, 1) end
  return Diplomacy.actionScore(ai, changes, Damage.addPositionChanges(hit, changes, 1))
end

function M.leijiTarget(ai, target)
  local attack = Damage.attackOptions(ai, target, { source = ai.player })
  if not attack then return end
  local spade = Cost.effectable(target, "qiao__skill_wu011_2") and 0
    or leijiValue(ai, ai.player, target, Card.Spade, attack)
  local club = leijiValue(ai, ai.player, target, Card.Club, attack)
  local payoff = Personality.uniformValue(ai, { spade, club, 0, 0 })
  if payoff > 0 then return ai:hostileScore(target, payoff) end
end

local function value(ai, data, suit, number)
  local friendly, hostile = ai:isFriend(data.who), ai:isEnemy(data.who)
  local effect = Damage.effect(ai, data.who)
  local card = effect and effect.card
  local delayed = card and card.sub_type == Card.SubtypeDelayedTrick
    and (data.reason == card.name or data.reason == card.trueName)
  local reason = delayed and card.trueName .. "_skill" or data.reason
  local reversed = delayed and table.contains(data.pattern["else"] or {}, "good") or false
  if reason == "lightning_skill" or reason == "qiao__lightning_skill" then
    if not friendly and not hostile and not data.who.chained then return end
    local hit = suit == Card.Spade and number >= 2 and number <= 9
    if hit == reversed then return 0 end
    return Damage.positionValue(ai, Damage.assess(ai, data.who, 3, fk.ThunderDamage))
  end
  if not friendly and not hostile then return end
  if data.reason == "qiao__skill_qun010_1" then
    local current = ai.room.logic:getCurrentEvent()
    local effect = current and current:findParent(GameEvent.SkillEffect, true)
    local source = effect and effect.data.who
    if (friendly and ai:isEnemy(source)) or (hostile and ai:isFriend(source)) then
      return leijiValue(ai, source, data.who, suit)
    end
    return
  end
  local success = good(reason, suit, number)
  if success == nil then return end
  if success == reversed then return 0 end
  if eightDiagram(reason) then
    if effect and card and (card.trueName == "slash" or card.trueName == "archery_attack") then
      return -Damage.positionValue(ai, (Damage.incoming(ai, effect, data.who)))
    end
    return Diplomacy.resourceScore(ai, data.who, Health.baseUnit(ai))
  end
  local recovery = Income.unknown(ai, data.who)
  if reason == "supply_shortage_skill" or reason == "qiao__supply_shortage_skill" then
    recovery = Income.blockDraw(ai, data.who)
  elseif reason == "indulgence_skill" or reason == "qiao__indulgence_skill" then
    recovery = 2 + math.min(data.who:getHandcardNum(), 6) + 1.5 * recovery
  end
  return Diplomacy.resourceScore(ai, data.who, recovery)
end

function M.choose(ai, ghost)
  local frame = Selection.currentCost(ai.player)
  if not frame or not frame.event:isInstanceOf(fk.AskForRetrial) then return false end
  local data = frame.data
  if not data.card or not data.who then return false end
  local current = value(ai, data, data.card.suit, data.card.number)
  if current == nil then return false end
  local budget = not eightDiagram(data.reason) and (ghost and 3 or 2) or nil
  local received = 0
  local previous = data.card:getEffectiveId()
  if ghost and previous and ai.room:getCardArea(previous) == Card.Processing then
    received = Cost.gainValue(ai, ai.player, Fk:getCardById(previous, true))
  end
  local best, score = Requests.bestCard(ai:getEnabledCards(), function(id)
    -- The engine refilters this physical card for the judged player after
    -- the retrial. Hongyan changes spades there, even if the giver differs.
    local card = Fk:getCardById(id, true)
    local suit = card.suit
    if suit == Card.Spade and data.who:hasSkill("qiao__skill_wu011_2") then suit = Card.Heart end
    if suit == Card.NoSuit then return end
    local candidate = value(ai, data, suit, card.number)
    local payment = Cost.value(ai, id) - received
    if candidate ~= nil and (not budget or payment <= budget) then
      return candidate - current - payment
    end
  end)
  if not best or score <= 0 then return false end
  ai:selectCard(best, true)
  return true
end

return M
