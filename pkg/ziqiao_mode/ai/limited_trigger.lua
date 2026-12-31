-- Optional trigger and follow-up decisions for the Buchen limited skills.
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Opportunity = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_opportunity"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
local H = require "packages.hegemony.util"
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"

local M = {}

local xingwu = "ziqiao__skill_hanwei032_1"
local jiguo = "ziqiao__skill_shujin083_2"
local luanchang = "ziqiao__skill_em_qun006_2"
local huhu = "ziqiao__skill_jinqun080_2"
local zongzi = "ziqiao__skill_am_weishujin028_2"
local tanpi = "ziqiao__skill_jin039_2"

local gobletName = "ziqiao__xuehai_mowangzun"
local huhuPile = "ziqiao_huhu_removed"

local function frame(ai)
  return Selection.currentCost(ai.player)
end

local function eventClass(ai)
  local current = frame(ai)
  return current and current.event and current.event.class
end

local function kingdoms(room)
  local count = 0
  for _, num in pairs(H.getKingdomPlayersNum(room)) do
    if num > 0 then count = count + 1 end
  end
  return count
end

local function cheapestOwn(ai)
  local best, value
  for _, id in ipairs(ai.player:getCardIds("he")) do
    local price = Cost.value(ai, id)
    if not value or price < value or (price == value and id < best) then best, value = id, price end
  end
  return best, value
end

-- The recipient's expected damage depends on public supply.
local function xingwuNet(ai, target, gift, slots)
  local supply = target:getHandcardNum() + Income.drawPhaseCount(ai, target)
  if #target:getCardIds("e") > 0 then supply = supply + 1 end
  local hits = math.min(3, 0.3 * supply, slots)
  local gain = 2 * hits * Income.unknown(ai, ai.player)
  local risk = ai.player.hp <= 2 and 3 or 0
  return gain - 0.45 * gift - risk
end

local function xingwuValue(ai)
  local current = frame(ai)
  local target = current and current.target
  local player = ai.player
  if not target or target == player or not ai:isFriend(target) then return false end
  local hand = player:getCardIds("h")
  if #hand == 0 then return false end

  local gift = 0
  for _, id in ipairs(hand) do gift = gift + Cost.value(ai, id) end
  local slots = math.ceil(kingdoms(ai.room) / 2)
  local now = xingwuNet(ai, target, gift, slots)
  local best = 0
  for _, ally in ipairs(ai.room:getPresentPlayers()) do
    if ally ~= player and ai:isFriend(ally) then
      best = math.max(best, xingwuNet(ai, ally, math.min(gift, 2 * Income.unknown(ai, player)), slots))
    end
  end
  return now > 1 and Opportunity.worth(ai, now, {
    { value = best, chance = Opportunity.nextTurnChance(ai, 0.60) },
  })
end

-- 寄国: each same-faction survivor heals one, then every ally that still has
-- a card gives one to the killer.  Friendly transfers are nearly neutral;
-- paying an enemy is charged at one and a half cards per gift.
local function jiguoValue(ai)
  local current = frame(ai)
  local data = current and current.data or {}
  local source = data.killer or (data.damage and data.damage.from)
  local player = ai.player
  local total = 0
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    if B.same(player, to) then
      total = total + Health.recovery(ai, to, 1)
      if source and not source.dead and source ~= to and #to:getCardIds("he") > 0 then
        local gift
        if to == player then
          local _, price = cheapestOwn(ai)
          gift = price
        else
          gift = Income.unknown(ai, to)
        end
        gift = gift or 0
        if source == player then
          total = total + 0.5 * gift
        elseif ai:isFriend(source) then
          total = total - 0.5 * gift
        elseif ai:isEnemy(source) then
          total = total - 1.5 * gift
        else
          total = total - 0.5 * gift
        end
      end
    end
  end
  return total > 0.5
end

local function findGoblet(ai)
  local function find(ids)
    return table.find(ids, function(id) return Fk:getCardById(id, true).name == gobletName end)
  end
  local id = find(ai.room.discard_pile)
  if not id then
    for _, other in ipairs(ai.room:getPresentPlayers()) do
      id = find(other:getCardIds("ej"))
      if id then break end
    end
  end
  if not id or not ai.player:canMoveCardIntoEquip(id, true) then return end
  local owner, area = ai.room:getCardOwner(id), ai.room:getCardArea(id)
  if owner == ai.player and area == Card.PlayerEquip then return end
  if owner == ai.player then return id, 1 end
  if owner and ai:isEnemy(owner) then return id, 8 end
  if owner and ai:isFriend(owner) then return id, 1.5 end
  return id, 6
end

