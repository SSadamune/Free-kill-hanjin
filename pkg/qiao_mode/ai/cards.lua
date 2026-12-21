local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
local Cuipo = require "packages.qiao.pkg.qiao_generals.util.cuipo"
local Removal = require "packages.qiao.pkg.qiao_mode.ai.removal"
local Unexpectation = require "packages.qiao.pkg.qiao_mode.ai.unexpectation"
local SlashDefense = require "packages.qiao.pkg.qiao_mode.ai.slash_defense"
local Slash = require "packages.qiao.pkg.qiao_mode.ai.slash_supply"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Adaptation = require "packages.qiao.pkg.qiao_mode.rules.adaptation"
local FactionTricks = require "packages.qiao.pkg.qiao_mode.rules.faction_tricks"
local ExtraTargets = require "packages.qiao.pkg.qiao_mode.rules.extra_targets"
local Dianhou = require "packages.qiao.pkg.qiao_mode.rules.dianhou"
local MarkerValue = require "packages.qiao.pkg.qiao_mode.ai.marker_value"
local WonderMap = require "packages.qiao.pkg.qiao_mode.ai.wonder_map"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"
local Hidden = require "packages.qiao.pkg.qiao_mode.ai.hidden_targets"
local Kongcheng = require "packages.qiao.pkg.qiao_generals.skills.skill_shu004_2"
local Protection = require "packages.qiao.pkg.qiao_mode.ai.damage_protection"
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"

local Delayed = require "packages.qiao.pkg.qiao_mode.ai.delayed_tricks"

local M = {}

local damage = {
  qiao__slash = true, qiao__fire__slash = true, qiao__thunder__slash = true,
  qiao__ice__slash = true, qiao__unexpectation = true, qiao__duel = true,
  qiao__drowning = true, qiao__fire_attack = true,
}
local enemyPhase = { qiao__indulgence = true, qiao__supply_shortage = true }
local enemyGroup = {
  qiao__archery_attack = true, qiao__savage_assault = true, qiao__burning_camps = true,
}
local selfBenefit = { qiao__foresight = 100, qiao__strengthen_state = 100, qiao__peach = 95 }

function M.damageOutcome(ai, card, target, use, source, bonus, nature)
  if not ai:isEnemy(target) or Kongcheng.protectsFrom(target, card) or Protection.cardImmune(ai, target, card) then return end
  source = source or (use and use.from) or ai.player
  if SlashDefense.armorBlocks(source, card, target, use) then return end
  local amount = Damage.cardAmount(card, use, source) + Damage.targetBonus(ai.room, use, target) + (bonus or 0)
  nature = nature or Damage.cardNature(card, use)
  local options = {
    ignoreTargetArmor = SlashDefense.ignoresArmor(source, card, use), source = source, card = card, use = use,
  }
  local result = Damage.assess(ai, target, amount, nature, options)
  local huozhong = "qiao__skill_han034_1"
  if source == ai.player and (Protection.visible(ai, source, huozhong) or Protection.visible(ai, target, huozhong)) then
    local cost, used = {}, Card:getIdList(card)
    for _, id in ipairs(source:getCardIds("h")) do
      if not table.contains(used, id) and not source:prohibitDiscard(id) then table.insert(cost, Cost.value(ai, id)) end
    end
    if #cost >= 2 then
      table.sort(cost)
      local boosted = Damage.assess(ai, target, amount + 1, nature, options)
      boosted.balance = boosted.balance - cost[1] - cost[2]
      if Damage.worth(boosted) and boosted.balance > result.balance then result, amount = boosted, amount + 1 end
    end
  end
  local multi = card.skill:getMinTargetNum(source, card) > 1 or enemyGroup[card.name]
  local guard = not multi and Protection.zhuanpeng(ai, source, target, card, use)
  if guard == "cancel" then
    -- A shown Liu Xie with a hand can trade a card to cancel a threatening
    -- sole-target attack. Favor another route unless the damage can continue.
    return
  end
  if guard == "give" and source == ai.player then
    local payment
    local used = Card:getIdList(card)
    for _, id in ipairs(source:getCardIds("he")) do
      if not table.contains(used, id) then
        local price = Cost.value(ai, id)
        payment = math.min(payment or math.huge, price)
      end
    end
    if not payment then return end
    result.balance = result.balance - payment - 0.5 * Income.drawValue(ai, target, 1)
  end
  if result.direct > 0 then
    local reduction = Protection.optionalReduction(ai, target, source, card)
    if reduction > 0 then
      local reduced = Damage.assess(ai, target, amount - 1, nature, options)
      local difference = math.max(0, result.balance - reduced.balance)
      result.balance = result.balance - reduction * difference
    end
    local risk = Protection.tianxiangChance(ai, target, source)
    if risk > 0 then
      result.balance = Personality.binaryValue(ai, 1 - risk, result.balance, -Health.selfLoss(ai, 0.55))
    end
  end
  return result
end

