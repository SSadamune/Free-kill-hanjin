local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Cuipo = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.cuipo"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Unexpectation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.unexpectation"
local SlashDefense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local Judgment = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.judgment"
local Slash = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_supply"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local FactionTricks = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_tricks"
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local MarkerValue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"
local WonderMap = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.wonder_map"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Kongcheng = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.skills.skill_shu004_2"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"

local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"

local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Jin = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local M = {}

-- 只有从单目标变成多目标时才会额外失去原目标的牌效。
function M.darkArmor(use, target)
  local card = use.card
  return (Jin.isDamageCard(card) or card.color == Card.Black and card.type == Card.TypeTrick)
    and Cost.effectable(target, "ziqiao__dark_armor_skill")
    and not SlashDefense.ignoresArmor(use.from, card, use)
end

function M.extraTarget(ai, use, to, evaluate)
  local targets = use.tos or {}
  local function score(target)
    if evaluate then return evaluate(target) end
    return M.scoreTarget(ai, use.card, target, use)
  end
  if #targets > 0 and M.darkArmor(use, to) then return end
  local gain, benefit = score(to)
  if not gain then return end
  local first = targets[1]
  if #targets == 1 and not table.contains(use.nullifiedTargets or {}, first) and M.darkArmor(use, first) then
    local loss, lostBenefit = score(first)
    if loss then
      gain = gain - loss
      if benefit then benefit = benefit - (lostBenefit or 0) end
      if gain <= 0 or benefit and benefit <= 0 then return end
    end
  end
  return gain, benefit
end

local damage = {
  ziqiao__slash = true, ziqiao__fire__slash = true, ziqiao__thunder__slash = true,
  ziqiao__ice__slash = true, ziqiao__unexpectation = true, ziqiao__duel = true,
  ziqiao__drowning = true, ziqiao__fire_attack = true,
}
local enemyPhase = { ziqiao__indulgence = true, ziqiao__supply_shortage = true }
local enemyGroup = {
  ziqiao__archery_attack = true, ziqiao__savage_assault = true, ziqiao__burning_camps = true,
}
local selfBenefit = { ziqiao__foresight = 100, ziqiao__strengthen_state = 100, ziqiao__peach = 95 }

function M.damageOutcome(ai, card, target, use, source, bonus, nature, cooperative)
  if not damage[card.name] and not ai:isEnemy(target) then return end
  if Kongcheng.protectsFrom(target, card) or Protection.cardImmune(ai, target, card) then return end
  source = source or (use and use.from) or ai.player
  if SlashDefense.armorBlocks(source, card, target, use) then return end
  local amount = Damage.cardAmount(card, use, source) + Damage.targetBonus(ai.room, use, target) + (bonus or 0)
  nature = nature or Damage.cardNature(card, use)
  local options = {
    ignoreTargetArmor = SlashDefense.ignoresArmor(source, card, use), source = source, card = card, use = use,
  }
  if not cooperative then options = Damage.attackOptions(ai, target, options) end
  if not options then return end
  local result = Damage.assess(ai, target, amount, nature, options)
  -- 敌方张琪瑛能把普通伤害引向己方连环角色，法箓及本回合已选属性均公开。
  if source == ai.player and nature == fk.NormalDamage and target.chained and card.suit ~= Card.NoSuit then
    for _, owner in ipairs(ai.room:getPresentPlayers()) do
      if ai:isEnemy(owner) and Protection.visible(ai, owner, "ziqiao__skill_qun073_1")
        and table.find(owner:getPile("$ziqiao_falu"), function(id)
          return Fk:getCardById(id, true).suit == card.suit
        end) then
        local used = owner:getTableMark("ziqiao_zhenyi-turn")
        for _, kind in ipairs({fk.FireDamage, fk.ThunderDamage, fk.IceDamage}) do
          if not table.contains(used, kind) then
            local alternative = Damage.assess(ai, target, amount, kind, options)
            if Damage.value(alternative) < Damage.value(result) then result = alternative end
          end
        end
        break
      end
    end
  end
  local huozhong = "ziqiao__skill_han034_1"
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