local function wineBurst(ai)
  local player = ai.player
  local wines = table.filter(player:getCardIds("h"), function(id)
    return Fk:getCardById(id).trueName == "analeptic"
  end)
  if #wines <= 1 then return 0 end
  local prices = table.map(wines, function(id) return Cost.value(ai, id) end)
  table.sort(prices)
  local extra = #wines - 1
  local price = 0
  for i = 2, #prices do price = price + prices[i] end
  local best = 0
  for _, id in ipairs(player:getCardIds("h")) do
    local card = Fk:getCardById(id)
    if card.trueName == "slash" then
      for _, target in ipairs(card:getAvailableTargets(player)) do
        if ai:isEnemy(target) then
          local before = Cards.attackBenefit(ai, card, target, nil, player) or 0
          local after = Cards.attackBenefit(ai, card, target, nil, player, extra) or 0
          best = math.max(best, after - before)
        end
      end
    end
  end
  return math.max(0, best - price)
end

-- 乱常: the goblet is the certain gain.  Unlimited wine only changes the
-- result when this seat can already spend more than the normal first wine.
-- The shared three-card peach/wine cap is a real defensive risk, so retain
-- while this side is already low.
local function luanchangValue(ai)
  local _, goblet = findGoblet(ai)
  local burst = wineBurst(ai)
  local risk = ai.player.hp <= 2 and 4 or 0
  for _, other in ipairs(ai.room:getPresentPlayers()) do
    if other ~= ai.player and ai:isFriend(other) and other.hp <= 2 then risk = risk + 2 end
  end
  return (goblet or 0) + burst - risk > 1
end

-- 忽忽 activation: only buy the right to turn the whole area into wine when
-- the seat cannot already answer its own dying with a hand peach/wine.  A
-- recovery prohibition means the removed card could be selected but would not
-- actually save this seat.
local function huhuValue(ai)
  local player = ai.player
  if player.hp > 0 or not Health.canRecover(player) then return false end
  if #Health.selfRescueCards(player) >= 1 - player.hp then return false end
  if #player:getCardIds("he") == 0 then return false end
  local wine = Fk:cloneCard("ziqiao__analeptic")
  return not player:prohibitUse(wine) and not player:isProhibited(player, wine)
end

local function removedCards(ai)
  return table.filter(ai.player:getTableMark(huhuPile), function(id)
    return ai.room:getCardArea(id) == Card.Void
  end)
end

local function huhuOffer(ai)
  local current = frame(ai)
  local target = current and current.target
  if not target or not target.dying or not Health.canRecover(target) then return false end
  local wine = Fk:cloneCard("ziqiao__analeptic")
  if target:prohibitUse(wine) or target:isProhibited(target, wine) then return false end
  if target == ai.player then return #removedCards(ai) > 0 end
  if not ai:isFriend(target) or Health.recovery(ai, target, 1) <= 0 then return false end
  local id, price = Requests.bestCard(removedCards(ai), function(cardId)
    return -Cost.value(ai, cardId)
  end)
  return id ~= nil and price ~= nil and Health.recovery(ai, target, 1) > -price + 1
end

-- 纵恣: only a confirmed enemy whose public resources can actually act is
-- worth the limited skill.  A friendly turn is already played for our side,
-- so controlling it has no separate gain and is retained.
local function zongziTurnValue(ai, target)
  local hand, equip = target:getHandcardNum(), 0
  for _, id in ipairs(target:getCardIds("e")) do
    equip = equip + Board.equipScore(target:getVirtualEquip(id) or Fk:getCardById(id))
  end
  if hand + equip <= 0 then return 0 end
  local draw = Income.drawPhaseCount(ai, target)
  return 0.5 * (hand + draw) * Income.unknown(ai, target) + 2 * equip
end

local function zongziValue(ai)
  local current = frame(ai)
  local target = current and current.target
  if not target or target == ai.player or target.dead or not ai:isEnemy(target) then return false end
  local now = zongziTurnValue(ai, target)
  local windows = {}
  windows[1] = { value = now, chance = Opportunity.nextTurnChance(ai, 0.5) }
  for _, later in ipairs(Opportunity.remainingTurns(ai)) do
    if later ~= target and ai:isEnemy(later) and #later:getPile("ziqiao_quan") > later.hp then
      table.insert(windows, { value = zongziTurnValue(ai, later), chance = 0.80 })
    end
  end
  return now > 3 and Opportunity.worth(ai, now, windows)
end

-- Requests still belong to the acting seat. The turn records which skill
-- transferred control, and the engine identifies the current controller.
function M.controlledBy(player)
  local event = player.room.logic:getCurrentEvent()
  local turn = event and event:findParent(GameEvent.Turn, true)
  if turn and turn.data.who == player then
    return table.find(turn.data.ziqiaoZongziControllers or {}, function(owner)
      return owner:isControlling(player)
    end)
  end
end

