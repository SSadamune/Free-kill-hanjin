local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local MarkerValue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Opportunity = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_opportunity"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local V = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_values"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Play = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_play"
local Triggers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_triggers"
local ViewAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_view_as"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Heg = require "packages.hegemony.util"

local M = {}
local targetPolicies, cardPolicies, choicePolicies = {}, {}, {}

local function code(key)
  return (key or ""):match("^#ziqiao__skill_(.+)$")
end

local function useScore(ai, key, to)
  local name = "ziqiao__skill_" .. (code(key) or ""):match("^[^%-]+")
  local use = Triggers.use(ai, name)
  if use and use.card then
    if not table.contains(use.tos or {}, to) then return V.extraTarget(ai, use, to) end
    return V.card(ai, use.card, to, use)
  end
end

local function slash(ai, to)
  return to and V.card(ai, Fk:cloneCard("ziqiao__slash"), to)
end

local function duel(ai, to)
  return V.card(ai, Fk:cloneCard("ziqiao__duel"), to)
end

local function support(ai, to)
  return V.help(ai, to)
end

local function moveToMe(ai, owner, id)
  local card = owner:getVirtualEquip(id) or Fk:getCardById(id)
  if card.type == Card.TypeEquip then
    local loss = ai:isEnemy(owner) and V.remove(ai, owner, { card_data = { { "$Equip", { id } } } }, false) or 0
    return Cost.gainValue(ai, ai.player, card) + loss
  end
  return (Removal.judgeValue(ai, owner, card) or 0) - (Removal.judgeValue(ai, ai.player, card) or 0)
end

targetPolicies["han070_1-fight"] = function(ai, to) return Play.factionCard(ai, "ziqiao__fight_together", to) end
targetPolicies["han070_1-feast"] = function(ai, to) return Play.factionCard(ai, "ziqiao__alliance_feast", to) end
targetPolicies["han070_1-slash"] = slash
targetPolicies["jin022a_1-choose"] = function(ai, to, fields) return useScore(ai, fields[1], to) end
targetPolicies["jin025_1-swap"] = function(ai, to)
  if to == ai.player then return 0.5 end
  return to:getHandcardNum() - ai.player:getHandcardNum() + (ai:isEnemy(to) and 1 or -1.5)
end
targetPolicies["jin035_2-damage"] = function(ai, to) return V.damage(ai, to) end
targetPolicies["jin046_2-choose"] = support
targetPolicies["jin088_1-choose"] = function(ai, to)
  local score = support(ai, to)
  return score and score + 2 / (1 + math.abs(to.hp - ai.player.hp))
    + 1 / (1 + math.abs(to:getHandcardNum() - ai.player:getHandcardNum()))
end
targetPolicies["qun047_1-target"] = function(ai, to) return V.remove(ai, to, "hej", false) end
targetPolicies["qun063_1-lure"] = function(ai, to)
  return ai:isEnemy(to) and V.card(ai, Fk:cloneCard("ziqiao__lure_tiger"), to) or 0
end
targetPolicies["qun089_1-extra"] = targetPolicies["jin022a_1-choose"]
targetPolicies["qun094_1-targets"] = support
targetPolicies["qun094_2-target"] = function(ai, to)
  if to:isWounded() and ai:isFriend(to) then return Health.recovery(ai, to, 1) end
  return slash(ai, to)
end
targetPolicies["qun174_1-choose"] = function(ai, to)
  if not ai:isEnemy(to) then return end
  local own = #ai.player:getCardIds("he")
  return #to:getCardIds("he") - own + 1
end
targetPolicies["shu018a_2-owner"] = function(ai, to)
  local best = 0
  for _, id in ipairs(to:getCardIds("ej")) do
    if to:canMoveCardInBoardTo(ai.player, id) then best = math.max(best, moveToMe(ai, to, id)) end
  end
  return best
end
targetPolicies["shu039_1-chain"] = function(ai, to)
  if ai:isEnemy(to) then return 2 + 1 / math.max(1, to.hp + to.shield) end
