local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Cuipo = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.cuipo"
local Reactions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_reactions"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local Zouyu = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.skills.zouyu_fan"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"

local Heg = require "packages.hegemony.util"

local M = {}

local natures = {
  ziqiao__fire__slash = fk.FireDamage, fire__slash = fk.FireDamage,
  ziqiao__thunder__slash = fk.ThunderDamage, thunder__slash = fk.ThunderDamage,
  ziqiao__ice__slash = fk.IceDamage, ice__slash = fk.IceDamage,
  ziqiao__fire_attack = fk.FireDamage, ziqiao__burning_camps = fk.FireDamage,
  ziqiao__drowning = fk.ThunderDamage,
}

function M.cardNature(card, use)
  local extra = use and use.extra_data
  return (extra and extra.ziqiao_damage_type) or natures[card.name] or fk.NormalDamage
end

function M.cardAmount(card, use, source)
  local amount = 1 + (use and use.additionalDamage or 0)
  source = use and use.from or source
  if source and (card.trueName == "slash" or card.trueName == "duel") then
    amount = amount + source:getMark("ziqiao_wei005_luoyi-turn")
    if not use and card.trueName == "slash" then amount = amount + (source.drank or 0) end
  end
  if source and card.is_damage_card then amount = amount + source:getMark("ziqiao_kangrui_damage-turn") end
  if not use and source and card.is_damage_card and source.room.current == source and source.phase == Player.Play
    and Cost.effectable(source, "ziqiao__skill_han014_1")
    and Cuipo.useIndex(source, source.room.logic:getCurrentEvent()) == Cuipo.cardNameLength(card) then
    amount = amount + 1
  end
  return amount
end

function M.targetBonus(room, use, target)
  if not use then return 0 end
  local bonus = 0
  local lieyong = use.ziqiao__skill_shu008_1_damage
  if lieyong and lieyong[target.id] then bonus = bonus + 1 end
  if use.ziqiao_qun081_1_target == target then bonus = bonus + 1 end
  local previous = use.extra_data and use.extra_data.ziqiao_durui
  if previous and table.contains(previous, target.id) then
    local alive = table.filter(previous, function(id)
      local player = room:getPlayerById(id)
      return player and player:isAlive() and not player:isRemoved()
    end)
    if #alive == 1 then bonus = bonus + 1 end
  end
  return bonus
end

local function modifiedAmount(ai, hits, player, amount, nature, options)
  if amount <= 0 then return 0 end
  options = options or Util.DummyTable
  local ignoreArmor = options and options.ignoreTargetArmor
  if not ignoreArmor and nature ~= fk.NormalDamage and Cost.effectable(player, "ziqiao__peace_spell_skill") then return 0 end
  if not ignoreArmor and nature == fk.FireDamage and Cost.effectable(player, "ziqiao__vine_skill") then amount = amount + 1 end
  local card, source = options.card, options.source
  if Protection.sourceBlocked(ai, source) then return 0 end
  local gounan = "@@ziqiao_skill_han005_2_source-noclear"
  if card and card.name == "ziqiao__slash" and (player:getMark(gounan) > 0 or (source and source:getMark(gounan) > 0)) then
    amount = amount + 1
  end
  local hit = hits[player]
  local attempts = hit and hit.attempts or 0
  if not options.skipWard and Protection.yinbing(ai, player) > attempts then return 0 end
  if not hit or hit.damage == 0 then amount = amount + player:getMark("ziqiao_skill_han006_1_next_damage-turn") end
  amount = amount + Protection.addition(ai, player, source, nature, options)
  amount = amount - Protection.reduction(ai, player, source, attempts, options)
  return math.max(0, amount)
end