function M.controlledPlay(ai, controller)
  local relation = controller and controller.ai
  if not relation or not relation.isEnemy then return end
  local extra = ai.handler and ai.handler.extra_data
  local best, bestScore
  for _, id in ipairs(ai:getEnabledCards()) do
    local card = Fk:getCardById(id)
    if card.trueName == "slash" then
      for _, to in ipairs(card:getAvailableTargets(ai.player, extra)) do
        if to ~= ai.player then
          local score = Cards.attackValue(relation, card, to, nil, ai.player)
          if score and (not bestScore or score > bestScore) then best, bestScore = { id = id, to = to }, score end
        end
      end
    end
  end
  if best then return { card = best.id, targets = { best.to.id } } end
  return ""
end

local function tanpiValue(ai)
  local current = frame(ai)
  local target = current and current.target
  if not target or target.dead or target:isKongcheng() or target:isHandAreaSealed() then return false end
  local card = Fk:cloneCard("ziqiao__archery_attack")
  card.skillName = tanpi
  if target == ai.player then card:addSubcards(target:getCardIds("h")) end
  if not target:canUse(card) then return false end
  -- getAvailableTargets also checks canUse/prohibitUse and starts from the
  -- card's fixed targets where it has any.  AOE has the fixed "all others"
  -- list, so do not substitute the robot seat as the source.
  local targets = card:getAvailableTargets(target)
  if #targets == 0 then return false end

  local jink = Fk:cloneCard("ziqiao__jink")
  local value, unsafe = 0, false
  for _, to in ipairs(targets) do
    local hand = to:getHandcardNum()
    local canRespond = hand > 0 and to:getMark("@@command4_effect-turn") == 0
      and not to:prohibitUse(jink) and not to:isProhibited(to, jink)
    -- No-jink chance decreases as the hand grows.  A seat that cannot use a
    -- Jink (empty hand, prohibited, or no-response) is always hit.
    local noJink = canRespond and 0.85 ^ hand or 1
    local outcome = Damage.assess(ai, to, 1, fk.NormalDamage, {
      source = target, card = card, alreadyChained = true,
    })
    if outcome.unsafe then unsafe = true end
    value = value + Personality.binaryValue(ai, noJink, Damage.value(outcome), 0)
  end

  local hand
  if target == ai.player then
    hand = 0
    for _, id in ipairs(target:getCardIds("h")) do hand = hand + Cost.value(ai, id) end
  else
    hand = target:getHandcardNum() * Income.unknown(ai, target)
  end
  local sign = ai:isEnemy(target) and 1 or (ai:isFriend(target) and -1 or 0)
  return not unsafe and value + sign * hand > 0.5
end

function M.invoke(ai, name, key, _)
  if key ~= "" then return end
  local class = eventClass(ai)
  if name == xingwu and class == fk.EventPhaseStart then return xingwuValue(ai) end
  if name == jiguo and class == fk.Deathed then return jiguoValue(ai) end
  if name == luanchang and class == fk.EventPhaseStart then return luanchangValue(ai) end
  if name == huhu then
    if class == fk.EnterDying then return huhuValue(ai) end
    if class == fk.AskForCardUse then return huhuOffer(ai) end
  end
  if name == zongzi and class == fk.TurnStart then return zongziValue(ai) end
  if name == tanpi and class == fk.TurnEnd then return tanpiValue(ai) end
end

local function chooseCheapest(ai)
  local id = Requests.bestCard(ai:getEnabledCards(), function(cardId)
    return -Cost.value(ai, cardId)
  end)
  if not id then return "" end
  ai:selectCard(id, true)
  return Requests.reply(ai)
end

function M.active(ai, skill, key, fields, extra)
  if skill ~= "choose_cards_skill" then return end
  if key == "#ziqiao_jiguo-give" then
    return chooseCheapest(ai)
  elseif key == "#ziqiao_huhu-wine" then
    if not Health.canRecover(ai.player) then return "" end
    local wine = Fk:cloneCard("ziqiao__analeptic")
    if ai.player:prohibitUse(wine) or ai.player:isProhibited(ai.player, wine) then return "" end
    local own, negOwnPrice = Requests.bestCard(Health.selfRescueCards(ai.player), function(id)
      return -Cost.value(ai, id)
    end)
    local removed = table.filter(ai:getEnabledCards(), function(id)
      return table.contains(extra and extra.expand_pile or {}, id)
    end)
    local id, price = Requests.bestCard(removed, function(cardId)
      local owner = table.find(ai.room:getPresentPlayers(), function(p)
        return table.contains(p:getTableMark(huhuPile), cardId)
      end)
      local risk = 0
      if owner and owner ~= ai.player and ai:isFriend(owner) then
        -- Spending a low-HP ally's removed card is public information; keep a
        -- small risk premium when it is also their last card.
        if owner.hp <= 1 then risk = risk + 3 end
        if #owner:getTableMark(huhuPile) == 1 then risk = risk + 1.5 end
      end
      return -Cost.value(ai, cardId) - risk
    end)
    if not id then return "" end
    local adjusted = -price
    if own and -negOwnPrice <= adjusted then return "" end
    ai:selectCard(id, true)
    return Requests.reply(ai)
  end
end

return M
