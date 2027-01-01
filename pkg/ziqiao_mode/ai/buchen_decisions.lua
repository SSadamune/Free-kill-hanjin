local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_decisions"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Marker = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Lower = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.lower.util"
local M = {}

local function hand(to) return to:getHandcardNum() end

local function turn(ai, to)
  if ai:isFriend(to) then return D.draw(ai, to, 2) + math.min(hand(to), 5) + (to.faceup and 2 or 0) end
end

local function coin(ai, to)
  local value = D.draw(ai, to, 2)
  if ai:isFriend(to) then return value + 1 / (1 + hand(to)) end
  return ai:isEnemy(to) and -math.abs(value) or 0
end

local function move(ai, owner, id, dest, name)
  local best
  for _, cid in ipairs(id and {id} or owner:getCardIds("ej")) do
    for _, to in ipairs({owner:getNextAlive(), owner:getLastAlive()}) do
      local card = owner:getVirtualEquip(cid) or Fk:getCardById(cid)
      if (not dest or dest == to) and (not name or name == Fk:translate(card.name))
        and owner ~= to and owner:canMoveCardInBoardTo(to, cid) then
        local score = Board.moveScore(ai, owner, to, cid)
        if score and (not best or score > best) then best = score end
      end
    end
  end
  return best
end

local function route(ai, to, dir)
  local nextSeat = dir == ai.player:getNextAlive() and Player.getNextAlive or Player.getLastAlive
  local value, cursor = 0, dir
  while cursor ~= to and cursor ~= ai.player do
    value = value + D.draw(ai, cursor)
    cursor = nextSeat(cursor)
  end
  return value
end

local function visibleSkills(to)
  local seen, n = {}, 0
  for _, sk in ipairs(to:getAllSkills()) do
    local name = sk:getSkeleton().name
    if sk.visible and not seen[name] and to:hasShownSkill(name) then n, seen[name] = n + 1, true end
  end
  return n
end

local function rush(ai, to)
  local attack = D.slash(ai, to)
  if not attack or ai.player.hp <= 1 then return end
  local n = (Lower.inArray(to) and 1 or 0) + (to:isWounded() and 0 or 1)
    + (visibleSkills(to) > visibleSkills(ai.player) and 1 or 0)
  return attack + Income.drawValue(ai, ai.player, math.max(1, n))
    - Health.selfLoss(ai, 1) * math.min(0.85, 0.2 * hand(to))
end

local function zhongyi(ai)
  local p = ai.player
  if p.hp <= 1 or p:isNude() then return false end
  local _, cost = R.bestCard(p:getCardIds("he"), function(id) return -Cost.value(ai, id) end)
  local seen, worth = {}, false
  local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
  ai.room.logic:getEventsOfScope(GameEvent.UseCard, 1, function(e)
    local use = e.data
    if J.isDamageCard(use.card) and #(use.cardsResponded or {}) > 0 and not seen[use.card.name] then
      seen[use.card.name] = true
      local card = Fk:cloneCard(use.card.name)
      card.skillName = "ziqiao__skill_wuhan062_1"
      if p:prohibitUse(card) then return false end
      for _, to in ipairs(card:getAvailableTargets(p, {bypass_times = true})) do
        local value = Cards.scoreTarget(ai, card, to)
        if value and value + cost > Health.selfLoss(ai, 0.25) then worth = true return true end
      end
    end
    return false
  end, Player.HistoryTurn)
  return worth
end

local function takeTurn(ai, to)
  if not to or not ai:isFriend(to) then return false end
  local attack = table.find(ai.room:getPresentPlayers(), function(v)
    return to:inMyAttackRange(v) and D.slash(ai, v, to)
  end)
  return attack ~= nil and (to.hp > 1 or hand(to) + 2 <= to:getMaxCards())
end