-- Evaluate hidden targets as hostile and friendly outcomes. A non-neutral
-- human stance uses only the outcome on its side and a neutral alternative.
local function hiddenDamage(ai, card, target, use, source, bonus, nature)
  local chance = Hidden.chance(ai, target)
  local attitude = Hidden.humanAttackAttitude(ai, target)
  if attitude == 0 or (attitude == nil and (not chance or chance <= 0))
    or Kongcheng.protectsFrom(target, card) or Protection.cardImmune(ai, target, card) then return end
  source = source or (use and use.from) or ai.player
  if SlashDefense.armorBlocks(source, card, target, use) then return end
  local amount = Damage.cardAmount(card, use, source) + Damage.targetBonus(ai.room, use, target) + (bonus or 0)
  nature = nature or Damage.cardNature(card, use)
  local function assess(side)
    return Damage.assess(ai, target, amount, nature, {
      ignoreTargetArmor = SlashDefense.ignoresArmor(source, card, use),
      source = source, card = card, use = use, forced = { player = target, side = side },
    })
  end
  local hostile = assess("enemy")
  if not Damage.worth(hostile) then return end
  local friendly = (attitude == nil or attitude > 0) and assess("friend")
  -- A lethal mistake carries the real dying penalty. The hard veto in
  -- Damage.value is for confirmed friendly fire, not a probability outcome.
  return hostile, friendly and friendly.balance or 0, chance, attitude
end

local function hiddenScore(ai, card, target, use, source, bonus, nature, lowHp)
  local hostile, loss, chance, attitude = hiddenDamage(ai, card, target, use, source, bonus, nature)
  if not hostile then return end
  local presumed = attitude and attitude < 0
  local gain = Damage.value(hostile)
  if lowHp then
    local extra = 0.25 * math.max(0, 5 - target.hp)
    if presumed then
      gain = Damage.positionValue(ai, hostile, target, extra, target)
        + Diplomacy.humanPreference(ai, target, false)
    else
      gain, loss = gain + extra, loss - extra
    end
  end
  local score = Hidden.attackValue(ai, chance, gain, loss, attitude)
  if card.trueName == "slash" then
    source = source or (use and use.from) or ai.player
    score = score * SlashDefense.hitChance(source, card, target, use)
  elseif card.trueName == "unexpectation" then
    score = Unexpectation.expected(ai, score, card, target, source or (use and use.from) or ai.player, use)
  end
  if score > 0.01 then return score end
end

-- Uncertain targets normally fill the gap when there is no confirmed
-- target. Presumed hostile humans may compete directly with confirmed enemies.
local function hasConfirmedTarget(ai, card, use, bonus, nature)
  local extra = ai.handler and ai.handler.extra_data
  for _, other in ipairs(card:getAvailableTargets(ai.player, extra)) do
    if ai:isEnemy(other) then
      local result = M.damageOutcome(ai, card, other, use, nil, bonus, nature)
      if result and Damage.worth(result) and (card.trueName ~= "unexpectation"
        or Unexpectation.hitChance(ai, card, other, ai.player, use) > 0) then return true end
    end
  end
  return false
end

local function expectedDirectDamage(ai, value, source, card, target, use)
  if card.trueName == "unexpectation" then
    local expected = Unexpectation.expected(ai, value, card, target, source, use)
    if expected > 0 then return expected end
    return
  end
  return SlashDefense.expectedDamage(ai, value, source, card, target, use)
end

function M.attackValue(ai, card, target, use, source, bonus)
  source = source or (use and use.from) or ai.player
  local result = M.damageOutcome(ai, card, target, use, source, bonus)
  if result and Damage.worth(result) then
    return expectedDirectDamage(ai, Damage.positionValue(ai, result), source, card, target, use)
  end
  if damage[card.name] then
    return hiddenScore(ai, card, target, use, source, bonus, nil, false)
  end
end

function M.safeDamage(ai, card, target, use, source)
  local result = M.damageOutcome(ai, card, target, use, source)
  return result ~= nil and Damage.worth(result)
end

function M.isHarmful(card)
  local name = card.name
  return damage[name] or Removal.isCard(card) or enemyPhase[name] or enemyGroup[name] or name == "qiao__collateral"
end

function M.heartland(ai, extra)
  local player = ai.player
  local boosted = FactionTricks.useConfirmed(extra) and FactionTricks.isConfirmedKingdom(player, "shu")
  local slash, bestValue, bestTarget = Fk:cloneCard("qiao__slash"), 0, nil
  for _, target in ipairs(slash:getAvailableTargets(player)) do
    local value = M.attackValue(ai, slash, target, nil, player, boosted and 1 or 0)
    if value and value > bestValue then bestValue, bestTarget = value, target end
  end
  return bestValue, bestTarget, (boosted and 2 or 1) * Income.unknown(ai, player)
end