local function summarize(ai, hits, partner, forced, weighHidden)
  local result = { friends = 0, enemies = 0, unknown = 0, enemyDying = 0, unsafe = false, balance = 0 }
  result.positionChanges, result.positionBalance = {}, 0
  result.hits = hits
  for player, hit in pairs(hits) do
    if hit.damage > 0 or hit.hpLoss > 0 then
      -- Only the primary target is priced as hostile for attack ranking.
      -- Bystanders keep their actual known or unknown relation.
      local side = forced and forced.player == player and forced.side or nil
      local friendly = side == "friend" or (not side and (ai:isFriend(player) or (partner and partner:isFriend(player))))
      local enemy = side == "enemy" or (not side and ai:isEnemy(player) and (not partner or partner:isEnemy(player)))
      local harm, dying = Health.harm(ai, player, hit.damage, hit.hpLoss, not not enemy)
      local reaction = not dying and Reactions.benefit(ai, player, hit.source, hit.damage, hit.card,
        friendly and 1 or (enemy and -1 or 0)) or 0
      -- Only nullification prices hidden casualties by attitude. Keep the
      -- conservative safety check for attacks and other damage forecasts.
      local protection
      if weighHidden and not friendly and not enemy and not Diplomacy.publicFaction(player) then
        protection = math.max(0, ai:attitude(player))
      end
      if dying and protection ~= nil then
        -- A chain incurs one danger penalty, at most the full ally penalty.
        result.hiddenDanger = math.max(result.hiddenDanger or 0, math.min(1, protection))
      elseif dying and not enemy then
        result.soleUnsafeTarget = not result.unsafe and player or nil
        result.unsafe = true
      end
      if friendly then
        result.friends = result.friends + 1
        local change = -harm * Diplomacy.supportWeight(ai, player) + reaction
        result.positionChanges[player] = change
        result.positionBalance = result.positionBalance + change
        result.balance = result.balance + change
      elseif enemy then
        result.enemies = result.enemies + 1
        if dying then result.enemyDying = result.enemyDying + 1 end
        local loss = harm - reaction
        result.positionChanges[player] = -loss
        result.positionBalance = result.positionBalance + loss
        result.balance = result.balance + loss
      else
        result.unknown = result.unknown + 1
        local loss = protection ~= nil and protection * (harm - reaction) or harm + reaction
        result.balance = result.balance - loss
      end
    end
  end
  return result
end

local function addHit(hits, player, damage, hpLoss, source, card)
  local hit = hits[player] or { damage = 0, hpLoss = 0, attempts = 0 }
  hit.damage = hit.damage + damage
  hit.hpLoss = hit.hpLoss + (hpLoss or 0)
  if not hpLoss then hit.attempts = hit.attempts + 1 end
  if damage > 0 and hit.damage == damage then hit.source, hit.card = source, card end
  hits[player] = hit
end

local function chainedPlayers(room)
  local chained = {}
  for _, player in ipairs(room:getPresentPlayers()) do
    if player:isAlive() and not player:isRemoved() and player.chained then chained[player] = true end
  end
  return chained
end

local function spread(ai, hits, chained, origin, amount, nature, options)
  if amount <= 0 or not chained[origin] then return false end
  chained[origin] = nil
  local propagates = false
  for other in pairs(chained) do
    local damage = modifiedAmount(ai, hits, other, amount, nature, { source = options.source, card = options.card })
    addHit(hits, other, damage, nil, options and options.source, options and options.card)
    if damage > 0 then chained[other] = nil end
    propagates = true
  end
  return propagates
end

local function damageFollowups(ai, source, hits)
  local kuanggu = source and Cost.effectable(source, "ziqiao__skill_shu009_1")
  local triggers, sharedDraw = 0, 0
  local zhukou = source and Protection.visible(ai, source, "ziqiao__skill_wu088_1")
    and source:getMark("ziqiao_sp_zhukou_done-turn") == 0
  for target, hit in pairs(hits) do
    if hit.damage > 0 then
      if Zouyu.hasPendingLoss(target) and hit.damage < target.hp + target.shield then
        hit.hpLoss = hit.hpLoss + 1
      end
      if kuanggu and source:distanceTo(target) <= 1 then triggers = triggers + 1 end
      if zhukou then
        local used = source:getMark("ziqiao_sp_turn_use_count-turn")
        if hit.card and ai.room:getCardArea(hit.card) ~= Card.Processing then used = used + 1 end
        sharedDraw = sharedDraw + math.min(5, used) * Income.unknown(ai, source)
        zhukou = false
      end
    end
  end
  if not source or (triggers == 0 and sharedDraw == 0) then return 0 end
  local draw = Income.unknown(ai, source)
  local value = draw * triggers
  for amount = 1, math.min(source:getLostHp(), triggers) do
    value = math.max(value, Health.recovery(ai, source, amount) + draw * (triggers - amount))
  end
  return value + sharedDraw
end