function M.invoke(ai, name)
  local p = ai.player
  if name == "ziqiao__skill_am_qunhan068_2" or name == "ziqiao__skill_am_weishujin028_1"
    or name == "ziqiao__skill_jinqun078_1" or name == "ziqiao__skill_weijin053_2" then
    return Income.unknown(ai, p) > 0
  elseif name == "ziqiao__skill_jin086_1" or name == "ziqiao__skill_qunwei066_2" then
    return true
  elseif name == "ziqiao__skill_hanjin057_1" then
    local frame = R.context(ai, name)
    local n = frame and #(frame.data.tos or {}) or 1
    return n <= #table.filter(ai.room:getPresentPlayers(), function(to) return ai:isEnemy(to) end)
  elseif name == "ziqiao__skill_han038_1" then
    local frame = R.context(ai, name)
    local to = frame and frame.target
    if not to then return false end
    return Cards.isHarmful(frame.data.card) and ai:isFriend(to) or
      (not Cards.isHarmful(frame.data.card) and ai:isEnemy(to))
  elseif name == "ziqiao__skill_jinhan092_1" then
    local frame = R.context(ai, name)
    return frame ~= nil and ai:isFriend(frame.target)
  elseif name == "ziqiao__skill_jinqun079_1" then
    local n = p:usedSkillTimes(name, Player.HistoryTurn) + 1
    return n == 1 or Removal.discardLoss(ai, p, n) < Income.unknown(ai, p)
  elseif name == "ziqiao__skill_qunhan026_1" then
    local frame = R.context(ai, name)
    local to = frame and frame.data.to
    return to ~= nil and ai:isEnemy(to) and (not to:isNude() or D.slash(ai, to:getNextAlive()) ~= nil
      or D.slash(ai, to:getLastAlive()) ~= nil)
  elseif name == "ziqiao__skill_shuwei052_1" then
    return D.bestFriend(ai, function(to) return turn(ai, to) end) ~= nil
  elseif name == "ziqiao__skill_weijin069_2" then
    local low = hand(p)
    for _, to in ipairs(ai.room:getPresentPlayers()) do low = math.min(low, hand(to)) end
    return hand(p) <= low + 1 or hand(p) <= 2
  elseif name == "ziqiao__skill_am_jinwei003_2" then
    return R.bestOutcome(ai.room:getOtherPlayers(p), function(to)
      if hand(to) <= hand(p) then return D.exchange(ai, to) end
    end, 0) ~= nil
  elseif name == "ziqiao__skill_jin027_1" then
    return p:getMaxCards() > 1 and table.find(ai.room:getOtherPlayers(p), function(to)
      return ai:isEnemy(to) and not to:isNude()
    end) ~= nil
  elseif name == "ziqiao__skill_qun086_1" then
    local deputy = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange").actualGeneral(p, true)
    return require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_value").value(ai, deputy, p, true) <= 4
  elseif name == "ziqiao__skill_wei077_1" then
    return takeTurn(ai, ai.room.current)
  elseif name == "ziqiao__skill_wuhan062_1" then
    return zhongyi(ai)
  end
end