function M.scoreTarget(ai, card, target, use)
  if Protection.cardImmune(ai, target, card) then return end
  local name = card.name
  if damage[name] or enemyGroup[name] then
    local result = M.damageOutcome(ai, card, target, use)
    if result and Damage.worth(result) then
      local source = (use and use.from) or ai.player
      local score = Damage.positionValue(ai, result, target, 0.25 * math.max(0, 5 - target.hp))
      local expected = expectedDirectDamage(ai, score, source, card, target, use)
      return expected and expected + Diplomacy.humanPreference(ai, target, false)
    end
    -- Area cards still use their group outcome. A hidden player only becomes a
    -- candidate for a direct damage card, and only when no confirmed enemy can
    -- be attacked.
    if damage[name] and not ai:isFriend(target) and not ai:isEnemy(target)
      and ((Hidden.humanAttackAttitude(ai, target) or 0) < 0 or not hasConfirmedTarget(ai, card, use)) then
      return hiddenScore(ai, card, target, use, nil, nil, nil, true)
    end
  elseif Removal.isCard(card) then
    return Removal.effectScore(ai, card, target)
  elseif enemyPhase[name] then
    if name == "qiao__supply_shortage" then
      local value = Income.blockDraw(ai, target)
      if value > 0 then return ai:hostileScore(target, value) end
      return
    end
    local value = Diplomacy.pointsPerCard * target:getHandcardNum() * (1 + Personality.resourcePressure(ai))
    return ai:hostileScore(target, value * Delayed.phaseWeight(ai, target))
  elseif name == "qiao__restore_heartland" then
    if ai:isFriend(target) then
      local boosted = FactionTricks.isConfirmedKingdom(ai.player, "shu")
        and FactionTricks.isConfirmedKingdom(target, "shu")
      local value = Income.drawValue(ai, target, boosted and 2 or 1)
      if value > 0 then return value end
    end
  elseif name == "qiao__iron_chain" then
    if target.chained and ai:isFriend(target) then return 20 - target.hp end
  end
end

function M.dianhouSlashValue(ai, card, target)
  local gross = M.slashPlayValue(ai, card, target)
  if not gross then return end
  local net = gross - MarkerValue.dianhou(ai.room, ai.player)
  if net > 0 then return net end
end

local function dianhouSlashMatches(ai, predicate)
  if ai.command ~= "PlayCard" or ai.player:getMark(Dianhou.mark) <= 0
    or not table.contains(ai:getEnabledSkills(), Dianhou.skill) then return false end
  local card = Fk:cloneCard("qiao__slash")
  card.skillName = Dianhou.skill
  return table.find(card:getAvailableTargets(ai.player, ai.handler.extra_data), function(target)
    return predicate(card, target)
  end) ~= nil
end

function M.hasDianhouSlash(ai)
  return dianhouSlashMatches(ai, function(card, target)
    local boosted = M.attackValue(ai, card, target, nil, nil, 1)
    return boosted and boosted > MarkerValue.dianhou(ai.room, ai.player)
  end)
end

local function analepticWorth(ai, analeptic)
  local price = Cost.value(ai, analeptic.id)
  local function gainsEnough(card, target)
    local cost = card.skillName == Dianhou.skill and MarkerValue.dianhou(ai.room, ai.player) or 0
    local before = math.max(0, (M.attackValue(ai, card, target) or 0) - cost)
    local after = M.attackValue(ai, card, target, nil, nil, 1)
    return after and after - cost - before >= price
  end
  return table.find(ai:getEnabledCards("slash"), function(id)
    local card = Fk:getCardById(id)
    return table.find(card:getAvailableTargets(ai.player, ai.handler.extra_data), function(target)
      return gainsEnough(card, target)
    end) ~= nil
  end) ~= nil or dianhouSlashMatches(ai, gainsEnough)
end

local function fireSuits(ai, card)
  local suits = {}
  local used = Card:getIdList(card)
  for _, id in ipairs(ai.player:getCardIds("h")) do
    local material = Fk:getCardById(id)
    if not table.contains(used, id) and material.suit ~= Card.NoSuit and Cost.value(ai, id) <= 2
      and not ai.player:prohibitDiscard(id) then
      table.insertIfNeed(suits, material.suit)
    end
  end
  return #suits
end

local function emptySlot(player, card)
  if card.name == "qiao__linxiao_yuyu" or card.name == "qiao__liulongcanjia" then
    return player:hasEmptyEquipSlot(Card.SubtypeOffensiveRide)
      and player:hasEmptyEquipSlot(Card.SubtypeDefensiveRide)
  end
  return player:hasEmptyEquipSlot(card.sub_type)
end