local function addReward(ai, result, recipient, amount)
  local side = Diplomacy.sideValue(ai, recipient)
  if amount == 0 or side == 0 then return end
  local reward = Personality.skillValue(ai, amount, side < 0)
  result.positionChanges[recipient] = (result.positionChanges[recipient] or 0) + reward
  result.positionBalance = result.positionBalance + side * reward
  result.balance = result.balance + side * reward
end

local function wangxiForecast(ai, result, holder, other)
  if not holder or not other or not Protection.visible(ai, holder, "ziqiao__skill_wei017_2")
    or not Cost.effectable(holder, "ziqiao__skill_wei017_2") then return end
  local gain = holder == ai.player and Reactions.wangxiScore(ai, holder, other)
    or Reactions.wangxiValue(ai, holder, other)
  if gain <= 0 then return end
  addReward(ai, result, holder, Income.drawValue(ai, holder, 1))
  addReward(ai, result, other, Income.drawValue(ai, other, 1))
end

local function finishFollowups(ai, result, hits)
  for target, hit in pairs(hits) do
    if hit.damage > 0 and hit.damage + hit.hpLoss < target.hp + target.shield then
      wangxiForecast(ai, result, target, hit.source)
      wangxiForecast(ai, result, hit.source, target)
    end
    if hit.damage > 0 and Protection.visible(ai, target, "ziqiao__skill_qun019_2") then
      local recipient = hit.card and hit.card.color == Card.Red and hit.source or target
      addReward(ai, result, recipient, Income.drawValue(ai, recipient, 1))
    end
  end
end

-- Forecast only the current damage and its first propagation. Equipment and
-- active modifiers are public. Optional prevention and rescue are uncertain.
function M.assess(ai, target, amount, nature, options)
  options = options or Util.DummyTable
  local hits = {}
  local direct = options.resolvedAmount and amount or modifiedAmount(ai, hits, target, amount, nature, options)
  addHit(hits, target, direct, nil, options.source, options.card)
  local propagates = false
  if not options.alreadyChained and target.chained and Fk:canChain(nature) then
    propagates = spread(ai, hits, chainedPlayers(ai.room), target, direct, nature, options)
  end
  local followup = damageFollowups(ai, options.source, hits)
  local result = summarize(ai, hits, options.partner, options.forced, options.weighHidden)
  addReward(ai, result, options.source, followup)
  finishFollowups(ai, result, hits)
  result.direct, result.propagates = direct, propagates
  result.directHpLoss = hits[target].hpLoss
  return result
end

-- Estimate the tactical payoff of a hit, independently of the allegiance
-- weight applied by hostileScore. Never change the actual faction relation.
function M.attackOptions(ai, target, options)
  if not Diplomacy.canAttack(ai, target) then return end
  if ai:isEnemy(target) then return options or {} end
  local result = table.simpleClone(options or {})
  result.forced = { player = target, side = "enemy" }
  return result
end