-- Only voluntary Slash plays can seek cooperation. Keep the actual side
-- for the hit, including damage reactions, propagation and dying risk.
local function cooperativeSlash(ai, card, target, result, response, leiji)
  if result.direct == 0 or result.unsafe or result.propagates then return end
  local remaining = target.hp + target.shield - result.direct - result.directHpLoss
  local hit = result.balance - Health.baseUnit(ai) * math.max(0, 1 / remaining - 0.25)
  local jink = leiji and Judgment.leijiForecast(ai, target) or 0
  if not SlashDefense.jinkArmor(ai.player, card, target, response) then
    jink = jink - Diplomacy.pointsPerCard * Cost.holdRatio
  end
  return SlashDefense.expectedDamage(ai, hit, ai.player, card, target, response, nil, jink)
end

local function expectedHit(ai, card, target, use, source, bonus, nature, plan, needsSupport)
  source = source or (use and use.from) or ai.player
  nature = nature or Damage.cardNature(card, use)
  local leiji = card.trueName == "slash" and Protection.visible(ai, target, "ziqiao__skill_qun010_1")
  local cooperative = plan and ai:isFriend(target) and target ~= source
    and (leiji or Protection.visible(ai, target, "ziqiao__skill_wei013_2"))
  local result = M.damageOutcome(ai, card, target, use, source, bonus, nature, cooperative)
  if not result then return end
  local response = plan and plan.response or use
  if cooperative then
    local value = cooperativeSlash(ai, card, target, result, response, leiji)
    if value and value > 0 then return needsSupport and Personality.binaryValue(ai, 0.35, value) or value end
    return
  end
  local pressure = 0.25 * math.max(0, 5 - target.hp)
  local gain = Damage.worth(result) and Damage.value(result) + pressure or 0
  if plan and nature == fk.IceDamage then
    local removal = Removal.iceValue(ai, target)
    if removal then gain = math.max(gain, removal + pressure) end
  end
  if gain <= 0 then return end
  if leiji and ai:isEnemy(target) then
    gain = SlashDefense.expectedDamage(ai, gain, source, card, target, response, nil, -Judgment.leijiForecast(ai, target))
    if needsSupport then gain = Personality.binaryValue(ai, 0.35, gain) end
  elseif needsSupport then
    gain = Personality.binaryValue(ai, 0.35 * SlashDefense.hitChance(source, card, target, response), gain)
  elseif card.trueName == "unexpectation" then
    gain = Unexpectation.expected(ai, gain, card, target, source, use)
  else
    gain = SlashDefense.expectedDamage(ai, gain, source, card, target, response)
  end
  if Protection.visible(ai, target, "ziqiao__skill_shu061_2")
    and target:getMark(SP.LOST_COUNT_MARK) > 0 then
    gain = Personality.binaryValue(ai, 0.75, gain)
  end
  if Protection.visible(ai, target, "ziqiao__skill_jin061_2")
    and target:usedSkillTimes("ziqiao__skill_jin061_2", Player.HistoryTurn) == 0 then
    local n = target:getHandcardNum() - target.hp
    if n > 0 and result.direct > 0 then
      local price = n * Diplomacy.pointsPerCard + math.max(0, result.direct - 1) * Health.baseUnit(ai)
      if price < gain then gain = Personality.binaryValue(ai, 0.8, price, gain) end
    end
  end
  if gain > 0 then return gain, result end
end

function M.attackValue(ai, card, target, use, source, bonus, nature)
  local gain = expectedHit(ai, card, target, use, source, bonus, nature)
  if gain then return ai:hostileScore(target, gain) end
end

-- For an already chosen target, compare the expected change in damage
-- with the price paid. Subtracting two bounded ranks undervalues bonuses.
function M.attackBenefit(ai, card, target, use, source, bonus, nature)
  local gain = expectedHit(ai, card, target, use, source, bonus, nature)
  if gain then return -ai:attitude(target) * gain end