function M.crossbowReplacement(ai)
  local player = ai.player
  local slashes = table.filter(player:getHandlyIds(), function(id) return Fk:getCardById(id).trueName == "slash" end)
  if #slashes == 0 then return end
  local current = Slash.plan(ai, { safe = M.safeDamage, cards = slashes })
  if current.limit == math.huge then return end
  local before = math.min(current.normal, current.limit) + current.free
  if #slashes <= before then return end

  local best, gain, bestRange
  local weapons = player:getEquipments(Card.SubtypeWeapon)
  for index, id in ipairs(weapons) do
    local weapon = player:getVirtualEquip(id) or Fk:getCardById(id)
    if weapon.name ~= "qiao__shenshou_sizhao" or player:getMark("qiao_shenshou_active-turn") == 0 then
      local count = 0
      for _, slashId in ipairs(slashes) do
        local slash = Fk:getCardById(slashId)
        local skill = slash:getSkill(player)
        local reachable = table.find(ai.room:getPresentPlayers(), function(target)
          if not ai:isEnemy(target) or not player:canUseTo(slash, target, { bypass_times = true, bypass_distances = true })
            or not M.safeDamage(ai, slash, target) then return false end
          if weapon.trueName == "qinggang_sword"
            and SlashDefense.armorBlocks(nil, slash, target) then return false end
          local materials = Card:getIdList(slash)
          return player:inMyAttackRange(target, nil, table.connect(materials, { id }), nil, slash)
            or (not player:inMyAttackRange(target, nil, materials, nil, slash)
              and skill:withinDistanceLimit(player, true, slash, target))
        end)
        if reachable then count = count + 1 end
      end
      local added, range = count - before, weapon:getAttackRange(player)
      if added > 0 and (not gain or added > gain or (added == gain and range < bestRange)) then
        best, gain, bestRange = index, added, range
      end
    end
  end
  return best, gain
end

function M.yichengEquip(ai)
  local player = ai.player
  local best, value
  for _, id in ipairs(player:getHandlyIds()) do
    local card = Fk:getCardById(id)
    if card.type == Card.TypeEquip and player:canUse(card, { bypass_times = true })
      and (emptySlot(player, card) or (card.sub_type == Card.SubtypeTreasure and M.priority(ai, card))) then
      local score = Cost.gainValue(ai, player, card)
      if not value or score > value or (score == value and id < best) then best, value = id, score end
    end
  end
  return best
end

local function physicalReply(ai)
  return { card = ai:getSelectedCard().id, targets = table.map(ai:getSelectedTargets(), Util.IdMapper) }
end

function M.bestCandidate(ai, candidates, score)
  local best, bestScore
  for _, target in ipairs(candidates) do
    local value = score(target)
    if value then value = ai:supportScore(target, value) end
    if value and (not bestScore or value > bestScore
      or (value == bestScore and target.seat < best.seat)) then
      best, bestScore = target, value
    end
  end
  return best, bestScore
end

function M.bestTarget(ai, score)
  return M.bestCandidate(ai, ai:getEnabledTargets(), score)
end

-- Let the real request handler enforce target restrictions and feasibility.
-- Single-target plays stop there. Support plays may also take additional legal targets.
local function selectTargets(ai, score, extend)
  while extend or not ai:okButtonEnabled() do
    local target = M.bestTarget(ai, score)
    if not target then break end
    ai:selectTarget(target, true)
  end
  if ai:okButtonEnabled() and table.every(ai:getSelectedTargets(), function(target) return score(target) ~= nil end) then
    return physicalReply(ai)
  end
end

local function hurt(ai, card, score)
  score = score or function(target)
    local value = M.scoreTarget(ai, card, target)
    if value and value > 0 then return value end
  end
  local fixed = card:getFixedTargets(ai.player, ai.handler.extra_data)
  if fixed then
    if #fixed > 0 and table.every(fixed, function(p) return score(p) ~= nil end) then
      return selectTargets(ai, score)
    end
    return
  end
  local extraSlashTarget = card.trueName == "slash" and ai.player:getMark("qiao_wu012_tianyi_win-turn") > 0
  return selectTargets(ai, score, extraSlashTarget)
end

-- PreCardUse locks the times exemption with the card still in hand. Other
-- entries check later, after the physical card has left hand for processing.
local function slashAdaptation(ai, card)
  local player, room = ai.player, ai.room
  local plan = { damage = 0, gain = 0, extraTargets = {} }
  local entries = Adaptation.effectiveEntries(card, nil, player)
  if #entries == 0 then return plan end
  local spent = #table.filter(Card:getIdList(card), function(id) return room:getCardArea(id) == Card.PlayerHand end)
  local remaining = player:getHandcardNum() - spent
  for _, entry in ipairs(entries) do
    local condition, effect = entry.condition, entry.effect
    local satisfied
    if condition == "kongchao" and effect ~= "ignore_times" then
      satisfied = remaining == 0
    elseif condition == "fujia" and effect ~= "ignore_times" then
      satisfied = table.every(room:getPresentPlayers(), function(p)
        return p == player or remaining >= p:getHandcardNum()
      end)
    else
      satisfied = Adaptation.conditionSatisfied(room, player, condition)
    end
    if effect == "add_target" and (satisfied or condition == "zhuzhan") then
      table.insert(plan.extraTargets, { condition = entry.target_condition, support = not satisfied })
    elseif satisfied then
      if effect == "damage" then plan.damage = plan.damage + 1 end
      if effect == "thunder_damage" then plan.nature = fk.ThunderDamage end
      if effect == "draw" then plan.gain = plan.gain + Income.unknown(ai, player) end
      if effect == "disresponsive" then plan.response = { disresponsive = true } end
      if effect == "ignore_times" then plan.free = true end
    end
  end
  return plan
end