-- In a Duel the target responds first. Visible cards are known, each unseen
-- hand card has an estimated one-in-four chance of being a Slash.
function M.duel(ai, target, card, options)
  options = options or Util.DummyTable
  local reversed = options.reversed
  local source, victim = reversed and target or ai.player, reversed and ai.player or target
  if not options.resolving and (source:prohibitUse(card) or source:isProhibited(victim, card)) then return end
  local prices = {}
  if not options.discardHand then
    for _, id in ipairs(ai.player:getHandlyIds()) do
      local slash = Fk:getCardById(id)
      if id ~= options.discardId and slash.trueName == "slash" and not ai.player:prohibitResponse(slash) then
        table.insert(prices, Cost.value(ai, id, "slash"))
      end
    end
  end
  if reversed and #prices == 0 then return end
  table.sort(prices)
  local known, unknown = 0, 0
  for _, id in ipairs(target:getCardIds("h")) do
    if not ai.player:cardVisible(id, nil, true) then unknown = unknown + 1
    elseif Fk:getCardById(id).trueName == "slash" then known = known + 1 end
  end

  local amount = options.hitAmount or (options.use and M.cardAmount(card, options.use) or 1)
  local hitOptions = { source = ai.player, card = card, use = options.use }
  local attack = not options.resolving and M.attackOptions(ai, target, hitOptions)
  local hit = M.assess(ai, target, amount, fk.NormalDamage, attack or hitOptions)
  local missAmount = options.missAmount or (options.use and M.cardAmount(card, {
    from = target, additionalDamage = options.use.additionalDamage,
  }) or 1)
  local miss = M.assess(ai, ai.player, missAmount, fk.NormalDamage, { source = target, card = card })
  local win, spent = 0, 0
  local chance = 0.75 ^ unknown
  for count = 0, unknown do
    local needed = known + count + (reversed and 1 or 0)
    if needed <= #prices then win = win + chance end
    for i = 1, math.min(needed, #prices) do spent = spent + chance * prices[i] end
    chance = chance * (unknown - count) / (count + 1) / 3
  end
  local missValue = M.positionValue(ai, miss)
  if not options.resolving and not options.use and miss.unsafe then missValue = missValue + 100 end
  local hitValue = attack and M.value(hit) or M.positionValue(ai, hit)
  local payoff = Personality.binaryValue(ai, math.min(1, win), hitValue, missValue) - spent
  if options.resolving then return payoff end
  if not attack then return math.min(0, payoff) end
  if payoff > 0 then return ai:hostileScore(target, payoff) end
  return payoff
end
function M.shouldAnswerDuel(ai, effect)
  local player, card = ai.player, effect.card
  local other = effect.from == player and effect.to or effect.from
  if not other or other == player or effect:getResponseTimes(player) ~= 1
    or effect:getResponseTimes(other) ~= 1 then return true end

  local function amount(source)
    return M.cardAmount(card, { from = source, additionalDamage = effect.additionalDamage })
  end
  local take = M.assess(ai, player, amount(other), fk.NormalDamage, { source = other, card = card })
  local respond = M.duel(ai, other, card, {
    reversed = true, resolving = true, hitAmount = amount(player), missAmount = amount(other),
  })
  return respond == nil or respond > M.positionValue(ai, take)
end

function M.group(ai, card, targets, caster)
  local hits = {}
  local source = caster or ai.player
  local nature, amount = M.cardNature(card), M.cardAmount(card, nil, source)
  local chained = Fk:canChain(nature) and chainedPlayers(ai.room)
  if card.trueName == "savage_assault" then
    source = table.find(ai.room:getPresentPlayers(), function(player)
      return player ~= source and Cost.effectable(player, "ziqiao__skill_shu014_1")
    end) or source
  end
  local options = { source = source, card = card }
  local ordered = table.simpleClone(targets)
  ai.room:sortByAction(ordered)
  local youyou = {}
  for _, target in ipairs(ordered) do
    if Protection.youyouCancels(ai, target, card) then
      if chained then chained[target] = nil end
      table.insert(youyou, target)
    end
  end
  for _, target in ipairs(ordered) do
    local vine = nature == fk.NormalDamage and (card.trueName == "archery_attack" or card.trueName == "savage_assault")
      and Cost.effectable(target, "ziqiao__vine_skill")
    local immune = card.trueName == "savage_assault" and (Cost.effectable(target, "ziqiao__skill_shu014_1")
      or Cost.effectable(target, "ziqiao__skill_shu015_1"))
    if not vine and not immune and not Protection.cardImmune(ai, target, card) then
      local direct = modifiedAmount(ai, hits, target, amount, nature, options)
      addHit(hits, target, direct, nil, source, card)
      if chained then spread(ai, hits, chained, target, direct, nature, options) end
    end
  end
  local followup = damageFollowups(ai, source, hits)
  local result = summarize(ai, hits)
  addReward(ai, result, source, followup)
  finishFollowups(ai, result, hits)
  for _, target in ipairs(youyou) do addReward(ai, result, target, Income.drawValue(ai, target, 1)) end
  return result
end

function M.luanwu(ai)
  local players = ai.room:getPresentPlayers()
  local hits = {}
  local slash = Fk:cloneCard("ziqiao__slash")
  for _, source in ipairs(players) do
    if source ~= ai.player then
      -- Only count enemy HP loss where no ordinary Slash material is public.
      -- Every other participant may choose HP loss or a Slash. Protect the
      -- weakest side against the possible attacks without inspecting hands.
      if source:isKongcheng() and #source:getCardIds("e") == 0 and #source:getHandlyIds() == 0 then
        addHit(hits, source, 0, 1)
      else
        if not ai:isEnemy(source) then addHit(hits, source, 0, 1) end
        for _, target in ipairs(players) do
          if target ~= source and not ai:isEnemy(target) and source:inMyAttackRange(target) then
            local damage = M.cardAmount(slash, nil, source)
            addHit(hits, target, damage, nil, source)
            if target.chained then
              for _, other in ipairs(players) do
                if other ~= target and other.chained and not ai:isEnemy(other) then addHit(hits, other, damage, nil, source) end
              end
            end
          end
        end
      end
    end
  end
  return summarize(ai, hits)
end

function M.worth(result)
  return not result.unsafe and result.enemies > result.friends + result.unknown and result.balance > 0
end

local unsafePenalty = 100

function M.value(result)
  return result.balance - unsafePenalty * (result.unsafe and 1 or result.hiddenDanger or 0)
end

function M.addPositionChanges(result, changes, scale)
  for target, change in pairs(result.positionChanges) do
    changes[target] = (changes[target] or 0) + scale * change
  end
  return scale * (M.value(result) - result.positionBalance)
end

function M.positionValue(ai, result, target, priority)
  local changes = {}
  local ownChange = M.addPositionChanges(result, changes, 1)
  if target and priority then changes[target] = (changes[target] or 0) - priority end
  return Diplomacy.actionScore(ai, changes, ownChange)
end

-- Price the other seats in the same projected outcome, including the
-- danger penalty whenever at least one bystander would still be dying.
function M.positionWithoutTarget(ai, result, target)
  local changes = {}
  local ownChange = M.addPositionChanges(result, changes, 1)
  changes[target] = nil
  if result.soleUnsafeTarget == target then
    ownChange = ownChange + unsafePenalty * (1 - (result.hiddenDanger or 0))
  end
  return Diplomacy.actionScore(ai, changes, ownChange)
end

function M.avoidsFriendlyDamage(ai, chooser, target, outcome)
  if chooser == ai.player then
    return outcome.unsafe or M.positionValue(ai, outcome) <= 0
  end
  -- Predict the other side's preference from public faction membership and
  -- the observer's damage forecast. Never consult the other player's AI.
  local _, dying = Health.harm(ai, target, outcome.direct, outcome.directHpLoss)
  if dying then return true end
  local gain = 0
  for player, change in pairs(outcome.positionChanges) do
    if Heg.compareKingdomWith(chooser, player) then gain = gain + change end
  end
  return gain <= 0
end

function M.attackPayoff(ai, target, amount, nature, options)
  options = M.attackOptions(ai, target, options)
  if not options then return end
  local result = M.assess(ai, target, amount, nature, options)
  if M.worth(result) then return M.value(result) end
end

function M.enemyValue(ai, target, amount, nature, options)
  local value = M.attackPayoff(ai, target, amount, nature, options)
  if value then return ai:hostileScore(target, value) end
end

-- Compare the benefit on a fixed target with a card or other opportunity.
function M.enemyBenefit(ai, target, amount, nature, options)
  local value = M.attackPayoff(ai, target, amount, nature, options)
  if value then return -ai:attitude(target) * value end
end

function M.effect(ai, target)
  local current = ai.room.logic:getCurrentEvent()
  local event = current and current:findParent(GameEvent.CardEffect, true)
  local effect = event and event.data
  if effect and (target == nil or effect.to == target) then return effect end
end

local function effectSource(ai, effect)
  if effect.card.trueName == "savage_assault" then
    local event = ai.room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
    local source = event and event.data.extra_data and event.data.extra_data.ziqiao__skill_shu014_1_source
    if source then return source:isAlive() and source or nil end
  end
  return effect.from
end

function M.incoming(ai, effect, target, weighHidden)
  local source = effectSource(ai, effect)
  target = target or ai.player
  local amount = M.cardAmount(effect.card, effect) + M.targetBonus(ai.room, effect.use or effect, target)
  return M.assess(ai, target, amount, M.cardNature(effect.card, effect), {
    source = source, card = effect.card, weighHidden = weighHidden,
  }), source
end

function M.acceptIncoming(ai, effect, cost)
  local outcome, source = M.incoming(ai, effect)
  if outcome.direct == 0 or (not outcome.unsafe and M.positionValue(ai, outcome) > 0) then return true, outcome end
  if outcome.unsafe or outcome.propagates then return false, outcome end
  return Reactions.accept(ai, source, outcome.direct, cost, outcome.directHpLoss, effect.card), outcome
end

return M
