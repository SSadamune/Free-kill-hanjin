local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local SlashDefense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Opportunity = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_opportunity"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Reactions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_reactions"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Judgment = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.judgment"
local Chain = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_chain"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local EffectChoice = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.effect_choice"
local Tianxiang = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.skills.skill_wu011_1"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Heg = require "packages.hegemony.util"

local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"
local Fangzhu = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.fangzhu"

local M = {}

function M.beigeValue(ai, damage, payment)
  local target, source = damage.to, damage.from
  local heart = Diplomacy.resourceScore(ai, target, Health.recovery(ai, target, 1))
  local diamond = Diplomacy.resourceScore(ai, target, Income.drawValue(ai, target, 2))
  local club, spade = 0, 0
  if source and Diplomacy.sideValue(ai, source) ~= 0 then
    local excluded = source == ai.player and payment or nil
    club = Diplomacy.resourceScore(ai, source, -Removal.discardLoss(ai, source, 2, excluded))
    if source.faceup then
      local hand = source:getHandcardNum()
      if excluded and ai.room:getCardArea(excluded) == Card.PlayerHand then hand = hand - 1 end
      local play = 2 + 0.5 * math.min(4, hand)
      play = play * Delayed.playReadiness(ai, source)
      spade = Diplomacy.resourceScore(ai, source, -(Income.drawPhaseCount(ai, source) * Income.unknown(ai, source) + play))
    end
  end
  local hongyan = "ziqiao__skill_wu011_2"
  if (target == ai.player or target:hasShownSkill(hongyan)) and Cost.effectable(target, hongyan) then
    spade = heart
  end
  return Personality.uniformValue(ai, { heart, diamond, club, spade })
end