local function scoreSlash(ai, card, plan, target, needsSupport)
  local nature = plan.nature or Damage.cardNature(card)
  local result = M.damageOutcome(ai, card, target, nil, ai.player, plan.damage, nature)
  if not result then
    -- Hidden targets use the same card value and hit estimate. A support-added
    -- target is still only worth it when the risk-adjusted score is positive.
    if not ai:isFriend(target) and not ai:isEnemy(target)
      and ((Hidden.humanAttackAttitude(ai, target) or 0) < 0 or not hasConfirmedTarget(ai, card, nil, plan.damage, nature)) then
      return hiddenScore(ai, card, target, nil, ai.player, plan.damage, nature, true)
    end
    return
  end
  local priority = 0.25 * math.max(0, 5 - target.hp)
  local score = Damage.worth(result) and Damage.positionValue(ai, result, target, priority) or 0
  if nature == fk.IceDamage then
    local removal = Removal.iceValue(ai, target)
    if removal then score = math.max(score, Diplomacy.actionScore(ai, { [target] = -removal - priority }, 0)) end
  end
  if score <= 0 then return end
  local humanBias = Diplomacy.humanPreference(ai, target, false)
  if needsSupport then
    local chance = SlashDefense.hitChance(ai.player, card, target, plan.response)
    return Personality.binaryValue(ai, 0.35 * chance, score) + 0.35 * humanBias
  end
  return SlashDefense.expectedDamage(ai, score, ai.player, card, target, plan.response) + humanBias
end

local function extraSlashValue(ai, card, plan, targets)
  if #plan.extraTargets == 0 then return 0 end
  local use = { from = ai.player, card = card, tos = table.simpleClone(targets), extra_data = ai.handler.extra_data }
  local value = 0
  for _, entry in ipairs(plan.extraTargets) do
    local support = not entry.support or table.find(ai.room:getPresentPlayers(), function(player)
      return player ~= ai.player and ai:isFriend(player) and not player:isKongcheng()
        and not table.contains(use.tos, player)
    end)
    if support then
      local extra, score = M.bestCandidate(ai, ExtraTargets.candidates(ai.room, use, {
        target_condition = entry.condition,
      }), function(target) return scoreSlash(ai, card, plan, target, entry.support) end)
      if extra then
        table.insert(use.tos, extra)
        value = value + score
      end
    end
  end
  return value
end

function M.slashPlayValue(ai, card, target)
  local plan = slashAdaptation(ai, card)
  local base = scoreSlash(ai, card, plan, target)
  if base then return base + plan.gain + extraSlashValue(ai, card, plan, { target }) end
end

local function attackCost(ai, card)
  local total = 0
  for _, id in ipairs(Card:getIdList(card)) do
    if ai.room:getCardOwner(id) == ai.player then
      total = total + math.max(0, Cost.holdValue(ai, id, card.trueName))
    end
  end
  return total
end

local function playBestSlash(ai, candidates)
  local best, bestScore
  local ordinary = table.find(candidates, function(candidate)
    return candidate.card.trueName == "slash" and not candidate.slash.free
      and table.find(candidate.card:getAvailableTargets(ai.player, ai.handler.extra_data), function(target)
        return scoreSlash(ai, candidate.card, candidate.slash, target)
      end)
  end)
  local allowance = ordinary and Slash.cardCapacity(ai, ordinary.card)
  for _, candidate in ipairs(candidates) do
    local card, plan = candidate.card, candidate.slash
    if plan then
      ai:selectCard(card.id, true)
      local function score(target)
        local base = scoreSlash(ai, card, plan, target)
        if base then return base + extraSlashValue(ai, card, plan, { target }) end
      end
      local reply = not ai:getSelectedSkill() and hurt(ai, card, score)
      if reply then
        local selected = ai:getSelectedTargets()
        local value = plan.gain + extraSlashValue(ai, card, plan, selected)
        if plan.free and allowance and allowance < math.huge then value = value + Health.damage(ai, 0.5) end
        for _, target in ipairs(selected) do value = value + scoreSlash(ai, card, plan, target) end
        value = value - attackCost(ai, card)
        if value > 0 and (not bestScore or value > bestScore) then best, bestScore = reply, value end
      end
      ai:unSelectAllTargets()
      ai:selectCard(card.id, false)
    end
  end
  return best, bestScore
end

function M.bestPhysicalSlashValue(ai)
  local candidates = table.map(ai:getEnabledCards("slash"), function(id)
    local card = Fk:getCardById(id)
    return { card = card, slash = slashAdaptation(ai, card) }
  end)
  local _, value = playBestSlash(ai, candidates)
  return value
end

local function collateralRefusalCost(ai)
  local effect = Damage.effect(ai, ai.player)
  if not effect or effect.card.name ~= "qiao__collateral" or not effect.from:isAlive() then return end
  local cheapest = math.huge
  for _, id in ipairs(ai.player:getEquipments(Card.SubtypeWeapon)) do
    local card = Fk:getCardById(id, true)
    local gift = Income.received(ai, effect.from, Cost.gainValue(ai, effect.from, card), 1)
    local loss = -Diplomacy.actionScore(ai, { [effect.from] = gift }, -Cost.value(ai, id))
    cheapest = math.min(cheapest, loss)
  end
  return cheapest < math.huge and cheapest or 0
end