end
targetPolicies["shu085b_1-duel"] = duel
targetPolicies["shuxxx_1-slash"] = slash
targetPolicies["wei042_1-targets"] = support
targetPolicies["wei043_1-choose"] = function(ai, to)
  if ai:isEnemy(to) then return Health.harm(ai, to, 0, 1) end
  return V.draw(ai, to, 2)
end
targetPolicies["wei068_2-extra"] = targetPolicies["jin022a_1-choose"]
targetPolicies["wei068_2-order"] = function(ai, to, fields)
  local gain = useScore(ai, fields[1], to) or 0
  return gain + (ai:isEnemy(to) and 1 / math.max(1, to.hp + to.shield) or 0)
end
targetPolicies["wei070_2-target"] = function(ai, to, fields)
  if ai:isEnemy(to) then return math.max(0.5, useScore(ai, fields[1], to) or 0) end
end
local function daoshuValue(ai, target, hand)
  if not ai:isEnemy(target) or hand <= 0 then return 0 end
  local receive = Income.unknown(ai, ai.player)
  local loss = Removal.handLoss(ai, target, hand)
  -- A matching suit adds damage. On a miss the enemy usually receives a
  -- replacement and we pay for it; it is less costly with very few cards.
  local miss = receive - (ai.player:isKongcheng() and 0 or Income.unknown(ai, target))
  return 0.25 * (V.damage(ai, target) + loss + receive) + 0.75 * miss
end

targetPolicies["wei075_1-target"] = function(ai, to)
  local value = daoshuValue(ai, to, to:getHandcardNum())
  if value > 0 then return value end
end
targetPolicies["wei085_1-sub"] = function(ai, to, fields)
  local main = V.player(ai, fields, 2)
  if ai:isEnemy(to) or ai:isFriend(main) then
    local card = Fk:cloneCard("ziqiao__slash")
    local outcome = Cards.damageOutcome(ai, card, to, nil, main)
    return outcome and outcome.balance or 0
  end
end
targetPolicies["wei094_1-commander"] = function(ai, to) return ai:isFriend(to) and 2 or 0 end
targetPolicies["wu041_1-protect"] = function(ai, to)
  return ai:isFriend(to) and (to == ai.player and 3 or 2) + 2 / math.max(1, to.hp + to.shield) or 0
end
targetPolicies["wu052_2-give"] = support
targetPolicies["wu078_1-choose"] = function(ai, to)
  return ai:isFriend(to) and SP.totalHegMarks(ai.player) > 0 and support(ai, to) or nil
end
targetPolicies["wu088_3-choose"] = function(ai, to)
  if ai:isFriend(to) then return 1 + to:getHandcardNum() * 0.2 end
end

for _, skill in ipairs({ "han028_1", "qun063_1", "wei021a_1" }) do
  targetPolicies[skill .. "-pindian"] = function(ai, to)
    local win = V.winPindian(ai, to)
    if skill == "han028_1" then
      return ai:isEnemy(to) and (2 * win - 1) or (ai:isFriend(to) and 0.5 - win or 0)
    end
    if skill == "qun063_1" then
      local card = Fk:cloneCard("ziqiao__archery_attack")
      local own, other = 0, 0
      for _, p in ipairs(ai.room:getPresentPlayers()) do
        if p ~= ai.player then own = own + V.card(ai, card, p, { from = ai.player, card = card }) end
        if p ~= to then other = other + V.card(ai, card, p, { from = to, card = card }) end
      end
      return win * own + (1 - win) * other - 1
    end
    return win + (ai:isEnemy(to) and 0.15 or 0)
  end
end

cardPolicies["han029_1-use"] = function(ai, fields) return slash(ai, V.player(ai, fields, 2)) end
cardPolicies["han040_1-self"] = function(ai)
  local player = ai.player
  if table.find(player:getHandlyIds(), function(id)
    local card = Fk:getCardById(id)
    return card.trueName == "slash" and table.find(card:getAvailableTargets(player), function(to)
      return ai:isEnemy(to) and Cards.safeDamage(ai, card, to)
    end) ~= nil
  end) then return Health.damage(ai, 0.5) end