local function targets(ai, key, fields, extra, cancel)
  local p = ai.player
  local score
  if key == "#ziqiao_liuzhuan-targets" then
    score = function(to) return coin(ai, to) end
  elseif key == "#ziqiao_huanchao-turn" then
    score = function(to) return turn(ai, to) end
  elseif key == "#ziqiao_yueyuan-targets" or key == "#ziqiao_hengzi-remove" then
    score = function(to)
      if to == p or ai:isFriend(to) then return -10 end
      return ai:hostileScore(to, (to == ai.room.current and 6 or 1) + hand(to))
    end
  elseif key == "#ziqiao_zhidao-target" then
    score = function(to) return (D.slash(ai, to) or 0) + (ai:hostileScore(to, #to:getCardIds("he")) or 0) end
  elseif key == "#ziqiao__wenji-target" then
    score = function(to)
      if ai:isFriend(to) then return hand(to) > hand(p) and 3 or 0 end
      return ai:hostileScore(to, 1 + 1 / math.max(1, hand(to)))
    end
  elseif key == "#ziqiao_qizhi-target" then
    score = function(to)
      if to == p then return Income.unknown(ai, p) - Removal.discardLoss(ai, p, 1) end
      local _, loss = Removal.pick(ai, to, "he", false)
      if loss then return loss + D.draw(ai, to) end
    end
  elseif key == "#ziqiao_fuhai-from" then
    score = function(to) return move(ai, to) end
  elseif key == "#ziqiao_fuhai-to" then
    local owner = D.player(ai, fields[2])
    score = function(to) return move(ai, owner, nil, to, fields[4]) end
  elseif key == "#ziqiao__zhiyan-target" then
    score = function(to)
      if ai:isFriend(to) then return D.draw(ai, to) + Health.recovery(ai, to, 1) * 0.25 end
    end
  elseif key == "#ziqiao_guifa-damage" or key == "#ziqiao_zhuanxing-damage" or key == "#ziqiao_zhefu-target" then
    score = function(to)
      return D.damage(ai, to, key == "#ziqiao_guifa-damage" and fk.ThunderDamage or fk.NormalDamage)
    end
  elseif key == "#ziqiao_zhusai-target" or key == "#ziqiao_dujin-slash" then
    local source = key == "#ziqiao_dujin-slash" and ai.room.current or p
    score = function(to) return D.slash(ai, to, source) or (ai:isFriend(to) and -10 or 0) end
  elseif key == "#ziqiao_xuming-target" then
    score = function(to) return math.max(route(ai, to, p:getNextAlive()), route(ai, to, p:getLastAlive())) end
  elseif key == "#ziqiao_xuming-direction" then
    score = function(to) return route(ai, D.player(ai, fields[2]), to) end
  elseif key == "#ziqiao_jianshu-ally" then
    score = function(to) return ai:isFriend(to) and 1 + visibleSkills(to) or 0 end
  elseif key == "#ziqiao_qingzhong-exchange" or key == "#ziqiao_zhaoxin-swap" then
    score = function(to) return to == p and 0 or D.exchange(ai, to) end
  elseif key == "#ziqiao_yongyi-target" then
    score = function(to) return ai:hostileScore(to, visibleSkills(to) + Health.damage(ai, 1) / math.max(1, to.hp)) end
  elseif key == "#ziqiao_xuelu-target" then
    score = function(to) return ai:hostileScore(to, Removal.discardLoss(ai, to, math.min(tonumber(fields[4]) or 1, #to:getCardIds("he")))) end
  elseif key == "#ziqiao_yidu-target" then
    score = function(to) return ai:hostileScore(to, Removal.handLoss(ai, to, hand(to))) end
  elseif key == "#ziqiao-chenglue-fish" then
    score = function(to) return ai:isFriend(to) and ai:supportScore(to, Marker.yinyangfish + 1 / (1 + hand(to))) or 0 end
  elseif key == "#ziqiao_baolie-targets" then
    score = function(to)
      if ai:isFriend(to) then return -20 end
      return (ai:hostileScore(to, to:isNude() and 0 or 2) or 0) - math.min(hand(to), 4) * Health.selfLoss(ai, 0.2)
    end
  elseif key == "#ziqiao_jixian-target" then
    score = function(to) return rush(ai, to) end
  end
  if score then return D.targets(ai, score, cancel and 0 or extra.min_num, extra.num) end
end

local function guanwei(ai, to)
  if not ai:isFriend(to) then return "" end
  local suit
  ai.room.logic:getEventsOfScope(GameEvent.UseCard, 1, function(e)
    if e.data.from == to then suit = e.data.card.suit return true end
  end, Player.HistoryPhase)
  local draw = Income.drawValue(ai, to, 2)
  local play = math.min(hand(to), 4) * 1.5
  return D.payment(ai, 1, math.max(draw, play), function(id)
    return Cost.value(ai, id) - (Fk:getCardById(id).suit == suit and math.min(draw, play) or 0)
  end)
end

local function rescue(ai)
  local suits, missing = {}, 4
  for _, id in ipairs(ai:getEnabledCards()) do
    local card = Fk:getCardById(id)
    if card.suit ~= Card.NoSuit and (not suits[card.suit] or Cost.value(ai, id) < Cost.value(ai, suits[card.suit])) then
      if not suits[card.suit] then missing = missing - 1 end
      suits[card.suit] = id
    end
  end
  if missing > 0 then return D.payment(ai, 4) end
  for _, id in pairs(suits) do ai:selectCard(id, true) end
  return R.reply(ai)
end

local cheap = {
  ["#ziqiao_wenji-show"] = true, ["#ziqiao_wenji-return"] = true, ["#ziqiao_qizhi-self"] = true,
  ["#ziqiao_weigu-discard"] = true, ["#ziqiao_quanji-discard"] = true, ["#ziqiao_xingshen-discard"] = true,
  ["#ziqiao_zhuanxing-slash"] = true, ["#ziqiao_zhuanxing-supply"] = true, ["#ziqiao_huomai-remove"] = true,
}

-- The original caster keeps ownership. Evaluate cancelling all targets against
-- each legal replacement, accounting for both the caster and the chosen seat.
local function jiezhao(ai, extra)
  local frame = R.context(ai, "ziqiao__skill_jin038_1")
  local use = frame and frame.data.use
  if not use or not use.from then return "" end
  local N = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
  local best, target, value = nil, nil, -N.prevent(ai, use, use.tos)
  for _, name in ipairs(extra.trick_names or {}) do
    local card = Fk:cloneCard(name)
    for _, id in ipairs(extra.legal_targets[name] or {}) do
      local to = ai.room:getPlayerById(id)
      local alt = {from = use.from, card = card, tos = {to}}
      local score = -N.prevent(ai, alt, alt.tos)
      if score > value then best, target, value = name, to, score end
    end
  end
  if not best then return "" end
  ai.handler:updateInteraction(best)
  if not table.contains(ai:getEnabledTargets(), target) then return "" end
  ai:selectTarget(target, true)
  return R.reply(ai)
end

function M.active(ai, skill, key, fields, extra, cancel)
  if key == "#ziqiao_jiezhao-pick" then return jiezhao(ai, extra) end
  if skill == "choose_players_skill" then return targets(ai, key, fields, extra, cancel) end
  local p = ai.player
  if key == "#ziqiao_liuzhuan-store" then
    local card = Fk:cloneCard("ex_nihilo")
    local slots = #table.filter(ai.room:getPresentPlayers(), function(to)
      return not p:isProhibited(to, card) and coin(ai, to) > 0
    end) - #p:getPile("ziqiao_liuba_bi")
    if slots <= 0 then return "" end
    return D.payment(ai, math.min(slots, extra.num), nil, function(id) return -Cost.value(ai, id) end)
  elseif cheap[key] then
    return D.payment(ai, math.max(1, extra.min_num or 1))
  elseif key == "#ziqiao_gongqin-discard" then
    return rescue(ai)
  elseif key == "#ziqiao__skill_weijin053_2-discard" or key == "#ziqiao__skill_weijin053_2-discard-opt" then
    local n = cancel and 0 or extra.min_num or 0
    if n > 0 then return D.payment(ai, n) end
    return D.payment(ai, 1, 1)
  elseif key == "#ziqiao_huisheng-show" then
    return D.payment(ai, extra.min_num, p.hp > 1 and Health.selfLoss(ai, 1) * extra.min_num or nil)
  elseif key == "#ziqiao_quanji-place" then
    if not D.pay(ai, 1, nil, function(id) return -Cost.value(ai, id) end) then return "" end
    return D.targets(ai, function(to) return ai:hostileScore(to, 1 + #to:getCardIds("he")) end)
  elseif key == "#ziqiao_xuchuan-card" then
    local to = D.player(ai, fields[3])
    if not to or not ai:isFriend(to) then return "" end
    local id = R.bestCard(ai:getEnabledCards(), function(cid)
      local card = Fk:getCardById(cid)
      if card.trueName ~= "jink" and card.trueName ~= "nullification" and not to:prohibitUse(card) then
        return Cost.gainValue(ai, to, card)
      end
    end)
    if not id then return "" end
    ai:selectCard(id, true)
    return R.reply(ai)
  elseif key == "#ziqiao_xuelu-discard" then
    return D.payment(ai, 1, nil, function(id)
      local c = Fk:getCardById(id)
      return Cost.value(ai, id) - (c.color == Card.Red and c.type == Card.TypeBasic and Income.unknown(ai, p) or 0)
    end)
  elseif key == "#ziqiao-zhefu-discard" then
    return D.payment(ai, 1, p.hp > 1 and Health.selfLoss(ai, 1) or nil)
  elseif key == "#ziqiao_huomai-place" then
    return D.payment(ai, 1, nil, function(id)
      local risk = #p:getPile("ziqiao_yang_huo") + 1 >= hand(p) and ai.room:getCardArea(id) == Card.PlayerHand
      return Cost.value(ai, id) + (risk and Health.selfLoss(ai, 1) or 0)
    end)
  elseif key == "#ziqiao_shante-damage" then
    local frame = R.context(ai, "ziqiao__skill_jin039_1")
    local value = frame and D.damage(ai, frame.data.to, frame.data.damageType)
    if not value then return "" end
    return D.payment(ai, 1, value)
  elseif key == "#ziqiao_tongjun-offer" then
    local to = D.player(ai, fields[3])
    return D.payment(ai, 1, Income.unknown(ai, p), function(id)
      if ai:isFriend(to) and Fk:getCardById(id).trueName == "peach" then return 0 end
      return Cost.value(ai, id)
    end)
  elseif key == "#ziqiao_xishe-slash" then
    local to = D.player(ai, fields[3])
    local value = to and D.slash(ai, to)
    return value and D.payment(ai, 1, value * (to.hp < p.hp and 1.5 or 1)) or ""
  elseif key == "#ziqiao_pianan-jink" then
    local natural = table.find(p:getCardIds("h"), function(id)
      local c = Fk:getCardById(id)
      return c.trueName == "jink" and not p:prohibitUse(c) and not p:prohibitResponse(c)
    end)
    local budget = natural and Cost.value(ai, natural) or (p.hp > 1 and Health.selfLoss(ai, 1) or nil)
    return D.payment(ai, 1, budget, function(id)
      local price = Cost.value(ai, id)
      for _, other in ipairs(p:getCardIds("h")) do
        if other ~= id and Fk:getCardById(other).color == Fk:getCardById(id).color then
          price = price + Cost.value(ai, other) * 0.25
        end
      end
      return price
    end)
  elseif key == "#ziqiao_guanwei-cost" then
    return guanwei(ai, D.player(ai, fields[3]))
  elseif skill == "distribution_select_skill" and extra.skillName == "ziqiao__skill_am_jin039_2" then
    local ally = table.find(extra.targets, function(id) return ai:isFriend(ai.room:getPlayerById(id)) end)
    if not D.pay(ai, 1, nil, function(id) return (ally and -1 or 1) * Cost.value(ai, id) end) then return "" end
    return D.targets(ai, function(to)
      local gain = D.draw(ai, to)
      if ai:isEnemy(to) then
        for _, victim in ipairs({to:getNextAlive(), to:getLastAlive()}) do
          if ai:isFriend(victim) and victim.hp == 1 and hand(to) > 0 then
            gain = gain + Health.damage(ai, 1)
            break
          end
        end
      end
      return gain
    end, 1)
  end
end

local function specialize(ai, choices)
  local p, current = ai.player, ai.room.current
  local _, hit = R.bestOutcome(ai.room:getPresentPlayers(), function(to) return D.damage(ai, to) end, 0)
  return R.bestOutcome(choices, function(option)
    local supply = option == "ziqiao_zhuanxing_supply"
    local _, cost = R.bestCard(p:getCardIds("he"), function(id)
      local card = Fk:getCardById(id)
      if not supply or card.color == Card.Black and card.type ~= Card.TypeTrick then return -Cost.value(ai, id) end
    end)
    if not cost then return end
    if supply then return Income.drawValue(ai, p, 3) - Income.blockDraw(ai, current) + cost end
    if current.hp > 1 and hit > 0 then return hit - Health.damage(ai, 1) + cost end
  end, 0)
end

local function zifengValue(ai)
  local p, current = ai.player, ai.room.current
  local reversed = Delayed.hasJuxian(ai, p)
  local heart = Cost.effectable(p, "ziqiao__skill_wu011_2") and 0.5 or 0.25
  local skip = reversed and heart or 1 - heart
  local reward = 0
  if reversed then
    reward = Income.drawValue(ai, p, 1)
    local _, payment = R.bestCard(p:getCardIds("he"), function(id)
      if not p:prohibitDiscard(id) then return -Cost.value(ai, id) end
    end)
    if payment then
      for _, to in ipairs(ai.room:getOtherPlayers(p)) do
        local hit = Damage.enemyBenefit(ai, to, 1, fk.NormalDamage, { source = p })
        if hit then reward = math.max(reward, hit + payment) end
      end
    end
  end
  local phase = 2 + math.min(hand(p), 6) + 1.5 * Income.unknown(ai, p)
  local pending = reward + Personality.binaryValue(ai, skip, -phase)
  -- Once per turn. Only intervening turns can offer a new Jink before
  -- our next judgement. Each gives an estimated 20% chance to reclaim.
  local turns = 0
  if current and (current ~= p or p.phase > Player.Judge) then
    local seat = current:getNextAlive()
    while seat ~= p and seat ~= current and turns < #ai.room.players do
      turns = turns + 1
      seat = seat:getNextAlive()
    end
  end
  return Personality.binaryValue(ai, 1 - 0.8 ^ turns, Income.drawValue(ai, p, 1), pending)
end

function M.choice(ai, name, choices, fields)
  local p, key = ai.player, fields[1]
  if key == "#ziqiao_shanzhuan-choice" then
    local current = ai.room.current
    if not ai:isEnemy(current) or Delayed.hasJuxian(ai, current) then return "" end
    local C = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.caoshuang"
    local pending = current:getTableMark("ziqiao_shanzhuan-phase")
    local function duplicate(name)
      return current:hasDelayedTrick("ziqiao__" .. name) or current:hasDelayedTrick(name)
        or table.contains(pending, name)
    end
    -- 每项仅一次。保留接近三张牌的未来控制机会，余项越少越谨慎。
    local unit = Diplomacy.pointsPerCard
    local reserve = (2.8 + 0.5 * #p:getTableMark(C.mark)) * unit
    local draws = current:canSkip(Player.Draw) and not duplicate("supply_shortage")
      and Income.drawPhaseCount(ai, current) or 0
    local skip = Protection.visible(ai, current, "ziqiao__skill_wu011_2") and 0.5 or 0.75
    -- 留在手里的牌下轮还能用，只估算本轮出牌节奏和超上限的实际损失。
    local available = hand(current) + draws
    local tempo = math.min(3, available * 0.45)
    local overflow = current:canSkip(Player.Discard) and math.max(0, available - current:getMaxCards()) or 0
    local play = Personality.binaryValue(ai, skip, (tempo + overflow) * unit)
    local gains = { indulgence = current:canSkip(Player.Play) and play or 0,
      supply_shortage = draws > 0 and Income.blockDraw(ai, current) or 0 }
    local lost = {
      hand = Income.drawValue(ai, p, 2),
      hp = Health.baseUnit(ai) * 0.6,
      equip = unit * math.max(1, hand(p) + 2 - p:getMaxCards()),
    }
    return R.bestOutcome(choices, function(option)
      local field, trick = option:match("^ziqiao_shanzhuan_(%w+)_(.+)")
      if not field or duplicate(trick) or gains[trick] <= 0 then return end
      local function size(to)
        return field == "hp" and to.hp or field == "hand" and hand(to) or #to:getCardIds("e")
      end
      local maximum = -math.huge
      for _, to in ipairs(ai.room:getPresentPlayers()) do
        if to ~= p then maximum = math.max(maximum, size(to)) end
      end
      -- 并列时两种条件均不满足，仍需给以后落后的局面留出余量。
      local weight = size(p) > maximum and -0.4 or size(p) == maximum and 0.5 or 1.5
      return gains[trick] - reserve - weight * lost[field]
    end, 0) or ""
  elseif name == "ziqiao__skill_wu122_1" and choices[1] and choices[1]:startsWith("ziqiao_zhuanxing_") then
    return specialize(ai, choices) or ""
  elseif table.contains(choices, "ziqiao_kongyin_limit") then
    return hand(p) >= p:getMaxCards() and "ziqiao_kongyin_limit" or "draw1"
  elseif table.contains(choices, "ziqiao_zhusai_take") then
    local adjacent = {p:getNextAlive(), p:getLastAlive()}
    return table.find(adjacent, function(to) return ai:isFriend(to) end) and "ziqiao_zhusai_take" or "ziqiao_zhusai_attack"
  elseif key == "#ziqiao_jingde-reveal" then
    return table.find(choices, function(c) return c:startsWith("ziqiao_jingde_source_") end) or choices[1]
  elseif table.contains(choices, "ziqiao_jianshu_exchange") then
    return visibleSkills(p) <= 1 and "ziqiao_jianshu_exchange" or "ziqiao_jianshu_change"
  elseif key == "#ziqiao_weigu-choice" then
    return Income.unknown(ai, p) > 0 and "draw1" or "discard1"
  elseif key == "#ziqiao_yongyi-choice" then
    return p.hp > 3 and visibleSkills(p) > 3 and "loseHp" or "ziqiao_yongyi_hide"
  elseif key == "#ziqiao_yongyi-hide" then
    local to = D.player(ai, fields[3])
    local G = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_value"
    return R.bestOutcome(choices, function(pos) return G.value(ai, to[pos], to, pos == "deputyGeneral") end)
  elseif table.contains(choices, "ziqiao_zifeng_take") then
    return "ziqiao_zifeng_take"
  elseif table.contains(choices, "ziqiao_zifeng_place") then
    return zifengValue(ai) > 0 and "ziqiao_zifeng_place" or ""
  elseif key == "#ziqiao_guanwei-phase" then
    local to = D.player(ai, fields[3])
    return hand(to) > 3 and "phase_play" or "phase_draw"
  end
end

function M.chosen(ai, key, target, areas)
  if key == "#ziqiao_kongyin-next" or key == "#ziqiao_huisheng-gain" then
    return R.bestCard(R.publicCards(areas), function(id) return Cost.value(ai, id) end)
  elseif key == "#ziqiao_kongyin-discard" then
    return R.bestCard(R.publicCards(areas), function(id) return -Cost.value(ai, id) end)
  elseif key == "#ziqiao_fuhai-card" then
    return R.bestCard(R.publicCards(areas), function(id) return move(ai, target, id) end)
  elseif key == "#ziqiao_qizhi-card" or key == "#ziqiao_baolie-discard" or key == "#ziqiao_xuelu-cards"
    or key == "#ziqiao_yidu-reveal" then
    return Removal.choose(ai, target, areas, false)
  elseif key == "#ziqiao_buchen-gain" or key == "#ziqiao_tongjun-take" then
    return Removal.loot(ai, target, areas)
  end
end

function M.poxi(ai, data)
  local extra = data.extra_data or {}
  local key = (extra.prompt or ""):split(":")[1]
  if data.type ~= "ziqiao_jianshu" and key ~= "#ziqiao_xuelu-cards" and key ~= "#ziqiao_yidu-reveal"
    and key ~= "#ziqiao_fuhai-card" and key ~= "#ziqiao_kongyin-discard" then return end
  local to = D.player(ai, extra.to)
  local ids, selected = R.publicCards({card_data = data.data}), {}
  local function hidden(id) return (extra.visible_data or {})[tostring(id)] == false end
  for _ = 1, extra.max or 1 do
    local id = R.bestCard(ids, function(cid)
      if key == "#ziqiao_fuhai-card" then return move(ai, to, cid) end
      if key == "#ziqiao_yidu-reveal" and selected[1] and (hidden(cid) or selected[1] == -1
        or Fk:getCardById(selected[1]).color ~= Fk:getCardById(cid).color) then return end
      if hidden(cid) then return Income.unknown(ai, to) end
      if data.type == "ziqiao_jianshu" or key == "#ziqiao_kongyin-discard" then return -Cost.value(ai, cid) end
      return (ai:isFriend(to) and -1 or 1) * Cost.gainValue(ai, to, Fk:getCardById(cid))
    end)
    if not id then break end
    table.insert(selected, hidden(id) and -1 or id)
    table.removeOne(ids, id)
    if key == "#ziqiao_xuelu-cards" and not ai:isEnemy(to) then break end
  end
  return selected
end

function M.arrange(ai, data)
  local order = data.prompt == "#ziqiao_kanzhen-order"
  if not order and data.prompt ~= "#ziqiao-zongxuan-order" then return end
  local ids = table.simpleClone(data.cards[1])
  local nextSeat = ai.room.current:getNextAlive()
  local friendly = ai:isFriend(nextSeat)
  local function rank(id)
    if order and Fk:getCardById(id).trueName == "slash" then return 100 end
    return (friendly and 1 or -1) * Cost.value(ai, id)
  end
  table.sort(ids, function(a, b) return rank(a) > rank(b) end)
  if order then return {ids, {}} end
  local top = {}
  while #ids > 0 and #top < data.capacities[2] and rank(ids[1]) > (friendly and 3 or -3) do
    table.insert(top, table.remove(ids, 1))
  end
  return {ids, top}
end

return M