end

function M.safeDamage(ai, card, target, use, source)
  local result = M.damageOutcome(ai, card, target, use, source)
  return result ~= nil and Damage.worth(result)
end

function M.isHarmful(card)
  local name = card.name
  return damage[name] or Removal.isCard(card) or enemyPhase[name] or enemyGroup[name] or name == "ziqiao__collateral"
end

function M.heartland(ai, extra)
  local player = ai.player
  local boosted = FactionTricks.useConfirmed(extra) and FactionTricks.isConfirmedKingdom(player, "shu")
  local slash, bestValue, bestTarget = Fk:cloneCard("ziqiao__slash"), 0, nil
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
    return M.attackValue(ai, card, target, use)
  elseif Removal.isCard(card) then
    return Removal.effectScore(ai, card, target)
  elseif enemyPhase[name] then
    if name == "ziqiao__supply_shortage" then
      local value = Income.blockDraw(ai, target)
      if value > 0 then return ai:hostileScore(target, value) end
      return
    end
    local value = Diplomacy.pointsPerCard * target:getHandcardNum() * (1 + Personality.resourcePressure(ai))
    return ai:hostileScore(target, value * Delayed.phaseWeight(ai, target))
  elseif name == "ziqiao__restore_heartland" then
    if ai:isFriend(target) then
      local boosted = FactionTricks.isConfirmedKingdom(ai.player, "shu")
        and FactionTricks.isConfirmedKingdom(target, "shu")
      local value = Income.drawValue(ai, target, boosted and 2 or 1)
      if value > 0 then return value end
    end
  elseif name == "ziqiao__iron_chain" then
    if target.chained and ai:isFriend(target) then return 20 - target.hp end
  end
end

function M.dianhouSlashValue(ai, card, target)
  local rank, gross = M.slashPlayValue(ai, card, target)
  if not gross then return end
  local net = gross - MarkerValue.dianhou(ai.room, ai.player)
  if net > 0 then return rank, net end
end

local function slashTargetMatches(ai, card, predicate)
  local player, extra = ai.player, ai.handler.extra_data
  local skill, ids = card:getSkill(player), Card:getIdList(card)
  -- 候选列表不检查〖豹烈〗等技能对首目标的次数限制。
  return table.find(card:getAvailableTargets(player, extra), function(target)
    return skill:targetFilter(player, target, {}, ids, card, extra) and predicate(card, target)
  end) ~= nil
end

local function dianhouSlashMatches(ai, predicate)
  if ai.command ~= "PlayCard" or ai.player:getMark(Dianhou.mark) <= 0
    or not table.contains(ai:getEnabledSkills(), Dianhou.skill) then return false end
  local card = Fk:cloneCard("ziqiao__slash")
  card.skillName = Dianhou.skill
  return slashTargetMatches(ai, card, predicate)
end

function M.hasDianhouSlash(ai)
  return dianhouSlashMatches(ai, function(card, target)
    local boosted = M.attackBenefit(ai, card, target, nil, nil, 1)
    return boosted and boosted > MarkerValue.dianhou(ai.room, ai.player)
  end)
end