function M.juyiSlashValue(ai, card, target)
  local player = ai.player
  local gain = 0
  if not Kongcheng.protectsFrom(target, card) and not Protection.cardImmune(ai, target, card)
    and not SlashDefense.armorBlocks(player, card, target) then
    local damage = Damage.assess(ai, target, Damage.cardAmount(card, nil, player), Damage.cardNature(card), {
      source = player, card = card, ignoreTargetArmor = SlashDefense.ignoresArmor(player, card),
    })
    gain = SlashDefense.expectedDamage(ai, Damage.positionValue(ai, damage), player, card, target)
  end
  local cost = card.skillName == Dianhou.skill and MarkerValue.dianhou(ai.room, player) or 0
  local materialValue = card:isVirtual() and Cost.value or Cost.holdValue
  for _, id in ipairs(Card:getIdList(card)) do cost = cost + materialValue(ai, id, "slash") end
  return gain - cost
end

function M.playJuyiSlash(ai, target, minimum)
  local best, value = nil, minimum
  for _, id in ipairs(ai:getEnabledCards("slash")) do
    local card = Fk:getCardById(id)
    ai:selectCard(id, true)
    local score = table.contains(ai:getEnabledTargets(), target) and M.juyiSlashValue(ai, card, target)
    if score and score > value then
      ai:selectTarget(target, true)
      if not ai:getSelectedSkill() and ai:okButtonEnabled() then best, value = physicalReply(ai), score end
    end
    ai:unSelectAllTargets()
    ai:selectCard(id, false)
  end
  return best, value
end

function M.playEnemySlash(ai)
  local refusal = collateralRefusalCost(ai)
  local ids = ai:getEnabledCards("slash")
  table.sort(ids, function(a, b)
    local va, vb = Cost.value(ai, a), Cost.value(ai, b)
    return va == vb and a < b or va < vb
  end)
  for _, id in ipairs(ids) do
    local card = Fk:getCardById(id)
    ai:selectCard(id, true)
    local reply = hurt(ai, card, refusal and function(target)
      local value = M.scoreTarget(ai, card, target)
      if value then
        local net = value + refusal - attackCost(ai, card)
        if net > 0 then return net end
      end
    end)
    if reply then return reply end
    ai:selectCard(id, false)
  end
end

function M.retaliate(ai, target)
  if not ai:isEnemy(target) then return end
  local cards = ai:getEnabledCards()
  table.sort(cards)
  for _, id in ipairs(cards) do
    local card = Fk:getCardById(id)
    if card.trueName == "slash" or card.trueName == "duel" or card.name == "qiao__unexpectation" then
      ai:selectCard(id, true)
      local reply = selectTargets(ai, function(other)
        if other == target then return M.scoreTarget(ai, card, other) end
      end)
      if reply then return reply end
      ai:selectCard(id, false)
    end
  end
end

function M.respond(ai, pattern, budget, price)
  local enabled = ai:getEnabledCards(pattern)
  local costs = {}
  for _, id in ipairs(enabled) do
    costs[id] = price and price(id) or Cost.value(ai, id)
  end
  table.sort(enabled, function(a, b)
    local va, vb = costs[a], costs[b]
    return va == vb and a < b or va < vb
  end)
  for _, id in ipairs(enabled) do
    if budget and costs[id] >= budget then return end
    ai:selectCard(id, true)
    if not ai:getSelectedSkill() and ai:okButtonEnabled() then return physicalReply(ai) end
    ai:selectCard(id, false)
  end
end

function M.groupOutcome(ai, card)
  local targets = card:getAvailableTargets(ai.player, ai.handler.extra_data)
  return Damage.group(ai, card, targets)
end