end
cardPolicies["han040_1-other"] = function(ai, fields)
  local to = V.player(ai, fields, 3)
  if ai:isEnemy(to) then
    return V.damage(ai, to) - (to.hp + to.shield > 1 and Health.damage(ai, 0.3) or 0)
  end
end
cardPolicies["jin035_1-recast"] = function(ai) return V.draw(ai, ai.player) end
cardPolicies["jin043_3-give"] = function(ai, fields)
  if ai:isFriend(V.player(ai, fields, 2)) or ai:isFriend(V.player(ai, fields, 3)) then
    return V.draw(ai, ai.player)
  end
end
cardPolicies["qun022b_2-single"] = function(ai, fields)
  local to = V.player(ai, fields, 3)
  return to and V.remove(ai, to, "he", true)
end
cardPolicies["qun174_1-discard_target"] = function(ai)
  return math.max(0, (ai.player:getHandcardNum() - ai.player:getMaxCards()) * 0.5)
end
cardPolicies["qun174_1-discard_self"] = function(ai, fields)
  local to = V.player(ai, fields, 2)
  return (to and ai:isEnemy(to)) and V.remove(ai, to, "he", true) or V.draw(ai, ai.player, 0.6)
end
cardPolicies["qun234_1-female"] = function(ai, fields)
  local to = V.player(ai, fields, 2)
  if ai:isEnemy(to) then return math.min(V.damage(ai, to), Removal.discardLoss(ai, to, #to:getCardIds("e"))) end
end
cardPolicies["shu039_1-recast"] = function(ai, _, key)
  local use = Triggers.use(ai, "ziqiao__skill_shu039_1")
  if not use or not use.card then return 0 end
  local value = V.draw(ai, ai.player)
  for _, to in ipairs(use.tos or {}) do
    local fire = Cards.damageOutcome(ai, use.card, to, use, use.from, nil, fk.FireDamage)
    local normal = Cards.damageOutcome(ai, use.card, to, use, use.from)
    value = value + (fire and fire.balance or 0) - (normal and normal.balance or 0)
  end
  return value
end
cardPolicies["shu042_1-discard"] = function(ai)
  local effect = Damage.effect(ai, ai.player)
  if not effect then return 0 end
  local hasJink = table.find(ai.player:getHandlyIds(), function(id)
    return Fk:getCardById(id).trueName == "jink"
  end)
  if hasJink or Cost.effectable(ai.player, "ziqiao__eight_diagram_skill") then
    return -Damage.incoming(ai, effect, ai.player).balance
  end
end
cardPolicies["wei042_1-slash"] = function(ai, fields) return slash(ai, V.player(ai, fields, 2)) end
cardPolicies["wei043_2-discard"] = function(ai)
  local use = Triggers.use(ai, "ziqiao__skill_wei043_2")
  if not use then return 0 end
  local gain = 0
  for _, to in ipairs(use.tos or {}) do
    local current = V.damage(ai, to, use.from, Damage.cardAmount(use.card, use))
    local ice = ai:isEnemy(to) and (Removal.iceValue(ai, to) or 0) or -Removal.discardLoss(ai, to, 2)
    gain = gain + math.max(0, ice - current) * (ai:isFriend(use.from) and 1 or -1)
  end
  return gain
end
cardPolicies["wei070_1-put"] = function(ai) return V.draw(ai, ai.player) + 0.4 end
cardPolicies["wei085_2-slash"] = cardPolicies["wei042_1-slash"]
cardPolicies["wu035_1-ask"] = function(ai)
  if ai.player.phase == Player.Draw then return V.draw(ai, ai.player, 0.55) end
  return V.draw(ai, ai.player, 0.85) + math.max(0, ai.player:getHandcardNum() - ai.player:getMaxCards())
end

local mandatoryCards = {
  ["han035_1-self"] = true, ["han050_2-discard"] = true, ["jin022a_2-discard"] = true,
  ["jin025_1-discard"] = true, ["jin044_2-give"] = true, ["jin088_2-discard"] = true,
  ["shu060_1-put"] = true, ["shu068_2-discard"] = true, ["wei067_1-self"] = true,
  ["wei075_1-give"] = true, ["wei094_1-discard"] = true, ["wu015b_2-give"] = true,
  ["wu031_1-give"] = true, ["wu078_2-discard"] = true,
}

local function selectOne(ai, id)
  if not id then return "" end
  ai:selectCard(id, true)
  return Requests.reply(ai)
end

local function selectCards(ai, skill, n, budget, accepts)
  if budget and budget <= 0 then return "" end
  local selected = skill == "discard_skill" and not accepts and Cost.discard or Cost.select
  return selected(ai, n, budget, accepts) and Requests.reply(ai) or ""
end

local function chooseTargets(ai, policy, fields, extra, cancelable)
  local count = extra.num or extra.max_t_num or 1
  for _ = 1, count do
    local need = #ai:getSelectedTargets() < (extra.min_num or extra.min_t_num or 1)
    local target = Cards.bestTarget(ai, function(to)
      local value = policy(ai, to, fields)
      if value and value > 0 then return value end
      if not cancelable and need then return value or -10 end
    end)
    if not target then break end
    ai:selectTarget(target, true)
  end
  return Requests.reply(ai)
end

local function doubleTarget(ai)
  if not Cost.discard(ai, 1) then return "" end
  local best, score = "", Cost.value(ai, ai:getSelectedCards()[1])
  for _, first in ipairs(ai:getEnabledTargets()) do
    ai:selectTarget(first, true)
    local other, value = Cards.bestTarget(ai, function(second)
      if ai:isEnemy(first) and ai:isEnemy(second) then
        local firstHit = Damage.assess(ai, second, 1, fk.NormalDamage, { source = first })
        local secondHit = firstHit.enemyDying == 0 and V.damage(ai, first, second) or 0
        return firstHit.balance + secondHit
      end
    end)
    if other and value > score then
      ai:selectTarget(other, true)
      local reply = Requests.reply(ai)
      if type(reply) == "table" then best, score = reply, value end
    end
    ai:unSelectAllTargets()
  end
  return best
end

local function saodi(ai, fields, extra)
  local path, best = {}, 0
  for _, candidates in ipairs({ extra.cw or {}, extra.ccw or {} }) do
    local good, sum = {}, 0
    for _, id in ipairs(candidates) do
      local target = ai.room:getPlayerById(id)
      local value = target and useScore(ai, fields[1], target)
      if value and value > 0 then table.insert(good, target); sum = sum + value end
    end
    if sum > best then path, best = good, sum end
  end
  for _, target in ipairs(path) do
    if table.contains(ai:getEnabledTargets(), target) then ai:selectTarget(target, true) end
  end
  return Requests.reply(ai)
end

local function xunren(ai)
  local data, event = V.trigger(ai, "ziqiao__skill_qun094_2")
  if not data or not data.pattern then return "" end
  local pattern = Exppattern:Parse(data.pattern)
  local budget = 0
  if pattern:match(Fk:cloneCard("ziqiao__jink")) or pattern:match(Fk:cloneCard("ziqiao__slash"))
    and event and event.class == fk.AskForCardResponse then
    local effect = Damage.effect(ai, ai.player)
    if effect then budget = -Damage.incoming(ai, effect, ai.player).balance end
  elseif pattern:match(Fk:cloneCard("ziqiao__peach")) then
    local dying = V.event(ai, GameEvent.Dying)
    if dying and ai:isFriend(dying.who) then budget = Health.recovery(ai, dying.who, 1) + Health.baseUnit(ai) end
  elseif pattern:match(Fk:cloneCard("ziqiao__slash")) then
    local card = Fk:cloneCard("ziqiao__slash")
    local _, value = Cards.bestCandidate(ai, card:getAvailableTargets(ai.player, data.extraData), V.positive(function(to)
      return V.card(ai, card, to)
    end))
    budget = value or 0
  end
  if budget <= 0 or not Cost.select(ai, 2) then return "" end

  local cards = ai:getSelectedCards()
  for _, id in ipairs(cards) do
    budget = budget - Cost.value(ai, id)
  end
  return Requests.targets(ai, V.positive(function(to)
    local gift = 0
    for _, id in ipairs(cards) do
      gift = gift + Cost.gainValue(ai, to, Fk:getCardById(id))
    end
    return budget + Diplomacy.resourceScore(ai, to, Income.received(ai, to, gift, #cards))
  end))
end

function M.active(ai, skill, key, fields, extra, cancelable)
  local request = code(key)
  if key == "#ziqiao-huozhong" then
    local to = V.player(ai, fields, 3)
    local damage = V.event(ai, GameEvent.Damage)
    if not damage or not ai:isEnemy(to) then return "" end
    local before = V.damage(ai, to, ai.player, damage.damage, damage.damageType)
    local after = V.damage(ai, to, ai.player, damage.damage + 1, damage.damageType)
    return selectCards(ai, skill, 2, after - before)
  end
  if request == "wu054_1-use_alliance" or request == "wu054_1-reuse" then return Play.borrowedRequest(ai, skill) end
  local policy = targetPolicies[request]
  if skill == "choose_players_skill" and policy then
    return chooseTargets(ai, policy, fields, extra, cancelable)
  end
  if key == "#ziqiao__runwei_mark-vanguard" then
    return chooseTargets(ai, function(_, to) return to.kingdom == "unknown" and 2 or 1 end, fields, extra, false)
  end
  if request == "wei085_1-choose" then return saodi(ai, fields, extra) end
  if request == "jin058_2-ask" then return doubleTarget(ai) end
  if request == "qun094_1-targets" then
    local targets = Triggers.piananTargets(ai, ai:getEnabledTargets())
    for _, target in ipairs(targets) do ai:selectTarget(target, true) end
    return Requests.reply(ai)
  end
  if request == "qun094_2-give" then return xunren(ai) end
  if request == "shu060_2-invoke" then
    if not Cost.select(ai, extra.max_c_num or 1) then return "" end
    return chooseTargets(ai, support, fields, extra, true)
  end
  if skill == "distribution_select_skill" and (request == "han035_2-give" or request == "shuxxx_1-give") then
    local target = Cards.bestTarget(ai, function(to)
      return support(ai, to)
    end)
    if not target then return "" end
    ai:selectTarget(target, true)
    for _ = 1, math.min(extra.max_num or 1, #ai:getEnabledCards()) do
      local id = Requests.bestCard(ai:getEnabledCards(), function(cid)
        return Cost.gainValue(ai, target, Fk:getCardById(cid))
      end)
      if not id then break end
      ai:selectCard(id, true)
    end
    return Requests.reply(ai)
  end
  if skill == "userealcard_skill" and (request == "shu068_2-use" or request == "jin046_2-use")
    or skill == "virtual_viewas" and (key == "#ziqiao__retinue_skill_baierbing-followup" or request == "qun022b_2-multi") then
    return ViewAs.nativeCard(ai, skill, extra)
  end
  if request == "han088_1-put" then
    local suits = {}
    for _, id in ipairs(ai:getEnabledCards()) do
      local suit = Fk:getCardById(id).suit
      if not suits[suit] and table.contains(ai:getEnabledCards(), id) then
        ai:selectCard(id, true)
        suits[suit] = true
      end
    end
    return Requests.reply(ai)
  end
  if request == "han028_2-discard" then return selectOne(ai, V.pindianCard(ai, ai:getEnabledCards())) end
  if request == "wei070_2-remove" then
    local to = V.player(ai, fields, 3)
    local id, value = Requests.bestCard(ai:getEnabledCards(), function(cid)
      local material = Fk:getCardById(cid)
      local shown = {}
      for i = 4, #fields do
        local index = tonumber(fields[i])
        if index and to and table.contains(to:getCardIds("h"), index) then table.insertIfNeed(shown, index) end
      end
      local value = 0
      local use = Triggers.use(ai, "ziqiao__skill_wei070_2")
      for _, c in ipairs(shown) do
        local card = Fk:getCardById(c)
        if card.trueName == material.trueName then value = value + Cost.gainValue(ai, ai.player, card) end
      end
      if use and ai:isEnemy(to) and table.find(shown, function(c)
        return Fk:getCardById(c).suit == material.suit and material.suit ~= Card.NoSuit
      end) then
        local before = Cards.damageOutcome(ai, use.card, to, use)
        local after = Cards.damageOutcome(ai, use.card, to, use, nil, 1)
        value = value + math.max(0, (after and after.balance or 0) - (before and before.balance or 0))
      end
      return value - 0.5 * V.draw(ai, ai.player)
    end)
    return value and value > 0 and selectOne(ai, id) or ""
  end
  if request == "wei094_1-show" then
    return selectOne(ai, Requests.bestCard(ai:getEnabledCards(), function(id)
      local card = Fk:getCardById(id)
      local priority = Cards.priority(ai, card)
      return priority and (card.type == Card.TypeTrick and 10 or 2) + priority * 0.05 or -Cost.value(ai, id)
    end))
  end
  if request == "wei163_1-extra_show" then
    local use = Triggers.use(ai, "ziqiao__skill_wei163_1")
    for _, id in ipairs(ai:getEnabledCards()) do
      local card = Fk:getCardById(id)
      if (card.trueName == "jink" or card.trueName == "peach" or card.trueName == "nullification")
        and (not use or not ai:isFriend(use.from)) then ai:selectCard(id, true) end
    end
    return Requests.reply(ai)
  end
  if mandatoryCards[request] then
    local receiver = V.player(ai, fields, 2)
    if request and request:endsWith("-give") and ai:isFriend(receiver) then
      for _ = 1, extra.min_num or 1 do
        local id = Requests.bestCard(ai:getEnabledCards(), function(cid)
          return 0.8 * Cost.gainValue(ai, receiver, Fk:getCardById(cid)) - Cost.value(ai, cid)
        end)
        if id then ai:selectCard(id, true) end
      end
      return Requests.reply(ai)
    end
    return selectCards(ai, skill, extra.min_num or 1)
  end
  local cost = cardPolicies[request]
  if cost then
    local budget = cost(ai, fields, key)
    local accepts
    if request == "shu042_1-discard" then
      accepts = function(id) return Fk:getCardById(id).trueName ~= "jink" end
    end
    return budget and selectCards(ai, skill, extra.min_num or 1, budget, accepts) or ""
  end
end

local function factionValue(ai, faction)
  local gain = 0
  for _, p in ipairs(ai.room:getPresentPlayers()) do
    if p.kingdom == faction or (p.kingdom ~= "unknown" and Heg.getKingdom(p) == faction) then
      gain = gain + V.draw(ai, p)
    end
  end
  return gain
end

local function storedDiscardCost(ai, count)
  local values = table.map(ai.player:getCardIds("he"), function(id) return Cost.value(ai, id) end)
  table.sort(values)
  local value = 0
  for i = 1, math.min(count, #values) do value = value + values[i] end
  return value
end

choicePolicies["han050_1-choice"] = function(ai, choices, fields)
  local source = V.player(ai, fields, 2)
  if ai:isEnemy(source) and source:getHandcardNum() >= 2 then return "ziqiao__skill_han050_1_end" end
  return "ziqiao__skill_han050_1_draw"
end
choicePolicies["jin019_1-suit"] = function(ai, choices, fields)
  local to = V.player(ai, fields, 3)
  local values = {}
  -- 明礼展示完整手牌后才进入这个选项。
  if to then
    for _, id in ipairs(to:getCardIds("h")) do
      local card = Fk:getCardById(id)
      local suit = card:getSuitString()
      values[suit] = (values[suit] or 0) + Cost.gainValue(ai, to, card)
    end
  end
  local best = choices[1]
  for _, suit in ipairs(choices) do if (values[suit] or 0) > (values[best] or 0) then best = suit end end
  return best
end
choicePolicies["jin022a_2-kingdom"] = function(ai, choices)
  local best, score = "Cancel", 0
  for _, faction in ipairs(choices) do
    local gain = math.abs(factionValue(ai, faction))
    if faction ~= "Cancel" and gain > score then best, score = faction, gain end
  end
  return best
end
choicePolicies["jin022a_2-mode"] = function(ai, _, fields)
  return factionValue(ai, fields[4]) >= 0 and "ziqiao_sp_huihua_draw" or "ziqiao_sp_huihua_discard"
end
choicePolicies["jin088_2-choice"] = function(ai)
  local draw = V.draw(ai, ai.player, 2) - Health.harm(ai, ai.player, 0, 1)
  local recover = Health.recovery(ai, ai.player, 1) - storedDiscardCost(ai, 2)
  if ai.player.hp <= 1 then draw = -math.huge end
  if recover > math.max(0, draw) then return "ziqiao__skill_jin088_2_recover" end
  return draw > 0 and "ziqiao__skill_jin088_2_draw" or "Cancel"
end
choicePolicies["qun094_2-card"] = function(ai, choices)
  local dying = V.event(ai, GameEvent.Dying)
  if dying and ai:isFriend(dying.who) then
    if table.contains(choices, "ziqiao__peach") then return "ziqiao__peach" end
    if dying.who == ai.player and table.contains(choices, "ziqiao__analeptic") then return "ziqiao__analeptic" end
  end
  if table.contains(choices, "ziqiao__jink") and Damage.effect(ai, ai.player) then return "ziqiao__jink" end
  return choices[1]
end
choicePolicies["qun234_1-choice"] = function(ai)
  local p = ai.player
  local current = V.event(ai, GameEvent.Damage)
  local amount = current and current.damage or 1
  local extra = Health.harm(ai, p, amount + 1, 0) - Health.harm(ai, p, amount, 0)
  return Removal.discardLoss(ai, p, #p:getCardIds("e")) <= extra and "ziqiao_zhuidu_discard" or "ziqiao_zhuidu_damage"
end
choicePolicies["qun234_2-gain"] = function(ai, choices, fields)
  local other = V.player(ai, fields, 2)
  if ai:isFriend(other) then
    for _, choice in ipairs(choices) do if choice ~= "Cancel" then return choice end end
  end
  return "Cancel"
end
choicePolicies["wei042_2-choose"] = function(ai, choices, fields)
  local source = V.player(ai, fields, 2)
  if not ai:isEnemy(source) then return "Cancel" end
  if ai.room.current == source and source.phase == Player.Play and source:getHandcardNum() >= 4 then return "trick" end
  return "basic"
end
choicePolicies["wei043_1-mode"] = function(ai, choices, fields)
  local target = V.player(ai, fields, 2)
  return ai:isEnemy(target) and "ziqiao_sp_zangpi_losehp" or "ziqiao_sp_zangpi_draw"
end
choicePolicies["wei075_1-suit"] = function(ai)
  local now, best = 0, 0
  for _, target in ipairs(ai.room:getPresentPlayers()) do
    local hand = target:getHandcardNum()
    now = math.max(now, daoshuValue(ai, target, hand))
    if not target:isHandAreaSealed() then
      best = math.max(best, daoshuValue(ai, target, math.max(1, hand)))
    end
  end
  local windows = {}
  for _, later in ipairs(Opportunity.remainingTurns(ai)) do
    if later ~= ai.player then table.insert(windows, { value = best, chance = 0.75 }) end
  end
  if not Opportunity.worth(ai, now, windows) then return "Cancel" end
  -- Opponents' hands are hidden. Prefer the suit hardest for us to give back.
  local values = { spade = 0, heart = 0, club = 0, diamond = 0 }
  for _, id in ipairs(ai.player:getCardIds("h")) do
    local suit = Fk:getCardById(id):getSuitString()
    if values[suit] then values[suit] = values[suit] + Cost.value(ai, id) end
  end
  local best = "spade"
  for _, suit in ipairs({ "heart", "club", "diamond" }) do if values[suit] > values[best] then best = suit end end
  return best
end
choicePolicies["wu052_1-choose"] = function(ai)
  local low, high, count = 0, 0, 0
  for _, id in ipairs(ai.player:getHandlyIds()) do
    local card = Fk:getCardById(id)
    if not card.is_passive and ai.player:canUse(card) and card.number > 0 then
      count = count + 1
      low = low + 14 - card.number
      high = high + card.number
    end
  end
  if count < 2 then return "Cancel" end
  return low >= high and "ziqiao_sp_guanchao_inc" or "ziqiao_sp_guanchao_dec"
end
choicePolicies["wu078_2-choice"] = function(ai)
  local price = Health.harm(ai, ai.player, 0, 1)
  local extra = MarkerValue.companion - MarkerValue.yinyangfish
  return ai.player.hp > 1 and price < extra + storedDiscardCost(ai, 1)
    and "ziqiao_shuanghuai_companion" or "ziqiao_shuanghuai_fish"
end

function M.choice(ai, choices, key, fields)
  if key == "#ziqiao__skill_wu054_1-choice" or key == "#ziqiao__skill_wu054_1-donor" then
    local choice = Play.borrowChoice(ai, choices, key:endsWith("-donor"))
    return choice and { choice } or {}
  end
  if key == "#ziqiao__runwei_other-pick" or key == "#ziqiao__runwei_mark-pick" then
    local mark = ViewAs.markChoice(ai, choices, key)
    return mark and { mark } or nil
  end
  local policy = choicePolicies[code(key)]
  if not policy then return end
  local result = policy(ai, choices, fields)
  if table.contains(choices, result) then return { result } end
  return {}
end

local take = { ["qun174_1-prey"] = true, ["wei075_1-pick"] = true }
local remove = {
  ["han035_1-other"] = true, ["qun047_1-card"] = true, ["wei042_1-top"] = true, ["wu031_1-discard"] = true,
}

function M.chosen(ai, key, target, areas)
  local request = code(key)
  if take[request] then return Removal.loot(ai, target, areas) end
  if remove[request] then return Removal.choose(ai, target, areas) end
  if request == "wu041_1-remove" then
    return Requests.bestCard(Requests.publicCards(areas), function(id) return -Cost.value(ai, id) end)
  end
end

function M.poxi(ai, data)
  local extra = data.extra_data
  local request = extra and code((extra.prompt or ""):split(":")[1])
  local target = extra and extra.to and ai.room:getPlayerById(extra.to)
  if not target then return end
  if request == "wei070_2-show" then
    local selected, limit = {}, extra.max or 2
    for _, group in ipairs(data.data or {}) do
      for _, id in ipairs(group[2]) do
        if #selected >= limit then return selected end
        table.insert(selected, id)
      end
    end
    return selected
  end
  if request ~= "shu018a_2-priority" and request ~= "shu018a_2-card" and request ~= "wei067_1-other" then return end
  local ids = {}
  local candidates = { card_data = data.data, visible_data = extra.visible_data }
  for _ = 1, extra.min or 1 do
    local id
    if request == "wei067_1-other" then
      local offered = { card_data = {}, visible_data = extra.visible_data }
      for _, group in ipairs(data.data) do
        table.insert(offered.card_data, { group[1], table.filter(group[2], function(cid)
          return not table.contains(ids, cid)
        end) })
      end
      local ignored, hidden
      id, ignored, hidden = Removal.pick(ai, target, offered, false)
      if id == -1 then id = hidden[1] end
    else
      id = Requests.bestCard(Requests.publicCards(candidates), function(cid)
        if cid < 0 or table.contains(ids, cid) then return end
        local value = moveToMe(ai, target, cid)
        if value > 0 or not data.cancelable then return value end
      end)
    end
    if not id then break end
    table.insert(ids, id)
  end
  return ids
end

return M