local function killSettlement(ai, source, victim)
  if not source or source == victim or source.dead then return 0 end
  local sign = ai:isFriend(source) and 1 or (ai:isEnemy(source) and -1 or 0)
  if sign == 0 then return 0 end
  local faction = Diplomacy.publicFaction(source)
  if source:getMark("ziqiao_jin017_2_cruise") > 0 then return Diplomacy.resourceScore(ai, source, Income.drawValue(ai, source, 3)) end
  if not faction then return 0 end
  if Heg.compareKingdomWith(source, victim) then
    local hand = 0
    if source == ai.player then
      for _, id in ipairs(source:getCardIds("h")) do hand = hand + Cost.value(ai, id) end
    else
      hand = source:getHandcardNum() * Income.unknown(ai, source)
    end
    return Diplomacy.resourceScore(ai, source, -(hand + #source:getCardIds("e") * 4))
  end
  local count = 1
  if faction == source then
    count = 3
  else
    local victimFaction = Diplomacy.publicFaction(victim)
    if victimFaction then
      for _, other in ipairs(ai.room.alive_players) do
        if other ~= victim and Diplomacy.publicFaction(other) == victimFaction then count = count + 1 end
      end
    end
  end
  return Diplomacy.resourceScore(ai, source, Income.drawValue(ai, source, count * (1 + (ai.room:getBanner("additional_reward") or 0))))
end

local function tianxiangResult(ai, damage, target, card, option)
  if option == "#ziqiao__skill_wu011_1-losehp" then
    local loss = Health.harm(ai, target, 0, 1)
    local gift = card and target.hp > 1 and Cost.gainValue(ai, target, card) or 0
    if Diplomacy.sideValue(ai, target) == 0 then return -loss - gift end
    return Diplomacy.resourceScore(ai, target, gift - loss)
  end
  local outcome = Damage.assess(ai, target, 1, fk.NormalDamage, { source = damage.from })
  local damageHp = math.max(0, outcome.direct - target.shield)
  local hpLost = damageHp + outcome.directHpLoss
  local draw = hpLost < target.hp and math.min(5, target:getLostHp() + hpLost) * Income.unknown(ai, target) or 0
  local settlement = damageHp > 0 and damageHp >= target.hp and killSettlement(ai, damage.from, target) or 0
  local changes = { [target] = draw }
  local own = Damage.addPositionChanges(outcome, changes, 1)
  return Diplomacy.actionScore(ai, changes, own) + settlement
end

function M.tianxiangPayment(ai, damage)
  local outcome = Damage.assess(ai, ai.player, damage.damage, damage.damageType or fk.NormalDamage, {
    source = damage.from, card = damage.card, alreadyChained = damage.chain, resolvedAmount = true,
  })
  local lethal = math.max(0, outcome.direct - ai.player.shield) >= ai.player.hp
  local prevention = -Damage.positionValue(ai, outcome) - (lethal and killSettlement(ai, damage.from, ai.player) or 0)
  local targets = table.filter(ai.room:getPresentPlayers(), function(target) return target ~= ai.player end)
  local choices = Tianxiang.availableOptions(ai.player, damage)
  return Requests.bestCard(ai:getEnabledCards(), function(id)
    local best = 0
    local card = Fk:getCardById(id)
    local cost = Cost.value(ai, id)
    if ai.room:getCardArea(id) == Card.PlayerEquip then cost = cost - Income.equipmentLossDraw(ai, ai.player) end
    for _, target in ipairs(targets) do
      for _, option in ipairs(choices) do
        best = math.max(best, prevention - cost + tianxiangResult(ai, damage, target, card, option))
      end
    end
    if best > 0 then return best end
  end)
end

function M.tianxiangChoice(ai, damage, target, cardId, choices)
  local best, value
  local card = ai.room:getCardArea(cardId) == Card.DiscardPile and Fk:getCardById(cardId)
  for _, option in ipairs(choices or Tianxiang.availableOptions(ai.player, damage)) do
    local score = tianxiangResult(ai, damage, target, card, option)
    if not value or score > value then best, value = option, score end
  end
  return best, value
end

local function playerAt(ai, fields, index)
  local id = tonumber(fields[index])
  return id and ai.room:getPlayerById(id)
end

local function currentData(ai)
  local frame = Selection.currentCost(ai.player)
  return frame and frame.data
end

function M.xingtuPayment(ai, ids)
  return Requests.bestCard(ids, function(id)
    if Fk:getCardById(id).type ~= Card.TypeEquip then return end
    local equipped = ai.room:getCardArea(id) == Card.PlayerEquip
    local replacement = equipped and Income.equipmentLossDraw(ai, ai.player) or 0
    return replacement - Cost.value(ai, id)
  end)
end

function M.xingtuTarget(ai, target)
  if ai:isFriend(target) then
    local peach = Fk:cloneCard("ziqiao__peach")
    local healing = Health.recovery(ai, target, 1)
    if healing > 0 and not ai.player:prohibitUse(peach) and not ai.player:isProhibited(target, peach) then
      return healing
    end
  end
end

function M.luoyiValue(ai)
  local player = ai.player
  if not player:canSkip(Player.Play) or player:getMark("ziqiao_wei005_luoyi-turn") > 0 then return 0 end
  local best = 0
  for _, id in ipairs(player:getCardIds("h")) do
    local card = Fk:getCardById(id)
    if card.trueName == "slash" or card.trueName == "duel" then
      for _, target in ipairs(card:getAvailableTargets(player)) do
        local before = Cards.attackBenefit(ai, card, target) or 0
        local after = Cards.attackBenefit(ai, card, target, nil, nil, 1) or 0
        best = math.max(best, after - before)
      end
    end
  end
  return best
end

function M.invoke(ai, original, fields)
  local key, player = fields[1], ai.player
  if original == "ziqiao__skill_shu007_1" then return true end -- 集智没有自定义提示
  if key == "#ziqiao__skill_shu004_1-invoke" or key == "#ziqiao__skill_wei017_1-invoke" then
    return ai.room.current == player and #player:getCardIds("j") == 0
  end
  if key == "#ziqiao__skill_em_shu001_3-invoke" or key == "#ziqiao__skill_shu010_2-invoke" then
    return player.hp <= 0 and Health.canRecover(player) and #Health.selfRescueCards(player) < 1 - player.hp
  end
  if original == "ziqiao__skill_wu013_1" and key == "" then
    return player.hp <= 0 and #Health.selfRescueCards(player) < 1 - player.hp
  end
  if key == "#ziqiao__skill_em_shu001_3-draw" then return true end
  if key == "#ziqiao__skill_shu018b_2-invoke" then
    local target = playerAt(ai, fields, 3)
    return ai:isFriend(target) and Income.unknown(ai, target) > 0
  end
  if key == "#ziqiao__skill_shu002_1-invoke" then
    return Cards.safeDamage(ai, Fk:cloneCard("ziqiao__drowning"), playerAt(ai, fields, 2))
  end
  if key == "#ziqiao__skill_jin001_1-invoke" then
    local target = playerAt(ai, fields, 3)
    return ai:isEnemy(target) and not target:hasSkill("ziqiao__skill_wu008_2")
  end
  if key == "#ziqiao__skill_jin002_2-invoke" then
    local damage = currentData(ai)
    local to = damage and damage.to
    if not ai:isEnemy(to) or damage.chain then return false end
    local amount = damage.damage
    if amount >= to.hp + to.shield then return false end
    local options = { source = damage.from, card = damage.card }
    local before = Damage.assess(ai, to, amount, damage.damageType, options)
    local after = Damage.assess(ai, to, amount * 2, damage.damageType, options)
    if not Damage.worth(after) then return false end
    local best = 0
    for _, enemy in ipairs(ai.room:getPresentPlayers()) do
      if ai:isEnemy(enemy) and enemy.hp >= player.hp then
        local endurance = enemy.hp + enemy.shield
        if endurance >= 2 then
          local hit = math.min(2, endurance - 1)
          local doubled = Damage.assess(ai, enemy, 2 * hit, fk.NormalDamage, { source = player })
          local originalHit = Damage.assess(ai, enemy, hit, fk.NormalDamage, { source = player })
          if Damage.worth(doubled) then
            local value = Damage.positionValue(ai, doubled) - Damage.positionValue(ai, originalHit)
            best = math.max(best, value)
          end
        end
      end
    end
    return Opportunity.worth(ai, Damage.positionValue(ai, after) - Damage.positionValue(ai, before), {
      { value = best, chance = Opportunity.nextTurnChance(ai, 0.72) },
    })
  end
  if key == "#ziqiao__skill_jin009_1-invoke" then
    local suit = tonumber(fields[2])
    local use = currentData(ai)
    if not use or not use.card or not suit then return false end
    local used = Card:getIdList(use.card)
    return not table.find(player:getCardIds("h"), function(id)
      return not table.contains(used, id) and Fk:getCardById(id).suit == suit
    end)
  end
  if key == "#ziqiao__skill_jin003_1-invoke" then
    local suits = {}
    for _, id in ipairs(player:getCardIds("h")) do
      local suit = Fk:getCardById(id).suit
      suits[suit] = (suits[suit] or 0) + 1
    end
    return table.find(player:getCardIds("h"), function(id)
      local card = Fk:getCardById(id)
      return card.suit ~= Card.NoSuit and suits[card.suit] == 1 and player:canUse(card)
        and (player.hp > 2 or player:getHandcardNum() <= 2)
    end) ~= nil
  end
  if key == "#ziqiao__skill_wu020_1-invoke" then
    local target = playerAt(ai, fields, 3)
    return ai:isFriend(target) and Income.unknown(ai, target) > 0
  end
  if key == "#ziqiao__skill_wu014_1-invoke" then
    local draw = currentData(ai)
    if not draw or type(draw.n) ~= "number" then return false end
    local pending = draw.__ziqiao_haoshi_pending_count or 0
    local yingzi = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills").shownCount(
      player, "ziqiao__skill_wu005_1")
    for _, effect in ipairs(draw.ziqiaoPortraitDrawEffects or {}) do
      if effect.source == "ziqiao__skill_wu005_1" then yingzi = yingzi - 1 end
    end
    return Income.haoshiGain(ai, player, draw.n + math.max(0, yingzi), pending) > 0
  end
  if key == "#ziqiao__skill_wu003_3-invoke" then
    return not Cost.effectable(player, "ziqiao__skill_wu005_1")
      and not (player:getHandcardNum() <= 1 and Cost.effectable(player, "ziqiao__skill_wu014_1"))
  end
  if key == "#ziqiao__skill_shu011_3-view" then
    return ai:isEnemy(ai.room.current) and not ai.room.current:isKongcheng()
  end
  if key == "#ziqiao__skill_wei006_2-invoke" then
    local score = M.targetScore(ai, "#ziqiao__skill_wei006_2-give")
    return table.find(ai.room:getPresentPlayers(), function(target) return score(target) ~= nil end) ~= nil
  end
  if key == "#ziqiao__skill_em_qun010_2-invoke" then
    return ai.room.current == player and player.phase < Player.Draw and #player:getCardIds("j") == 0
  end
  if key == "#ziqiao__skill_qun006_1-invoke" then
    local gains = false
    for _, other in ipairs(ai.room:getOtherPlayers(player, false)) do
      if #other:getCardIds("hej") > 0 then
        if not Removal.pick(ai, other, "hej", true) then return false end
        gains = true
      end
    end
    return gains
  end
  if key == "#ziqiao__skill_wei014_2-invoke" then
    local score = M.targetScore(ai, key)
    return table.find(ai.room:getOtherPlayers(player, false), function(target) return score(target) ~= nil end) ~= nil
  end
  if key == "#ziqiao__skill_han018_1-invoke" then
    local count = tonumber(fields[4])
    if not count or count < 1 or player:isHandAreaSealed() then return false end
    local dealt = 0
    for _, event in ipairs(ai.room.logic:getActualDamageEvents(math.huge, function(damage)
      return damage.data.from == player
    end, Player.HistoryTurn)) do
      dealt = dealt + event.data.damage
    end
    return dealt >= count or Cost.zhaxiangTrade(player) or (player.hp >= 3 and count >= 3)
  end
end

local allyDrawTargets = {
  ["#ziqiao__skill_han015_3-target"] = true, -- 修体
  ["#ziqiao__skill_wei013_2-choose"] = true, -- 节命
}
local allyMultiTargets = {
  ["#ziqiao__skill_wei011_2-target"] = true, -- 励战
  ["#ziqiao__skill_shu014_2-choose"] = true, -- 再起
}
local enemyDamageTargets = {
  ["#ziqiao__skill_shu005_2-target"] = true, -- 突阵
  ["#ziqiao__skill_shu005_2-invoke"] = true,
  ["#ziqiao__skill_jin011_1-damage"] = true,
}

function M.protects(ai, use, player)
  return Cards.isHarmful(use.card) and player:isAlive() and ai:isFriend(player)
    and not table.contains(use.nullifiedTargets or {}, player)
end

local function weitunTargets(ai)
  local player = ai.player
  local prices, counted = {}, 0
  for _, id in ipairs(player:getCardIds("h")) do
    local card = Fk:getCardById(id)
    if table.every(ai.room.status_skills[MaxCardsSkill] or {}, function(skill)
      return not skill:excludeFrom(player, card)
    end) then
      counted = counted + 1
      if not player:prohibitDiscard(id) then table.insert(prices, Cost.value(ai, id)) end
    end
  end
  table.sort(prices)
  local saved = 0
  for i = 1, math.min(counted - player:getMaxCards(), #prices) do saved = saved + prices[i] end

  local heal = not player:prohibitUse(Fk:cloneCard("ziqiao__god_salvation"))
  local draw = not player:prohibitUse(Fk:cloneCard("ziqiao__amazing_grace"))
  local values, total = {}, saved
  for _, to in ipairs(table.connect(ai:getSelectedTargets(), ai:getEnabledTargets())) do
    if ai:isFriend(to) then
      local gain = (heal and Health.recovery(ai, to, 1) or 0) + (draw and Income.unknown(ai, to) or 0)
      if gain > 0 or to == player and saved > 0 then
        values[to] = gain
        total = total + gain
      end
    end
  end
  -- Keep the one use for a wound, a meaningful discard, or several beneficiaries.
  local reserve = 2 * math.max(3, Income.unknown(ai, player))
  return function(to) if total >= reserve then return values[to] end end, true
end

-- 奋激 draws before losing HP. Only our own hand is known. Reserve some
-- value even for a successful 不屈 because it consumes another suit.
local function fenjiCost(ai, target)
  local p = ai.player
  local loss, dying = Health.harm(ai, p, 0, 1)
  if dying then loss = loss + Health.selfLoss(ai, 1) end
  if p.hp == 2 then loss = loss + 2 end
  if not Cost.effectable(p, "ziqiao__skill_wu013_1") or not Health.recoveryAllowed(p) then
    return loss
  end
  local suits = {}
  for _, id in ipairs(p:getPile("创")) do table.insertIfNeed(suits, Fk:getCardById(id).suit) end
  local fresh = table.find(p:getCardIds("he"), function(id)
    return not table.contains(suits, Fk:getCardById(id).suit)
  end)
  local draws = p:getMark("ziqiao__skill_wu013_1_dying-turn") + 1 + (target == p and 2 or 0)
  if p:isHandAreaSealed() then draws = 0 end
  local chance = fresh and 1 or 1 - (math.min(4, #suits) / 4) ^ draws
  local protected = dying and Diplomacy.pointsPerCard or loss * 0.5
  return -Personality.binaryValue(ai, chance, -protected, -loss)
end

function M.targetScore(ai, key, use)
  if key == "#ziqiao__skill_han016_2-targets" or key == "#ziqiao__skill_han016_2-invoke" then
    return weitunTargets(ai)
  end
  if key == "#ziqiao__skill_jin003_1-discard-target" then
    return function(target)
      local _, loss = Removal.pick(ai, target, "he", false)
      if loss and loss > 0 then return ai:isFriend(target) and loss or ai:hostileScore(target, loss) end
    end
  end
  if key == "#ziqiao__skill_wei010_1-draw" or key == "#ziqiao__skill_wei010_1-invoke" then
    return function(target)
      if ai:isFriend(target) then
        local value = Income.unknown(ai, target)
        if value > 0 then return value end
      end
    end
  end
  if key == "#ziqiao__skill_han011_2-target" or key == "#ziqiao__skill_han011_2-invoke" then
    -- The death skill already restricts the candidates to its owner's faction.
    return function(target)
      local value = 3 * Income.unknown(ai, target)
      if value > 0 then return value end
    end
  end
  if key == "#ziqiao__skill_qun002_2-extra" then
    return function(target)
      if use and use.card and ai:isFriend(use.from) and target:isKongcheng() then
        return Cards.extraTarget(ai, use, target)
      end
    end, true
  end
  if key == "#ziqiao__skill_jin008_1-owner" or key == "#ziqiao__skill_jin008_1-invoke"
    or key == "#ziqiao__skill_wu015a_2-owner" or key == "#ziqiao__skill_wu015a_2-invoke" then
    local yishi = key:startsWith("#ziqiao__skill_jin008_1")
    local moves = currentData(ai)
    return function(target)
      if not moves or (yishi and not ai:isFriend(target)) then return end
      local values = {}
      for _, move in ipairs(moves) do
        if (yishi and move.proposer or not yishi and move.from) == target
          and move.toArea == Card.DiscardPile and move.moveReason == fk.ReasonDiscard then
          for _, info in ipairs(move.moveInfo or {}) do
            if ai.room:getCardArea(info.cardId) == Card.DiscardPile then
              table.insert(values, Cost.value(ai, info.cardId))
            end
          end
        end
      end
      table.sort(values)
      if ai:isFriend(target) and not target:isHandAreaSealed() and #values > 0 then return values[#values] end
      if not ai.player:isHandAreaSealed() and #values > 1 then
        local gain = 0
        for index = #values, math.max(2, #values - (yishi and 0 or 2)), -1 do gain = gain + values[index] end
        if target == ai.player or target:isHandAreaSealed() or gain > values[1] + 1 then return gain end
      end
    end
  end
  if key == "#ziqiao__skill_han016_1-target" or key == "#ziqiao__skill_han016_1-invoke" then
    local slash = Fk:cloneCard("ziqiao__slash")
    return function(target) return Cards.scoreTarget(ai, slash, target) end
  end
  if key == "#ziqiao__skill_jin013_1-turn" or key == "#ziqiao__skill_jin013_1-turn-invoke" then
    return function(target)
      if not target.chained then return ai:hostileScore(target, 20 - target.hp) end
    end, true
  end
  if key == "#ziqiao__skill_wei006_2-give" or key == "#ziqiao__skill_wei006_2-rest" then
    return function(target)
      if ai:isFriend(target) and not target:isHandAreaSealed() then
        local value = Income.unknown(ai, target)
        if value > 0 then return value + (target == ai.player and 0.001 or 0) end
      end
    end
  end
  if key == "#ziqiao__skill_wei014_2-choose" or key == "#ziqiao__skill_wei014_2-invoke" then
    return function(target) return Fangzhu.score(ai, target) end
  end
  if key == "#ziqiao__skill_wu016_1-extra" then
    return function(target)
      if use and use.card then return Cards.extraTarget(ai, use, target) end
    end
  end
  if key == "#ziqiao__skill_wei018_1-target" or key == "#ziqiao__skill_wei018_1-invoke" then
    return function(target)
      local _, score = Removal.pick(ai, target, "hej", false)
      if score then return ai:isFriend(target) and score or ai:hostileScore(target, score) end
    end
  end
  if key == "#ziqiao__skill_han009_1-target" or key == "#ziqiao__skill_han009_1-invoke" then
    return function(target)
      local _, score = Removal.pick(ai, target, "he", false)
      return ai:hostileScore(target, score or 0)
    end
  end
  if key == "#ziqiao__skill_wu013_2-target" or key == "#ziqiao__skill_wu013_2-invoke" then
    local player = ai.player
    return function(target)
      if not ai:isFriend(target) then return end
      local trade = Cost.zhaxiangTrade(player) and Income.drawValue(ai, player, 3) or 0
      local value = Income.drawValue(ai, target, 2) + trade - fenjiCost(ai, target)
      if value > 0 then return value end
    end
  end
  if key == "#ziqiao__retinue_skill_xiyuanjun-target" or key == "#ziqiao__retinue_skill_xiyuanjun-invoke" then
    -- 西园军公开并禁用一张手牌：只对确定敌人做资源封锁；给己方上锁只会
    -- 妨碍其响应，且伤害来源取得该牌时可能落入敌方。
    return function(target)
      if not ai:isEnemy(target) or target:isKongcheng() then return end
      local pressure = 2 + math.max(0, 5 - target:getHandcardNum())
      if target.hp <= 2 then pressure = pressure + 1 end
      return ai:hostileScore(target, pressure)
    end
  end
  if allyDrawTargets[key] then
    return function(target)
      if not ai:isFriend(target) then return end
      local value = key == "#ziqiao__skill_wei013_2-choose" and Reactions.jiemingValue(ai, target)
        or (target.maxHp - target:getHandcardNum()) * Income.unknown(ai, target)
      if value > 0 then return value end
    end, key == "#ziqiao__skill_han015_3-target"
  end
  if allyMultiTargets[key] then
    return function(target)
      if ai:isFriend(target) then
        local value = Income.unknown(ai, target)
        if value > 0 then return value end
      end
    end, true
  end
  if key == "#ziqiao__skill_shu016_1-target" or key == "#ziqiao__skill_shu016_1-invoke" then
    return function(target)
      if ai:isFriend(target) then
        local value = math.max(Health.recovery(ai, target, 1), Income.unknown(ai, ai.player) + Income.unknown(ai, target))
        if value > 0 then return value end
      end
    end
  end
  if key == "#ziqiao__skill_qun010_1-target" then
    return function(target) return Judgment.leijiTarget(ai, target) end
  end
  if key == "#ziqiao__skill_qun023_2-target" or enemyDamageTargets[key] then
    return function(target)
      return Damage.enemyValue(ai, target, 1, fk.NormalDamage, { source = ai.player })
    end
  end
  if key == "#ziqiao__skill_han008_2-target" or key == "#ziqiao__skill_han008_2-invoke" then
    local aim = currentData(ai)
    return function(target)
      if aim and aim.card then
        return Cards.attackValue(ai, aim.card, target, aim.use)
      end
    end
  end
  if key == "#ziqiao__skill_qun016_1-target" or key == "#ziqiao__skill_qun016_1-invoke" then
    return function(target)
      local _, payoff = Removal.pick(ai, target, "he", false)
      if payoff then return ai:hostileScore(target, payoff) end
    end
  end
  if key == "#ziqiao__skill_jin012_1-targets" and use and use.card then
    return function(target)
      if M.protects(ai, use, target) then return 20 - target.hp end
    end, true
  end
end

function M.shangshiMaterial(ai, target, id)
  local card = Fk:cloneCard("ziqiao__ice__slash")
  card.skillName = "ziqiao__skill_jin010_1"
  card:addSubcard(id)
  return Cards.safeDamage(ai, card, target) and not ai.player:prohibitUse(card)
    and not ai.player:isProhibited(target, card)
end

function M.axeBudget(ai, effect)
  local target, source, card = effect.to, effect.from, effect.card
  if not ai:isEnemy(target) or SlashDefense.armorBlocks(source, card, target, effect) then return end
  local amount = Damage.cardAmount(card, effect)
  local event = ai.room.logic:getCurrentEvent()
  local use = event and event:findParent(GameEvent.UseCard, true)
  if use and use.data.card == card then amount = amount + Damage.targetBonus(ai.room, use.data, target) end
  local forecast = Damage.assess(ai, target, amount, Damage.cardNature(card, effect), {
    source = source, card = card,
    ignoreTargetArmor = SlashDefense.ignoresArmor(source, card, effect),
  })
  if not Damage.worth(forecast) then return end
  return Damage.positionValue(ai, forecast)
end

function M.slashChoice(ai, fields, use)
  local target = playerAt(ai, fields, 2)
  if fields[1] == "#ziqiao__skill_shu008_1-choice" then
    local noResponse = "#ziqiao__skill_shu008_1-disresponsive"
    if not use or not use.card or not ai:isEnemy(target) then return noResponse end
    -- 已有一份〖烈勇〗给该目标加伤，第二份补上不可响应。
    if (use.ziqiao__skill_shu008_1_damage or {})[target.id] then return noResponse end
    local original = Cards.damageOutcome(ai, use.card, target, use)
    local boosted = Cards.damageOutcome(ai, use.card, target, use, nil, 1)
    if original and boosted and Damage.worth(boosted)
      and SlashDefense.expectedDamage(ai, Damage.positionValue(ai, boosted), ai.player, use.card, target, use,
        "ziqiao__skill_shu008_1") > Damage.positionValue(ai, original) then
      return "#ziqiao__skill_shu008_1-damage"
    end
    return noResponse
  end
  local nullify = "#ziqiao__skill_shu013_1-nullify"
  local budget = use and use.card and Cards.attackValue(ai, use.card, target, use)
  if not budget then return nullify end
  if table.find(ai.player:getCardIds("he"), function(id)
    return Fk:getCardById(id).type == Card.TypeBasic and not ai.player:prohibitDiscard(id)
      and Cost.value(ai, id) <= budget
  end) then return "#ziqiao__skill_shu013_1-discard" end
  return nullify
end

function M.shunliuWorth(ai)
  local damage = currentData(ai)
  if not damage or not ai:isEnemy(damage.to) then return false end
  local targets = Chain.chainedAlivePlayers(ai.room)
  table.insertIfNeed(targets, damage.to)
  local worthwhile = false
  for _, target in ipairs(targets) do
    if not target:isNude() then
      if not ai:isEnemy(target) then return false end
      worthwhile = worthwhile or Removal.pick(ai, target, "he", false) ~= nil
    end
  end
  return worthwhile
end

function M.ciweiBudget(ai)
  local use = currentData(ai)
  if not use or not use.card or not ai:isEnemy(use.from) then return end
  local card = use.card
  if card.type ~= Card.TypeBasic and (card.type ~= Card.TypeTrick or card.sub_type == Card.SubtypeDelayedTrick) then
    -- Hengzhi alone saves no immediate resource, so keep this opportunity for protection.
    return
  end
  if table.find(use.tos or {}, function(target) return M.protects(ai, use, target) end) then return 2 end
end

function M.choice(ai, choices, fields)
  local key, player = fields[1], ai.player
  if key == "#ziqiao__skill_jin003_1-choice" then
    local score = M.targetScore(ai, "#ziqiao__skill_jin003_1-discard-target")
    local _, value = Cards.bestCandidate(ai, ai.room:getOtherPlayers(player, false), score)
    if value and value > Income.unknown(ai, player) then return "ziqiao__skill_jin003_1-discard" end
    return "ziqiao__skill_jin003_1-draw"
  elseif key == "#ziqiao__skill_wu020_1-choice" then
    if table.contains(choices, "ziqiao__skill_wu020_1-use") and Cards.yichengEquip(ai) then
      return "ziqiao__skill_wu020_1-use"
    end
    return "ziqiao__skill_wu020_1-delay"
  elseif key == "#ziqiao__skill_han011_2-choice" then
    local total = 0
    for _, id in ipairs(player:getCardIds("he")) do total = total + Cost.value(ai, id) end
    local target = playerAt(ai, fields, 3)
    if not target then
      local best = M.targetScore(ai, "#ziqiao__skill_han011_2-target")
      target = Cards.bestCandidate(ai, ai.room:getOtherPlayers(player, false), function(other)
        if ai:isFriend(other) then return best(other) end
      end)
    end
    return total > (target and 3 * Income.unknown(ai, target) or 0)
      and "ziqiao__skill_han011_2-cards" or "ziqiao__skill_han011_2-draw"
  elseif key == "#ziqiao__skill_jin011_1-branch" then
    local equipment = "ziqiao__skill_jin011_1-equip:" .. fields[2]
    local hand = "ziqiao__skill_jin011_1-hand:" .. fields[2]
    if not table.contains(choices, hand) then return equipment end
    if not table.contains(choices, equipment) then return hand end
    if ai.player:getHandcardNum() >= 3 or not Cost.effectable(player, "ziqiao__skill_wu008_2") then return hand end
    return equipment
  elseif key == "#ziqiao__skill_jin006_1-choice" then
    if ai.room.current == player and Cost.effectable(player, "ziqiao__skill_jin006_2")
      and table.find(player:getCardIds("h"), function(id) return Cost.value(ai, id) <= 3 end)
      and table.find(Fk:cloneCard("ziqiao__unexpectation"):getAvailableTargets(player), function(target)
        return ai:isEnemy(target)
      end) then return "ziqiao__skill_jin006_1-restore" end
    return "ziqiao__skill_jin006_1-draw"
  elseif key == "#ziqiao__skill_qun016_2-choice" then
    local discard, loseHp = "#ziqiao__skill_qun016_2-discard", "#ziqiao__skill_qun016_2-losehp"
    if not table.contains(choices, loseHp) then return discard end
    if not table.contains(choices, discard) then return loseHp end
    local hpCost, dying = Health.harm(ai, player, 0, 1)
    if dying then return discard end
    if Cost.zhaxiangTrade(player) then hpCost = hpCost - 3 * Income.unknown(ai, player) end
    local handCost = 0
    for _, id in ipairs(player:getCardIds("h")) do handCost = handCost + Cost.value(ai, id) end
    return hpCost < handCost and loseHp or discard
  elseif key == "#ziqiao__skill_jin010_1-choice" then
    local draw = "#ziqiao__skill_jin010_1-draw"
    if table.contains(choices, draw) then return draw end
    local target = playerAt(ai, fields, 3)
    if table.find(player:getCardIds("h"), function(id)
      return Cost.value(ai, id) <= 2 and M.shangshiMaterial(ai, target, id)
    end) then return "#ziqiao__skill_jin010_1-slash" end
  elseif key == "#ziqiao__skill_jin001_2-choice" then
    local heal, draw = "ziqiao__skill_jin001_2-option_equip", "ziqiao__skill_jin001_2-option_draw"
    local drawValue = table.contains(choices, draw) and Income.unknown(ai, player) or 0
    if table.contains(choices, heal) then
      local _, payment = M.xingtuPayment(ai, player:getCardIds("he"))
      local _, healing = Cards.bestCandidate(ai, ai.room:getPresentPlayers(), function(target)
        return M.xingtuTarget(ai, target)
      end)
      if payment and healing and healing + payment > drawValue then return heal end
    end
    return drawValue > 0 and draw or "Cancel"
  elseif key == "#ziqiao__skill_han015_2-choice" then
    local target = playerAt(ai, fields, 3)
    if ai:isFriend(target) then return "ziqiao__skill_han015_2-draw" end
    if ai:isEnemy(target) then return "ziqiao__skill_han015_2-discard" end
  elseif key == "#ziqiao__skill_shu006_2-ask" then
    local target = playerAt(ai, fields, 3)
    if not ai:isEnemy(target) then return end
    local main, deputy = "#ziqiao__skill_shu006_2-main", "#ziqiao__skill_shu006_2-deputy"
    local function skills(name)
      if name == "anjiang" or not Fk.generals[name] then return 0 end
      return #table.filter(Fk.generals[name]:getSkillNameList(true), function(id)
        return Fk.skills[id] and not Fk.skills[id]:hasTag(Skill.Compulsory)
      end)
    end
    if not table.contains(choices, main) or skills(target.deputyGeneral) > skills(target.general) then
      return table.contains(choices, deputy) and deputy or main
    end
    return main
  elseif key == "#ziqiao__skill_han019_1-amount" then
    local target = playerAt(ai, fields, 3)
    if ai:isFriend(target) and (target.hp <= 0 or player.phase == Player.Finish) then
      return table.contains(choices, "ziqiao__skill_han019_1-heal2") and "ziqiao__skill_han019_1-heal2"
        or "ziqiao__skill_han019_1-heal1"
    end
  elseif key == "#ziqiao__alliance_feast-choice" then
    local recover, draw = "alliance_feast_recover:::1", "alliance_feast_draw:::1"
    return EffectChoice.choose(ai, choices, {
      [recover] = { { kind = "recover" } },
      [draw] = { { kind = "draw" } },
    }, recover)
  elseif key == "#ziqiao__skill_shu009_1-choice" then
    local recover, draw = "#ziqiao__skill_shu009_1-recover", "#ziqiao__skill_shu009_1-draw"
    return EffectChoice.choose(ai, choices, {
      [recover] = Health.canRecover(player) and { { kind = "recover" } },
      [draw] = { { kind = "draw" } },
    }, recover)
  elseif key == "#ziqiao__skill_shu016_1-choice" then
    local target = playerAt(ai, fields, 2)
    if not target then return end
    local recover, draw = "#ziqiao__skill_shu016_1-recover", "#ziqiao__skill_shu016_1-draw"
    return EffectChoice.choose(ai, choices, {
      [recover] = { { kind = "recover", target = target } },
      [draw] = { { kind = "draw" }, { kind = "draw", target = target } },
    }, ai:isFriend(target) and target.hp <= 2 and recover or draw)
  elseif key == "#ziqiao__skill_shu014_2-choice" then
    local recover = table.find(choices, function(choice) return choice:startsWith("#ziqiao__skill_shu014_2-recover:") end)
    local owner = recover and playerAt(ai, recover:split(":"), 2)
    local draw = "#ziqiao__skill_shu014_2-draw"
    local outcomes = { [draw] = { { kind = "draw" } } }
    if owner then outcomes[recover] = { { kind = "recover", target = owner } } end
    return EffectChoice.choose(ai, choices, outcomes, draw)
  elseif key == "#ziqiao__skill_jin014_1-choice" then
    local hand = player:getCardIds("h")
    local draw, recover = "ziqiao__skill_jin014_1-draw", "ziqiao__skill_jin014_1-recover"
    return EffectChoice.choose(ai, choices, {
      [draw] = { { kind = "draw", amount = math.max(0, player.hp - #hand) } },
      [recover] = {
        { kind = "recover", amount = math.max(0, #hand - player.hp) },
        { kind = "pay", amount = hand },
      },
    }, draw)
  elseif key == "#ziqiao_liejie-choice" then
    local target, count = playerAt(ai, fields, 2), tonumber(fields[4])
    if not target or not count then return end
    return EffectChoice.choose(ai, choices, {
      ziqiao_liejie_draw = { { kind = "draw", target = target, amount = count } },
      ziqiao_liejie_discard = { { kind = "discard", amount = count } },
    }, "ziqiao_liejie_draw")
  end
end

return M
