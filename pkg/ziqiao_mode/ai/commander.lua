local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local LimitedUses = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.limited_skill_uses"
local RoleSources = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_sources"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Retinue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.retinue_value"
local Skills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Sources = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"
local Retinues = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local StandardRetinue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.standard_retinue"
local ViewAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.view_as"
local Zongheng = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.zongheng_triggers"

local M = {}
local stages = { slash = "damage", duel = "damage", drowning = "damage", fire_attack = "damage",
  unexpectation = "damage", analeptic = "damage", iron_chain = "support", lure_tiger = "disrupt",
  chasing_near = "disrupt", snatch = "disrupt", collateral = "disrupt" }

local BASE_PRICE = 0.5
-- A persistent main skill is worth at least two unknown cards; a one-shot
-- limited skill is slightly cheaper. Income.unknown may be zero when the hand is
-- sealed or cut by an indulgence, so keep the ordinary card baseline as a floor.
local PERSISTENT_CARDS = 2.4
local LIMITED_CARDS = 2.2
local INCOME_CARDS = 0.3
local RESPONSE_CARDS = 0.25
-- Sorted skills lose marginal value quickly: one card cannot cash every skill
-- as if each were the only skill on it.
local MARGINAL = { 1, 0.55, 0.3, 0.15 }
local CARD_VALUE_FLOOR = 3
local COMMANDER_PREMIUM = 0.5

-- Verified face values of skills that only harm their holder. Do not infer this
-- from effect animations or skill names; mixed skills keep their normal value.
local NEGATIVE_SKILLS = {
  ziqiao__skill_qun006_3 = true, -- 崩坏：失去体力或体力上限
}

local function sourceHolds(player, sourceName, skill)
  local source = Fk.skills[sourceName]
  return source ~= nil and table.contains(player.derivative_skills[source] or {}, skill)
end

-- A character-independent source survives removing a general card. Card-attached
-- grants and printed card roots are not such a source: their survival is decided
-- by the other position's actual history key below.
local function survivesElsewhere(player, name)
  local skill = Fk.skills[name]
  if not skill then return false end
  if table.contains(player:getTableMark("ExtraAttachedSkills"), name) then return true end
  if sourceHolds(player, RoleSources.DIRECT, skill) then return true end
  if sourceHolds(player, Retinues.SOURCE_SKILL, skill) then return true end
  local skeleton = skill:getSkeleton()
  if skeleton and skeleton.attached_equip then
    for _, owned in ipairs(player.player_skills) do
      if owned.name == name then return true end
    end
  end
  return false
end

-- Base the cost on the actual independent history keys of this pair. A same
-- original name on the other position is excluded only when it has the same key
-- (not independently counted). Limited use is read from the same key, so one
-- copy's history cannot erase the other copy's unused instance.
local function lostSkills(ai, deputy)
  local player, room = ai.player, ai.room
  local own = Exchange.positionSkillKeys(room, player, deputy, false)
  local other = Exchange.positionSkillKeys(room, player, not deputy, false)
  local lost = {}
  for history, name in pairs(own) do
    if not other[history] and not survivesElsewhere(player, history) then
      lost[history] = name
    end
  end
  return lost
end

-- Value reusable features separately instead of counting tags: income, public
-- reactions, extra responses and dying protection. Mixed effects keep the
-- ordinary base; only the verified negative table above is waived.
local function skillValue(ai, player, name, skill, card)
  local cards = skill:hasTag(Skill.Limited) and LIMITED_CARDS or PERSISTENT_CARDS
  cards = cards + INCOME_CARDS * (Skills.incomeAffinity[name] or 0)
  local reaction = Skills.recoveryReactions[name]
  if reaction then cards = cards + RESPONSE_CARDS * (reaction.value or 1) end
  if Skills.extraJink[name] then cards = cards + RESPONSE_CARDS end
  local value = cards * card
  if player.hp <= 2 then
    local survival = Skills.dyingProtection[name]
    if survival then value = value + survival(player, ai) end
  end
  return value
end