local function analepticWorth(ai, analeptic)
  local function gainsEnough(card, target)
    local cost = card.skillName == Dianhou.skill and MarkerValue.dianhou(ai.room, ai.player) or 0
    local before = math.max(0, (M.attackBenefit(ai, card, target) or 0) - cost)
    local after = M.attackBenefit(ai, card, target, nil, nil, 1)
    if not after or after - cost <= before then return false end
    -- Both lines spend the Slash. Only the additional loss is due to wine.
    local ids = Card:getIdList(card)
    local alone = Cost.playCost(ai, ids)
    local together = Cost.playCost(ai, table.connect(ids, { analeptic.id }))
    return after - cost - before >= together - alone
  end
  return table.find(ai:getEnabledCards("slash"), function(id)
    return slashTargetMatches(ai, Fk:getCardById(id), gainsEnough)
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
  if card.name == "ziqiao__linxiao_yuyu" or card.name == "ziqiao__liulongcanjia" then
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

  -- Fire the best available shot first if replacing the weapon would
  -- lose it. The next request can still equip the crossbow afterwards.
  local bestNow = 0
  for _, slashId in ipairs(slashes) do
    local slash = Fk:getCardById(slashId)
    for _, target in ipairs(slash:getAvailableTargets(player)) do
      bestNow = math.max(bestNow, M.attackValue(ai, slash, target) or 0)
    end
  end
  local best, gain, bestRange
  local weapons = player:getEquipments(Card.SubtypeWeapon)
  for index, id in ipairs(weapons) do
    local weapon = player:getVirtualEquip(id) or Fk:getCardById(id)
    if weapon.name ~= "ziqiao__shenshou_sizhao" or player:getMark("ziqiao_shenshou_active-turn") == 0 then
      local count, bestAfter = 0, 0
      for _, slashId in ipairs(slashes) do
        local slash = Fk:getCardById(slashId)
        local skill = slash:getSkill(player)
        local materials = Card:getIdList(slash)
        local excluded = table.connect(materials, { id })
        local value = 0
        for _, target in ipairs(ai.room:getPresentPlayers()) do
          if player:canUseTo(slash, target, { bypass_times = true, bypass_distances = true })
            and not (weapon.trueName == "qinggang_sword" and SlashDefense.armorBlocks(nil, slash, target))
            and (player:inMyAttackRange(target, nil, excluded, nil, slash)
              or (not player:inMyAttackRange(target, nil, materials, nil, slash)
                and skill:withinDistanceLimit(player, true, slash, target))) then
            value = math.max(value, M.attackValue(ai, slash, target) or 0)
          end
        end
        if value > 0 then count, bestAfter = count + 1, math.max(bestAfter, value) end
      end
      local added, range = count - before, weapon:getAttackRange(player)
      if added > 0 and bestAfter >= bestNow and (not gain or added > gain or (added == gain and range < bestRange)) then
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
local function selectTargets(ai, score, extend, card)
  while extend or not ai:okButtonEnabled() do
    local target = M.bestTarget(ai, function(to)
      local selected = ai:getSelectedTargets()
      if card and #selected > 0 then
        return M.extraTarget(ai, {from = ai.player, card = card, tos = selected}, to, score)
      end
      return score(to)
    end)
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
    if value and value >= 0 then return value end
  end
  local fixed = card:getFixedTargets(ai.player, ai.handler.extra_data)
  if fixed then
    if #fixed > 0 and table.every(fixed, function(p) return score(p) ~= nil end) then
      return selectTargets(ai, score)
    end
    return
  end
  local extraSlashTarget = card.trueName == "slash" and ai.player:getMark("ziqiao_wu012_tianyi_win-turn") > 0
  return selectTargets(ai, score, extraSlashTarget, card)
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
  local gain = expectedHit(ai, card, target, nil, ai.player, plan.damage, nature, plan, needsSupport)
  if gain and ai:isFriend(target) then
    return 2 * Health.pointsPerHp * gain / (gain + Health.pointsPerHp), ai:supportScore(target, gain)
  end
  if gain then return ai:hostileScore(target, gain), -ai:attitude(target) * gain end
end

local function extraSlashValue(ai, card, plan, targets)
  if #plan.extraTargets == 0 then return 0, 0 end
  local use = { from = ai.player, card = card, tos = table.simpleClone(targets), extra_data = ai.handler.extra_data }
  local value, benefit = 0, 0
  for _, entry in ipairs(plan.extraTargets) do
    local support = not entry.support or table.find(ai.room:getPresentPlayers(), function(player)
      return player ~= ai.player and ai:isFriend(player) and not player:isKongcheng()
        and not table.contains(use.tos, player)
    end)
    if support then
      local function marginal(target)
        return M.extraTarget(ai, use, target, function(to) return scoreSlash(ai, card, plan, to, entry.support) end)
      end
      local extra, score = M.bestCandidate(ai, ExtraTargets.candidates(ai.room, use, {
        target_condition = entry.condition,
      }), marginal)
      if extra then
        local _, gain = marginal(extra)
        table.insert(use.tos, extra)
        value = value + score
        benefit = benefit + gain
      end
    end
  end
  return value, benefit
end

function M.slashPlayValue(ai, card, target)
  local plan = slashAdaptation(ai, card)
  local rank, benefit = scoreSlash(ai, card, plan, target)
  if rank then
    local extraRank, extraBenefit = extraSlashValue(ai, card, plan, { target })
    return rank + extraRank, benefit + extraBenefit + plan.gain
  end
end

local function attackCost(ai, card)
  local ids = table.filter(Card:getIdList(card), function(id) return ai.room:getCardOwner(id) == ai.player end)
  return math.max(0, Cost.playCost(ai, ids, card.trueName, true))
end

function M.isGroupAttack(card)
  return enemyGroup[card.name]
end

function M.finishingGroup(ai, card)
  local outcome = M.groupOutcome(ai, card)
  if outcome.enemyDying > 0 and Damage.worth(outcome) then
    return Damage.positionValue(ai, outcome) - attackCost(ai, card), outcome
  end
end

function M.finishingAttack(ai, card, target, cost)
  if not damage[card.name] or card.trueName == "drowning" then return end
  if card.trueName == "fire_attack" and fireSuits(ai, card) < 3 then return end
  local plan = card.trueName == "slash" and slashAdaptation(ai, card)
  local gain, hit = expectedHit(ai, card, target, nil, ai.player,
    plan and plan.damage, plan and plan.nature, plan)
  if not gain or not Damage.worth(hit) or hit.enemyDying == 0 then return end
  local value = -ai:attitude(target) * gain
  if card.trueName == "duel" then
    local duel = Damage.duel(ai, target, card, { resolving = true, hitAmount = hit.direct })
    value = math.min(value, duel or 0)
  end
  return value - (cost or attackCost(ai, card)), hit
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
        local _, extra = extraSlashValue(ai, card, plan, selected)
        local value = plan.gain + extra
        if plan.free and allowance and allowance < math.huge then value = value + Health.damage(ai, 0.5) end
        for _, target in ipairs(selected) do
          local _, gain = scoreSlash(ai, card, plan, target)
          value = value + gain
        end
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
  if not effect or effect.card.name ~= "ziqiao__collateral" or not effect.from:isAlive() then return end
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
  if not Diplomacy.canAttack(ai, target) then return end
  local cards = ai:getEnabledCards()
  table.sort(cards)
  for _, id in ipairs(cards) do
    local card = Fk:getCardById(id)
    if card.trueName == "slash" or card.trueName == "duel" or card.name == "ziqiao__unexpectation" then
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
  if #targets > 1 then
    local use = {from = ai.player, card = card, tos = targets}
    targets = table.filter(targets, function(to) return not M.darkArmor(use, to) end)
  end
  return Damage.group(ai, card, targets)
end

function M.selectCollateral(ai, card)
  -- Retry another legal holder if no victim passes the attack checks.
  local rejected = {}
  while true do
    local holder = M.bestTarget(ai, function(target)
      if not rejected[target] and not Protection.youyouCancels(ai, target, card) then
        return ai:hostileScore(target, #target:getEquipments(Card.SubtypeWeapon))
      end
    end)
    if not holder then break end
    ai:selectTarget(holder, true)
    local slash = Fk:cloneCard("ziqiao__slash")
    local reply = selectTargets(ai, function(target)
      return M.attackValue(ai, slash, target, nil, holder)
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
  if canFinish and not require("packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han").holder(ai.room) then
    value = value + Income.unknown(ai, ai.player)
  end
  return value > 0
end

function M.salvationChanges(ai, card)
  local changes, recovering = {}, {}
  for _, target in ipairs(card:getAvailableTargets(ai.player, ai.handler.extra_data)) do
    if Protection.youyouCancels(ai, target, card) then
      changes[target] = Income.drawValue(ai, target, 1)
    elseif not Protection.cardImmune(ai, target, card) then
      changes[target] = Health.recovery(ai, target, 1)
      if changes[target] > 0 then recovering[target] = true end
    end
  end
  return changes, recovering
end

local function playSelected(ai, card)
  local name = card.name
  if name == "ziqiao__imperial_order" and ai:okButtonEnabled() and imperialOrder(ai, card) then return physicalReply(ai) end
  if selfBenefit[name] or name == "ziqiao__analeptic" or card.type == Card.TypeEquip then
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
  elseif name == "ziqiao__god_salvation" then
    if ai.command == "PlayCard" and ai.mem.salvationChecked and not ai:getSelectedSkill() then return end
    local changes = M.salvationChanges(ai, card)
    if Diplomacy.actionScore(ai, changes, -attackCost(ai, card)) > 0
      and ai:okButtonEnabled() then return physicalReply(ai) end
  elseif name == "ziqiao__restore_heartland" or name == "ziqiao__iron_chain" then
    return selectTargets(ai, function(target) return M.scoreTarget(ai, card, target) end, true)
  elseif name == "ziqiao__befriend_attacking" then
    return selectTargets(ai, function(target)
      if not ai:isEnemy(target) or Protection.youyouCancels(ai, target, card) then return end
      local gains = Income.befriendChanges(ai, ai.player, { target })
      local value = Diplomacy.actionScore(ai, gains, -attackCost(ai, card))
      if value > 0 then return value end
    end)
  elseif name == "ziqiao__collateral" then
    return M.selectCollateral(ai, card)
  end
end

function M.priority(ai, card)
  if selfBenefit[card.name] then
    if card.name == "ziqiao__peach" then
      return Health.spendPeach(ai, card) and selfBenefit[card.name] or nil
    end
    local value = Income.unknown(ai, ai.player)
    if value > 0 then return selfBenefit[card.name] + value end
  end
  if card.type == Card.TypeEquip and card.name:startsWith("ziqiao__") then
    local player = ai.player
    if emptySlot(player, card) then return 85 end
    if card.name == "ziqiao__crossbow" and ai.command == "PlayCard" then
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
  if name == "ziqiao__imperial_order" then return 70 end
  if name == "ziqiao__restore_heartland" then return 90 end
  if name == "ziqiao__analeptic" and ai.command == "PlayCard" and analepticWorth(ai, card) then return 65 end
  if name == "ziqiao__fire_attack" and fireSuits(ai, card) < 3 then return end
  if name == "ziqiao__befriend_attacking" then return 80 end
  if name == "ziqiao__iron_chain" or name == "ziqiao__god_salvation" then return 75 end
  if Removal.isCard(card) or enemyPhase[name] or name == "ziqiao__collateral" then return 70 end
  if damage[name] or enemyGroup[name] then return 60 end
end

function M.stageOf(card)
  local name = card.name
  if name == "ziqiao__foresight" or name == "ziqiao__strengthen_state"
    or name == "ziqiao__restore_heartland" or name == "ziqiao__befriend_attacking" then return "draw" end
  if name == "ziqiao__god_salvation" or name == "ziqiao__iron_chain" then return "support" end
  if Removal.isCard(card) or name == "ziqiao__collateral" then return "disrupt" end
  if enemyPhase[name] then return "delayed" end
  if damage[name] or enemyGroup[name] or name == "ziqiao__analeptic" then return "damage" end
  return "setup"
end

-- The caller constructs the skill reply after the normal card policy selects targets.
function M.selectForSkill(ai, card)
  if card.type == Card.TypeEquip then
    local payments = WonderMap.entryDiscards(ai.player, card)
    local price = Cost.entryDiscardCost(ai, card, payments)
    if price and price >= Cost.equippedBase then return false end
  end
  return playSelected(ai, card) ~= nil
end

function M.matchesCuipo(ai, card, index)
  if not index or Cuipo.cardNameLength(card) ~= index then return false end
  if damage[card.name] or enemyGroup[card.name] or card.type == Card.TypeEquip then return true end
  -- Self-targeting cards draw and other harmless uses still get their usual
  -- evaluation below. A no-target card would not emit TargetSpecified.
  local fixed = card:getFixedTargets(ai.player, ai.handler.extra_data)
  return (fixed and table.contains(fixed, ai.player)) or card.name == "ziqiao__restore_heartland"
    or (card.name == "ziqiao__iron_chain" and ai.player.chained)
end

-- 面对敌方应验，同等用途优先用本阶段新摸的牌。只查看自己的摸牌记录。
local function unseenDraws(ai)
  if ai.command ~= "PlayCard" or not table.find(ai.room:getOtherPlayers(ai.player), function(other)
    return other:getMark("ziqiao_yingyan_target-turn") == ai.player.id
      and other:getMark("ziqiao_yingyan_count-turn") < 5 and ai:isEnemy(other)
  end) then return end
  local fresh = {}
  ai.room.logic:getEventsOfScope(GameEvent.MoveCards, 1, function(e)
    for _, move in ipairs(e.data) do
      if move.to == ai.player and move.toArea == Card.PlayerHand and move.moveReason == fk.ReasonDraw then
        for _, info in ipairs(move.moveInfo) do fresh[info.cardId] = true end
      end
    end
    return false
  end, Player.HistoryPhase)
  return fresh
end

function M.play(ai, stage, cuipoIndex, onlyName)
  local candidates = {}
  for _, id in ipairs(ai:getEnabledCards()) do
    local card = Fk:getCardById(id)
    local value = (not onlyName or card.name == onlyName) and M.priority(ai, card)
    if value and (not stage or M.stageOf(card) == stage) and (not cuipoIndex or M.matchesCuipo(ai, card, cuipoIndex)) then
      local slash = ai.command == "PlayCard" and card.trueName == "slash" and slashAdaptation(ai, card) or nil
      if card.type == Card.TypeTrick and not card:isVirtual() and ai.player:hasShownSkill("ziqiao__skill_jin076_1")
        and table.contains(ai.player:getPile("$ziqiao_nu_jinu"), id) then
        value = value + Personality.binaryValue(ai, 0.5, 1)
      end
      table.insert(candidates, { card = card, value = value, keep = Cost.value(ai, id), slash = slash })
    end
  end
  local fresh = #candidates > 1 and unseenDraws(ai)
  table.sort(candidates, function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    if fresh and fresh[a.card.id] ~= fresh[b.card.id] then return fresh[a.card.id] == true end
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
      if reply and ai.command == "PlayCard" and stage == "setup" and card.type == Card.TypeEquip then
        local payments = WonderMap.entryDiscards(ai.player, card)
        local price = Cost.entryDiscardCost(ai, card, payments)
        if price then
          -- Reserve the legal reply only for this request. Try productive
          -- uses of the prospective payment first, even when it would expire.
          if price < Cost.equippedBase and not ai.mem.paidEquipment then ai.mem.paidEquipment = reply end
          reply = nil
          ai:unSelectAllTargets()
        end
      end
      if reply then return reply end
      ai:selectCard(card.id, false)
    end
  end
end

function M.guanchao(ai)
  local state = ai.player:getMark("ziqiao_sp_guanchao-phase")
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
      and (not cheap or (Cost.replacementValue(ai, id) <= 3 and not (rescueChain and card.name == "ziqiao__iron_chain")))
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
    if Fk:getCardById(id).name == "ziqiao__threaten_emperor"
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
  local name = "ziqiao__breastplate_place"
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