function M.selectCollateral(ai, card)
  -- Both the weapon holder and any victim must be enemies. Retry another
  -- legal holder when its only secondary targets are friendly or unknown.
  local rejected = {}
  while true do
    local holder = M.bestTarget(ai, function(target)
      if not rejected[target] and not Protection.youyouCancels(ai, target, card) then
        return ai:hostileScore(target, #target:getEquipments(Card.SubtypeWeapon))
      end
    end)
    if not holder then break end
    ai:selectTarget(holder, true)
    local slash = Fk:cloneCard("qiao__slash")
    local reply = selectTargets(ai, function(target)
      local value = M.attackValue(ai, slash, target, nil, holder)
      if value then return ai:hostileScore(target, value) end
    end)
    if reply then return reply end
    ai:selectTarget(holder, false)
    rejected[holder] = true
  end
end

local function imperialOrder(ai, card)
  local targets = card:getFixedTargets(ai.player, ai.handler.extra_data) or {}
  local value = -attackCost(ai, card)
  local canFinish = #targets > 0
  for _, to in ipairs(targets) do
    if ai.player:isProhibited(to, card) then
      canFinish = false
    elseif to == ai.player then
      if to:prohibitReveal() and to:prohibitReveal(true) then return false end
      value = value + Income.unknown(ai, to)
    else
      -- Revealing gives an unknown seat a card but also makes its side public.
      value = value - Income.unknown(ai, to) * 0.25
    end
  end
  if canFinish and not require("packages.qiao.pkg.qiao_generals.util.zhen_shi_lord_han").holder(ai.room) then
    value = value + Income.unknown(ai, ai.player)
  end
  return value > 0
end

local function playSelected(ai, card)
  local name = card.name
  if name == "qiao__imperial_order" and ai:okButtonEnabled() and imperialOrder(ai, card) then return physicalReply(ai) end
  if selfBenefit[name] or name == "qiao__analeptic" or card.type == Card.TypeEquip then
    if ai:okButtonEnabled() then return physicalReply(ai) end
  elseif damage[name] or Removal.isCard(card) or enemyPhase[name] then
    local price = attackCost(ai, card)
    local function affordable(target)
      local score = M.scoreTarget(ai, card, target)
      if score and score > price then return score - price end
    end
    if damage[name] then return hurt(ai, card, affordable) end
    return selectTargets(ai, affordable)
  elseif enemyGroup[name] then
    local outcome = M.groupOutcome(ai, card)
    if Damage.worth(outcome) and Damage.positionValue(ai, outcome) > attackCost(ai, card)
      and ai:okButtonEnabled() then return physicalReply(ai) end
  elseif name == "qiao__god_salvation" then
    local changes = {}
    for _, target in ipairs(card:getAvailableTargets(ai.player, ai.handler.extra_data)) do
      changes[target] = Protection.youyouCancels(ai, target, card) and Income.drawValue(ai, target, 1)
        or Health.recovery(ai, target, 1)
    end
    if Diplomacy.actionScore(ai, changes, -attackCost(ai, card)) > 0
      and ai:okButtonEnabled() then return physicalReply(ai) end
  elseif name == "qiao__restore_heartland" or name == "qiao__iron_chain" then
    return selectTargets(ai, function(target) return M.scoreTarget(ai, card, target) end, true)
  elseif name == "qiao__befriend_attacking" then
    return selectTargets(ai, function(target)
      if not ai:isEnemy(target) or Protection.youyouCancels(ai, target, card) then return end
      local gains = Income.befriendChanges(ai, ai.player, { target })
      local value = Diplomacy.actionScore(ai, gains, -attackCost(ai, card))
      if value > 0 then return value end
    end)
  elseif name == "qiao__collateral" then
    return M.selectCollateral(ai, card)
  end
end

function M.priority(ai, card)
  if selfBenefit[card.name] then
    if card.name == "qiao__peach" then
      return Health.spendPeach(ai, card) and selfBenefit[card.name] or nil
    end
    local value = Income.unknown(ai, ai.player)
    if value > 0 then return selfBenefit[card.name] + value end
  end
  if card.type == Card.TypeEquip and card.name:startsWith("qiao__") then
    local player = ai.player
    if emptySlot(player, card) then return 85 end
    if card.name == "qiao__crossbow" and ai.command == "PlayCard" then
      local _, gain = M.crossbowReplacement(ai)
      if gain then return 85 + math.min(5, gain) end
    end
    if card.sub_type == Card.SubtypeTreasure and not WonderMap.matches(card) then
      local hand = player:getHandcardNum() - (ai.room:getCardArea(card.id) == Card.PlayerHand and 1 or 0)
      if table.find(player:getEquipments(Card.SubtypeTreasure), function(id)
        return WonderMap.matches(player:getVirtualEquip(id) or Fk:getCardById(id))
      end) then
        local gain = 3 - WonderMap.equippedValue(ai, player, hand)
        if gain > 0 then return 85 + math.min(5, gain) end
      end
    end
  end
  local name = card.name
  if name == "qiao__imperial_order" then return 70 end
  if name == "qiao__restore_heartland" then return 90 end
  if name == "qiao__analeptic" and ai.command == "PlayCard" and analepticWorth(ai, card) then return 65 end
  if name == "qiao__fire_attack" and fireSuits(ai, card) < 3 then return end
  if name == "qiao__befriend_attacking" then return 80 end
  if name == "qiao__iron_chain" or name == "qiao__god_salvation" then return 75 end
  if Removal.isCard(card) or enemyPhase[name] or name == "qiao__collateral" then return 70 end
  if damage[name] or enemyGroup[name] then return 60 end
end

local function stageOf(card)
  local name = card.name
  if name == "qiao__foresight" or name == "qiao__strengthen_state"
    or name == "qiao__restore_heartland" or name == "qiao__befriend_attacking" then return "draw" end
  if name == "qiao__god_salvation" or name == "qiao__iron_chain" then return "support" end
  if Removal.isCard(card) or name == "qiao__collateral" then return "disrupt" end
  if enemyPhase[name] then return "delayed" end
  if damage[name] or enemyGroup[name] or name == "qiao__analeptic" then return "damage" end
  return "setup"
end

function M.matchesCuipo(ai, card, index)
  if not index or Cuipo.cardNameLength(card) ~= index then return false end
  if damage[card.name] or enemyGroup[card.name] or card.type == Card.TypeEquip then return true end
  -- Self-targeting cards draw and other harmless uses still get their usual
  -- evaluation below. A no-target card would not emit TargetSpecified.
  local fixed = card:getFixedTargets(ai.player, ai.handler.extra_data)
  return (fixed and table.contains(fixed, ai.player)) or card.name == "qiao__restore_heartland"
    or (card.name == "qiao__iron_chain" and ai.player.chained)
end

function M.play(ai, stage, cuipoIndex, onlyName)
  local candidates = {}
  for _, id in ipairs(ai:getEnabledCards()) do
    local card = Fk:getCardById(id)
    local value = (not onlyName or card.name == onlyName) and M.priority(ai, card)
    if value and (not stage or stageOf(card) == stage) and (not cuipoIndex or M.matchesCuipo(ai, card, cuipoIndex)) then
      local slash = ai.command == "PlayCard" and card.trueName == "slash" and slashAdaptation(ai, card) or nil
      if card.type == Card.TypeTrick and not card:isVirtual() and ai.player:hasShownSkill("qiao__skill_jin076_1")
        and table.contains(ai.player:getPile("$qiao_nu_jinu"), id) then
        value = value + Personality.binaryValue(ai, 0.5, 1)
      end
      table.insert(candidates, { card = card, value = value, keep = Cost.value(ai, id), slash = slash })
    end
  end
  table.sort(candidates, function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    if a.keep ~= b.keep then return a.keep > b.keep end
    return a.card.id < b.card.id
  end)
  local rankedSlash = false
  for _, candidate in ipairs(candidates) do
    local card = candidate.card
    if candidate.slash then
      if not rankedSlash then
        rankedSlash = true
        local reply = playBestSlash(ai, candidates)
        if reply then return reply end
      end
    else
      ai:selectCard(card.id, true)
      local reply = not ai:getSelectedSkill() and playSelected(ai, card)
      if reply then return reply end
      ai:selectCard(card.id, false)
    end
  end
end

function M.guanchao(ai)
  local state = ai.player:getMark("qiao_sp_guanchao-phase")
  if type(state) ~= "table" or state.locked then return end
  local candidates = table.filter(ai:getEnabledCards(), function(id)
    local card = Fk:getCardById(id)
    return card.number > 0 and M.priority(ai, card)
  end)
  table.sort(candidates, function(a, b)
    local first, second = Fk:getCardById(a), Fk:getCardById(b)
    if first.number == second.number then return M.priority(ai, first) > M.priority(ai, second) end
    if state.dir == "inc" then return first.number < second.number end
    return first.number > second.number
  end)
  for _, id in ipairs(candidates) do
    ai:selectCard(id, true)
    local reply = not ai:getSelectedSkill() and playSelected(ai, Fk:getCardById(id))
    if reply then return reply end
    ai:unSelectAllTargets()
    ai:selectCard(id, false)
  end
end

function M.recast(ai, cheap)
  local hand = ai.player:getCardIds("h")
  local rescueChain = cheap and table.find(ai.room:getPresentPlayers(), function(target)
    return target.chained and ai:isFriend(target)
  end)
  local enabled = ai:getEnabledCards()
  table.sort(enabled)
  for _, id in ipairs(enabled) do
    local card = Fk:getCardById(id)
    if table.contains(card.special_skills or {}, "recast") and table.contains(hand, id)
      and (not cheap or (Cost.replacementValue(ai, id) <= 3 and not (rescueChain and card.name == "qiao__iron_chain")))
      and Fk.skills.recast:canUse(ai.player) then
      ai:selectCard(id, true)
      ai.handler:selectSpecialUse("recast")
      if ai:okButtonEnabled() then
        return { card = id, targets = {}, special_skill = "recast" }
      end
      ai:selectCard(id, false)
    end
  end
end

function M.threatenEmperor(ai)
  local player = ai.player
  if not player.faceup or player:getHandcardNum() - 1 > player:getMaxCards()
    or player:isHandAreaSealed() then return end
  local cards = ai:getEnabledCards()
  table.sort(cards)
  for _, id in ipairs(cards) do
    if Fk:getCardById(id).name == "qiao__threaten_emperor"
      and table.find(player:getCardIds("h"), function(other)
        return other ~= id and not player:prohibitDiscard(other) and Cost.value(ai, other) <= 4
      end) then
      ai:selectCard(id, true)
      local reply = selectTargets(ai, function(target) if target == player then return 1 end end)
      if reply then return reply end
      ai:selectCard(id, false)
    end
  end
end

function M.placeBreastplate(ai)
  local name = "qiao__breastplate_place"
  if ai.player:hasEmptyEquipSlot(Card.SubtypeArmor) then return end
  for _, id in ipairs(ai:getEnabledCards()) do
    local card = Fk:getCardById(id)
    if table.contains(card.special_skills or {}, name) and ai.room:getCardArea(id) == Card.PlayerHand then
      ai:selectCard(id, true)
      ai.handler:selectSpecialUse(name)
      local reply = selectTargets(ai, function(target)
        if ai:isFriend(target) and target ~= ai.player and target.hp <= 2 then return 3 - target.hp end
      end)
      if reply then
        reply.special_skill = name
        return reply
      end
      ai:selectCard(id, false)
    end
  end
end

return M
