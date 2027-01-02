-- Plan only the next PlayCard reply. Damage, rescue, removal and offsets
-- can all change the best use of God Salvation on the following request.
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Play = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.play_policies"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local ViewAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.view_as"
local Heg = require "packages.hegemony.util"

local M = {}

-- The danger of restoring the second HP grows if our side can act before
-- this seat. Keep the premium in the recipient's faction, before containment.
function M.pressure(ai, target, lethal)
  if target.hp ~= 1 or target.shield > 0 or not ai:isEnemy(target) or ai:attitude(target) >= 0 then return 0 end
  local numbers, ahead = 0, 0
  for _, p in ipairs(ai.room:getPresentPlayers()) do
    numbers = numbers + Diplomacy.sideValue(ai, p)
  end
  local p = ai.player:getNextAlive()
  while p ~= target and p ~= ai.player do
    if p.faceup then ahead = ahead + Diplomacy.sideValue(ai, p) end
    p = p:getNextAlive()
  end
  return Diplomacy.pointsPerCard * ((numbers > 0 and 0.25 or 0) + (ahead > 0 and 0.25 or 0)
    + (lethal and 0.5 or 0))
end

-- A saved victim may still trigger Damaged. Do not spend the very heal
-- we are trying to preserve as the only heart for Enyuan.
local function retaliation(ai, outcome, spent, hpCost)
  local me = ai.player
  local hp = me.hp - (hpCost or 0)
  local damage, loss, cost = 0, 0, 0
  for target, hit in pairs(outcome.hits) do
    if target == me then
      damage, loss = damage + hit.damage, loss + hit.hpLoss
    elseif hit.damage > 0 and hit.source == me then
      if Protection.visible(ai, target, "ziqiao__skill_wei003_1") then
        damage = damage + hit.damage
        cost = cost + hit.damage * (Health.selfLoss(ai, 1) + Diplomacy.pointsPerCard) / 2
      end
      if Protection.visible(ai, target, "ziqiao__skill_shu024_2") then
        local heart
        for _, id in ipairs(me:getCardIds("he")) do
          local c = Fk:getCardById(id)
          if c.suit == Card.Heart and c.trueName ~= "god_salvation" and not table.contains(spent, id) then
            heart = math.min(heart or math.huge, Cost.value(ai, id))
          end
        end
        if not heart then loss = loss + 1 end
        cost = cost + math.min(heart or math.huge, Health.selfLoss(ai, 1))
      end
      if Protection.visible(ai, target, "ziqiao__skill_qun023_2") and not target:isKongcheng()
        and hp >= math.max(1, target.hp - math.max(0, hit.damage - target.shield) - hit.hpLoss)
        and not table.find(ai.room:getPresentPlayers(), function(other)
          return other ~= me and Heg.compareKingdomWith(other, me) and other.hp > hp
        end) then
        local counter = Protection.visible(ai, target, "ziqiao__skill_qun023_1") and 2 or 1
        damage = damage + counter
        cost = cost + Health.selfLoss(ai, counter)
      end
    end
  end
  if hp <= loss + math.max(0, damage - me.shield) then return math.huge end
  return cost
end

local function threatens(ai, outcome, target)
  local hit = outcome.hits[target]
  if not hit then return false end
  local _, dying = Health.harm(ai, target, hit.damage, hit.hpLoss)
  return dying
end

local function skillAttack(ai, plan)
  local buttons = ai:getEnabledSkills()
  for _, name in ipairs({ "ziqiao__skill_qun003_1", "ziqiao__skill_wei012_1" }) do
    if table.contains(buttons, name) then
      local reply = Play.play(ai, name, "damage", nil, plan)
      if reply then return reply end
    end
  end
end