-- Keep the option of borrowing a commander later, as well as the card-bound
-- skills that disappear with this general. The robot knows its own pair.
local function positionPrice(ai, deputy)
  local player = ai.player
  local general = Exchange.actualGeneral(player, deputy)
  local card = math.max(Income.unknown(ai, player), CARD_VALUE_FLOOR)
  local values = {}
  for history, name in pairs(lostSkills(ai, deputy)) do
    local skill = Fk.skills[name]
    if skill and not NEGATIVE_SKILLS[name] and not (skill:hasTag(Skill.Limited) and LimitedUses.hasUsed(player, history)) then
      table.insert(values, skillValue(ai, player, name, skill, card))
    end
  end
  table.sort(values, function(first, second) return first > second end)
  local value = BASE_PRICE
  for index, loss in ipairs(values) do
    value = value + loss * MARGINAL[math.min(index, #MARGINAL)]
  end
  local source = C.source(ai.room, general)
  if source and C.sourceAuthorizedFor(ai.room, source, ai.player) then
    value = value + COMMANDER_PREMIUM
  end
  return value
end

M.positionPrice = positionPrice

-- 暗置只持续到下回合。按实际被收起的技能和当前可兑现的收益计价，
-- 不收取永久移除武将牌的基础代价和统领溢价。
function M.hidePrice(ai, deputy, opportunities)
  local p, total = ai.player, 0
  local card = math.max(Income.unknown(ai, p), CARD_VALUE_FLOOR)
  for history, name in pairs(lostSkills(ai, deputy)) do
    local skill = Fk.skills[history]
    if skill and p:hasShownSkill(history) and not NEGATIVE_SKILLS[name]
      and not (skill:hasTag(Skill.Limited) and LimitedUses.hasUsed(p, history)) then
      local value = skillValue(ai, p, name, skill, card) / 5
      if opportunities[name] ~= nil then value = opportunities[name] end
      if p.hp <= 2 and Skills.dyingProtection[name] then
        value = math.max(value, Skills.dyingProtection[name](p, ai) * card)
      end
      total = total + value
    end
  end
  return total
end

function M.costChoice(ai, data)
  if data[5] == "heg__nullification" and data[6] == "#hegN-ask" then
    local current = ai.room.logic:getCurrentEvent()
    local event = current and current:findParent(GameEvent.UseCard, true)
    local effect = event and event.data.responseToEvent
    local single = Nullification.threat(ai, effect)
    local all = Nullification.threat(ai, effect, nil, true)
    local prefix = all > single and "hegN-all" or "hegN-single"
    local pick = table.find(data[1], function(choice) return choice:startsWith(prefix) end)
    return pick and { pick }
  end
  if data[5] ~= C.ABILITY_SKILL then return end
  local choice = Requests.bestCard(data[1], function(option)
    if option == "mainGeneral" or option == "deputyGeneral" then
      return -positionPrice(ai, option == "deputyGeneral")
    end
  end)
  return choice and { choice }
end

function M.retinueChoice(ai, data)
  if data[6] == "#ziqiao_commander_choose_retinue" then
    local name = Retinue.best(ai, data[1])
    return name and { name }
  end
end

local chuanxin = "ziqiao__skill_qun024_1"

function M.chuanxinInvoke(ai, data)
  if data[1] ~= chuanxin then return end
  local frame = Requests.context(ai, chuanxin)
  return frame and frame.data and ai:isEnemy(frame.data.to) or false
end

function M.chuanxinChoice(ai, data)
  if data[5] ~= chuanxin then return end
  if data[6] == "#ziqiao__skill_qun024_1-choose" then
    local offered = {}
    for general in pairs(C.retinues) do
      if table.contains(data[1], Sources.skillFor(general)) then table.insert(offered, general) end
    end
    table.sort(offered)
    local best = Retinue.best(ai, offered)
    return best and { Sources.skillFor(best) } or {}
  elseif data[6] == "#ziqiao__skill_qun024_1-change" then
    local event, context = Requests.context(ai, chuanxin)
    local picked = context and context.cost_data and context.cost_data.general
    if not picked or not event or not event.data then return end
    local _, reward = Retinue.best(ai, { picked })
    local damage = event.data
    local after = Health.harm(ai, ai.player, damage.damage + 1)
    local before = Health.harm(ai, ai.player, damage.damage)
    return { reward + after - before > positionPrice(ai, true) and "change" or "refuse" }
  end
end

local function fireAttack(ai, target, harm)
  local suits = {}
  for _, id in ipairs(ai.player:getCardIds("h")) do
    if not ai.player:prohibitDiscard(id) then
      local suit = Fk:getCardById(id).suit
      suits[suit] = math.max(suits[suit] or 0, harm - Cost.value(ai, id))
    end
  end
  local outcomes = {}
  local hidden = 0
  for _, id in ipairs(target:getCardIds("h")) do
    if ai.player:cardVisible(id, nil, true) then
      table.insert(outcomes, suits[Fk:getCardById(id).suit] or 0)
    else
      hidden = hidden + 1
    end
  end
  -- The defender chooses the revealed card. More unknown cards make a
  -- mismatch more likely. Integrate the minimum over their possible suits.
  local values = { suits[Card.Spade] or 0, suits[Card.Heart] or 0, suits[Card.Club] or 0, suits[Card.Diamond] or 0 }
  table.sort(values)
  local ceiling = #outcomes > 0 and math.min(table.unpack(outcomes)) or math.huge
  if hidden == 0 then return #outcomes > 0 and ceiling or 0 end
  local value = 0
  for i, v in ipairs(values) do
    value = value + math.min(v, ceiling) * (((5 - i) / 4) ^ hidden - ((4 - i) / 4) ^ hidden)
  end
  return value
end

local function targetValue(ai, card, target)
  if Protection.youyouCancels(ai, target, card) then
    return Diplomacy.resourceScore(ai, target, Income.drawValue(ai, target, 1))
  end
  local name = card.trueName
  if name == "slash" then
    local rank, benefit = Cards.slashPlayValue(ai, card, target)
    return benefit, rank
  end
  if name == "lure_tiger" then return Zongheng.lureValue(ai, target) end
  if name == "iron_chain" then
    if ai:isFriend(target) and target.chained then return 2 + (target.hp <= 2 and 2 or 0) end
    if ai:isEnemy(target) and not target.chained then
      local others = ai.room:getPresentPlayers()
      if table.find(others, function(p) return p.chained and ai:isFriend(p) end) then return end
      return table.find(others, function(p) return p ~= target and p.chained and ai:isEnemy(p) end) and 3 or 1
    end
    return
  end
  local value = Cards.scoreTarget(ai, card, target)
  if not value then return end
  if name == "fire_attack" then return fireAttack(ai, target, value) end
  if name == "duel" then
    if ai:isEnemy(target) then return StandardRetinue.duelValue(ai, target) end
    local own = #table.filter(ai.player:getHandlyIds(), function(id) return Fk:getCardById(id).trueName == "slash" end)
    local chance = 0.8 ^ math.max(0, target:getHandcardNum() - own)
    return Personality.binaryValue(ai, chance, value, -Health.selfLoss(ai, 1))
  end
  if name == "drowning" then
    local gear = 0
    for _, id in ipairs(target:getCardIds("e")) do gear = gear + Cost.value(ai, id) - Income.equipmentLossDraw(ai, target) end
    return math.min(value, gear)
  end
  return value
end

local function collateral(ai, from, victim)
  if not ai:isEnemy(from) then return end
  local weapons = from:getEquipments(Card.SubtypeWeapon)
  local _, loss = Requests.bestCard(weapons, function(id) return -Cost.value(ai, id) end)
  if not loss then return end
  local gain = -loss + Income.unknown(ai, ai.player)
  if not victim then return gain end
  local harm = Cards.attackValue(ai, Fk:cloneCard("ziqiao__slash"), victim, nil, from)
  if harm then return math.min(gain, harm) end
end

-- Get a native, payable selection. Score the complete list, including the two
-- distinct roles of Collateral. Cost validation is shared with before_use.
local function sourceReply(ai, entry, card, price, reward, responseValue, baseline, nationalValue)
  local general = C.parseEntryKey(entry.key)
  local source = general and C.source(ai.room, general) or nil
  if not source or not C.sourceAuthorizedFor(ai.room, source, ai.player) then return end
  local costs = C.costCandidates(ai.player, source)
  local best, bestScore, bestRank
  local function consider(value, rank)
    if not value or value <= 0 then return end
    local score = value + reward - (entry.limited and 1 or 0) - (baseline or 0)
    local reply = Requests.reply(ai)
    if reply == "" then return end
    local use = { from = ai.player, card = card, tos = ai:getSelectedTargets(), extra_data = ai.handler.extra_data }
    for _, deputy in ipairs(costs) do
      local net = score - price[deputy]
      local better = not bestRank or (rank or net) > bestRank
        or ((rank or net) == bestRank and net > bestScore)
      if net > 0 and better and C.checkCost(ai.player, deputy, function()
        return C.validUse(ai.room, ai.player, use, nil, true)
      end) then best, bestScore, bestRank = reply, net, rank or net end
    end
  end
  if card.is_passive or card.trueName == "analeptic" then
    local value = responseValue
    if card.name == "ziqiao__guozhan__nullification" and nationalValue then
      value = math.max(value or 0, nationalValue)
    end
    if card.trueName == "nullification" and (value or 0) <= Nullification.minimumThreat then return end
    if not value and card.trueName == "analeptic" and (ai.player.drank or 0) == 0 then value = ViewAs.wineGain(ai) end
    consider(value)
  else
    local fixed = card:getFixedTargets(ai.player, ai.handler.extra_data)
    if fixed and ai:okButtonEnabled() then
      local value = 0
      for _, target in ipairs(fixed) do
        local gain = targetValue(ai, card, target)
        if not gain or gain <= 0 then return end
        value = value + gain
      end
      consider(value)
    else
      local pair = card.trueName == "collateral"
      for _, target in ipairs(ai:getEnabledTargets()) do
        local value, rank
        if pair then value = collateral(ai, target) else value, rank = targetValue(ai, card, target) end
        if value and value > 0 then
          ai:selectTarget(target, true)
          consider(value, rank)
          if pair or card.trueName == "iron_chain" or card.trueName == "lure_tiger" then
            local nextTarget, gain = Cards.bestTarget(ai, function(to)
              if to == target then return end
              if pair then return collateral(ai, target, to) end
              return targetValue(ai, card, to)
            end)
            if nextTarget and gain > 0 then
              ai:selectTarget(nextTarget, true)
              consider(pair and gain or value + gain)
            end
          end
          ai:unSelectAllTargets()
        end
      end
    end
  end
  return best, bestScore
end

function M.use(ai, stage, responseValue, ordinarySlash, nationalValue)
  if stage and stage ~= "damage" and stage ~= "disrupt" and stage ~= "support" then return end
  if not C.hasAvailableMark(ai.player) or not table.contains(ai:getEnabledSkills(), C.ABILITY_SKILL) then return end
  local entries = C.availableSourceEntries(ai.player)
  local matching = table.filter(entries, function(entry)
    local _, cardName = C.parseEntryKey(entry.key)
    local proto = cardName and Fk.all_card_types[cardName] or nil
    local name = proto and proto.trueName or nil
    return not stage or stages[name] == stage
  end)
  if #matching == 0 then return end
  local _, reward = Retinue.best(ai, C.availableRetinues(ai.room, C.factionOf(ai.player)))
  local prices = { [false] = positionPrice(ai, false), [true] = positionPrice(ai, true) }
  if responseValue and responseValue > 0 then
    local effect = Damage.effect(ai, ai.player)
    local lethal = ai.player.hp <= 0
    if not lethal and effect and effect.card and effect.card.is_damage_card then
      local outcome = Damage.incoming(ai, effect, ai.player)
      lethal = math.max(0, outcome.direct - ai.player.shield) + outcome.directHpLoss >= ai.player.hp
    end
    -- Preserving the pair matters less when the alternative is entering dying.
    if lethal then
      for deputy, price in pairs(prices) do prices[deputy] = 0.4 * price end
    end
  end
  local best, score
  ai:selectSkill(C.ABILITY_SKILL, true)
  for _, entry in ipairs(matching) do
    local general = C.parseEntryKey(entry.key)
    ai.handler:updateInteraction(entry.key)
    local card = ai.handler:getUsingCard()
    if card and card:getMark(C.CARD_SOURCE_MARK) == general then
      local reply, net = sourceReply(ai, entry, card, prices, reward, responseValue,
        ordinarySlash and card.trueName ~= "analeptic" and ordinarySlash or nil, nationalValue)
      if net and (not score or net > score) then best, score = reply, net end
    end
  end
  ai:unSelectAll()
  return best
end

return M