local function attackFirst(ai, ids, plan)
  local function payoff(gain, outcome, spent, hpCost)
    if not outcome then return end
    local counter = retaliation(ai, outcome, spent, hpCost)
    if counter == math.huge then return end
    local premium = {}
    for target in pairs(plan.victims) do
      if threatens(ai, outcome, target) then
        plan.lethal[target] = true
        premium[target] = M.pressure(ai, target, true)
      end
    end
    if not next(premium) or gain <= counter then return end
    -- Prefer the window we would lose most by healing right now.
    return gain - counter - Diplomacy.actionScore(ai, premium, 0)
  end
  local function score(card, target, cost)
    if not plan.victims[target] then return end
    local spent = Card:getIdList(card)
    if not table.every(spent, plan.material) then return end
    local gain, outcome = Cards.finishingAttack(ai, card, target, cost)
    return payoff(gain, outcome, spent)
  end
  -- Lijian places the duel between two opponents. Neither source is us.
  function plan.duel(target, source)
    if not ai:isEnemy(source) or ai:attitude(source) >= 0 then return end
    local duel = Fk:cloneCard("ziqiao__duel")
    local hit = Cards.damageOutcome(ai, duel, target, nil, source)
    return hit and Damage.worth(hit) and threatens(ai, hit, target)
  end
  function plan.strike(target, cost, weapon)
    if not plan.victims[target] then return end
    local hit = Damage.assess(ai, target, 1, fk.NormalDamage, { source = ai.player })
    if not Damage.worth(hit) then return end
    local value = ai:hostileScore(target, Damage.value(hit))
    if value then return payoff(value - cost, hit, { weapon }, weapon and 0 or 1) end
  end
  local skill = skillAttack(ai, plan)
  if skill then return skill end
  local best, value
  for _, id in ipairs(ids) do
    local card = Fk:getCardById(id)
    if card.is_damage_card then
      ai:selectCard(id, true)
      if not ai:getSelectedSkill() then
        if Cards.isGroupAttack(card) and ai:okButtonEnabled() then
          local gain, outcome = Cards.finishingGroup(ai, card)
          gain = payoff(gain, outcome, { id })
          if gain and (not value or gain > value) then best, value = { card = id, targets = {} }, gain end
        else
          local target, gain = Cards.bestTarget(ai, function(to) return score(card, to) end)
          if target and (not value or gain > value) then
            ai:selectTarget(target, true)
            if ai:okButtonEnabled() then best, value = { card = id, targets = { target.id } }, gain end
            ai:unSelectAllTargets()
          end
        end
      end
      ai:selectCard(id, false)
    end
  end
  return best or ViewAs.finishingAttack(ai, score)
end

local function bestRemoval(ai, plan, changes, direct)
  local best, value = nil, math.max(0, direct)
  for _, id in ipairs(plan.lures) do
    local card = Fk:getCardById(id)
    local cost = Cost.playCost(ai, { id, plan.heal }, nil, true)
    ai:selectCard(id, true)
    local function search(selected)
      for _, target in ipairs(ai:getEnabledTargets()) do
        if plan.victims[target] and not target.dying and not Protection.cardImmune(ai, target, card) then
          ai:selectTarget(target, true)
          local saved = changes[target]
          changes[target] = nil
          if ai:okButtonEnabled() then
            local gain = Diplomacy.actionScore(ai, changes, -cost)
            if gain > value then
              best, value = { card = id, targets = table.map(ai:getSelectedTargets(), Util.IdMapper) }, gain
            end
          end
          if selected == 0 then search(1) end
          changes[target] = saved
          ai:selectTarget(target, false)
        end
      end
    end
    if not ai:getSelectedSkill() then search(0) end
    ai:unSelectAllTargets()
    ai:selectCard(id, false)
  end
  return best
end

function M.play(ai)
  local ids = ai:getEnabledCards()
  local plan = { victims = {}, lethal = {}, lures = {} }
  for _, id in ipairs(ids) do
    local name = Fk:getCardById(id).name
    if name == "ziqiao__god_salvation" then plan.heal = id end
    if name == "ziqiao__lure_tiger" then table.insert(plan.lures, id) end
  end
  if not plan.heal then return end
  ai:selectCard(plan.heal, true)
  local ready = not ai:getSelectedSkill() and ai:okButtonEnabled()
  ai:selectCard(plan.heal, false)
  if not ready then return end
  local changes, recovering = Cards.salvationChanges(ai, Fk:getCardById(plan.heal))
  local helps
  for target in pairs(recovering) do
    if ai:isFriend(target) then helps = true end
    if ai:isEnemy(target) and ai:attitude(target) < 0 then
      plan.victims[target] = true
    end
  end
  if not helps or not next(plan.victims) then return end
  ai.mem.salvationChecked = true
  function plan.material(id)
    return id ~= plan.heal and not table.contains(plan.lures, id)
  end
  local attack = attackFirst(ai, ids, plan)
  if attack then return attack end
  for target in pairs(plan.victims) do
    changes[target] = changes[target] + M.pressure(ai, target, plan.lethal[target])
  end
  local direct = Diplomacy.actionScore(ai, changes, -Cost.playCost(ai, { plan.heal }, "god_salvation", true))
  local lure = bestRemoval(ai, plan, changes, direct)
  if lure then return lure end
  if direct > 0 then return { card = plan.heal, targets = {} } end
end

return M
