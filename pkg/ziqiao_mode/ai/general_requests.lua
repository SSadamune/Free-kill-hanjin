local Actions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_actions"
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_decisions"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local G = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_value"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local H = require "packages.hegemony.util"

local M = {}
local function hand(p) return p:getHandcardNum() end

local function fangquan(ai, to)
  if ai:isFriend(to) and to.faceup then return D.draw(ai, to, 2) + math.min(5, hand(to)) end
end

local function cycle(ai)
  local count = 0
  for _, id in ipairs(ai.player:getCardIds("he")) do
    if not ai.player:prohibitDiscard(id) and Cost.value(ai, id) < Income.unknown(ai, ai.player) then count = count + 1 end
  end
  return count
end

local function lose(ai)
  return math.min(math.max(0, ai.player.hp - 2), math.max(0, cycle(ai) - ai.player:getLostHp()))
end

function M.invoke(ai, name, key, fields)
  local p = ai.player
  if key == "#ziqiao__skill_jin013_1-reveal" then
    local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
    local Reveal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.reactive_reveal"
    if not Reveal.canReveal(p, Fk.skills[name]) or not A.conditionSatisfied(ai.room, p, "fujia") then return false end
    local frame = R.context(ai, name)
    local use = frame and frame.data
    if not use or not use.card then return false end
    local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
    local value = 0
    for _, to in ipairs(use.tos or {}) do
      if ai:isEnemy(to) then
        local old = Cards.damageOutcome(ai, use.card, to, use)
        local new = Cards.damageOutcome(ai, use.card, to, use, p, 0, fk.ThunderDamage)
        value = value + (new and Damage.positionValue(ai, new) or 0) - (old and Damage.positionValue(ai, old) or 0)
      elseif ai:isFriend(to) then return false end
    end
    return value > 0
  elseif key == "#ziqiao__skill_jin002_1-invoke" then
    return cycle(ai) > 0 and (p:isWounded() or lose(ai) > 0)
  elseif key == "#ziqiao__skill_shu013_2-invoke" then
    local ally, value = D.bestFriend(ai, function(to) return fangquan(ai, to) end)
    local card, cost = R.bestCard(p:getCardIds("h"), function(id)
      if not p:prohibitDiscard(id) then return -Cost.value(ai, id) end
    end)
    return ally ~= nil and card ~= nil and value + cost > hand(p) * 1.5
  elseif key == "#ziqiao__skill_wu017_1-response" then
    local event = R.context(ai, name)
    local use = event and event.data.responseToEvent
    return use ~= nil and use.from ~= nil and ai:isEnemy(use.from)
  elseif key == "#ziqiao__skill_han024_2-invoke" then
    return G.value(ai, Exchange.actualGeneral(p, true), p, true) <= 4
  elseif key == "#ziqiao__skill_jin018_1-invoke" then
    local frame = R.context(ai, name)
    return frame ~= nil and ai:isFriend(frame.data.to)
  elseif key == "#ziqiao__skill_qun009_1-invoke" then
    return true
  elseif key == "#ziqiao__skill_qun022a_2-invoke" then
    local card = Fk:cloneCard(fields[4])
    if not card then return false end
    local frame = R.context(ai, name)
    local original = frame and frame.data.tos or {}
    local V = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_values"
    return table.find(p.room:getPresentPlayers(), function(to)
      return not table.contains(original, to) and not p:isProhibited(to, card) and V.card(ai, card, to) > 0
    end) ~= nil
  elseif key == "#ziqiao__em_wei001_zongyu-ask" then
    return #p:getEquipments(Card.SubtypeDefensiveRide) == 0 or #p:getEquipments(Card.SubtypeOffensiveRide) == 0
  elseif key == "#ziqiao__skill_jin024_2-invoke" then
    local to = D.player(ai, fields[3])
    return to ~= nil and ai:isFriend(to) and to.hp == 0
  end
end

local function redistribute(ai, from)
  local changes, given = {}, 0
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    if from ~= to and H.compareKingdomWith(from, to) and given < hand(from) then
      given = given + 1
      changes[to] = Income.drawValue(ai, to, 1)
    end
  end
  if given == 0 then return end
  changes[from] = -Income.unknown(ai, from) * given + Income.handChange(ai, from, -given)
  return Diplomacy.actionScore(ai, changes, 0)
end

local function targetScore(ai, key, extra)
  if key == "#ziqiao__skill_han004_1-choose" then
    return function(to) if hand(to) > 0 then return ai:hostileScore(to, Removal.handLoss(ai, to)) end end
  elseif key == "#ziqiao__skill_wu014_2-target" then
    return function(to) if ai:isFriend(to) then return D.draw(ai, to, 2) + 1 / (hand(to) + 1) end end
  elseif key == "#ziqiao__skill_jin007_1-target" or key == "#ziqiao__skill_jin007_1-invoke" then
    return function(to) return ai:hostileScore(to, Removal.handLoss(ai, to)) end
  elseif key == "#ziqiao__skill_jin007_1-reveal" then
    return function(to)
      local name = (extra.extra_data or {})[tostring(to.id)]
      local value = name and Cost.gainValue(ai, ai.player, Fk:cloneCard(name)) or 0
      return ai:hostileScore(to, value + Removal.handLoss(ai, to))
    end
  elseif key == "#ziqiao__skill_qun017_1-owner" then
    return function(to) return Actions.axe(ai, to) end
  elseif key == "#ziqiao__skill_qun017_1-target" then
    return function(to) return D.slash(ai, to) end
  elseif key == "#ziqiao__skill_wei006_1-target" or key == "#ziqiao__skill_wei006_1-invoke" then
    return function(to)
      if ai:isFriend(to) then
        -- 同一阶段只能跳过一次，失去装备的收益仍单独计算。
        local shensu = to:hasShownSkill("ziqiao__skill_wei008_1") and 0 or 3
        local _, loss = R.bestCard(to:getCardIds("e"), function(id)
          return -Board.equipScore(to:getVirtualEquip(id) or Fk:getCardById(id))
        end)
        if loss then return shensu + loss + Income.equipmentLossDraw(ai, to) end
      end
    end
  elseif key == "#ziqiao__skill_wei032_2-target" or key == "#ziqiao__skill_wei032_2-invoke" then
    return function(to) return redistribute(ai, to) end
  elseif key == "#ziqiao__skill_han022_1-start" or key == "#ziqiao__skill_han022_1-invoke" then
    return function(to)
      local current = ai.room.current
      local value = Diplomacy.resourceScore(ai, current, -hand(current) * Income.unknown(ai, current))
      local cursor = to
      for i = 1, #ai.room:getPresentPlayers() do
        value = value + D.draw(ai, cursor) / i
        cursor = cursor:getNextAlive()
      end
      if ai:isFriend(to) then return value end
    end
  elseif key == "#ziqiao__skill_wu023_1-target" then
    return function(to) return Actions.chain(ai, to) end
  elseif key == "#ziqiao__skill_jin021_1-choose" then
    return function(user)
      local net = 0
      for _, to in ipairs(ai.room:getPresentPlayers()) do
        if H.compareKingdomWith(to, user, false) then
          local risk = hand(to) < 2 and 0.65 or 0.25
          net = net + D.draw(ai, to) * 0.5 - Diplomacy.resourceScore(ai, to, risk * Health.damage(ai, 1))
        end
      end
      return net
    end
  end
end

function M.active(ai, skill, key, fields, extra, cancel)
  if skill == "choose_players_skill" then
    local score = targetScore(ai, key, extra)
    if score then return D.targets(ai, score, cancel and 0 or extra.min_num, extra.num) end
  elseif key == "#ziqiao__imperial_order-discard" or key == "#ziqiao__skill_em_qun010_3-discard" then
    return D.payment(ai, 1)
  elseif key == "#ziqiao__skill_han006_2-target" then
    return Actions.duel(ai)
  elseif key == "#ziqiao__skill_shu013_2-pay" then
    if not D.pay(ai, 1) then return "" end
    return D.targets(ai, function(to) return fangquan(ai, to) end)
  elseif key == "#ziqiao__skill_jin002_1-loss" or key == "#ziqiao__skill_jin022b_1-range" then
    ai.handler:updateInteraction(math.min(extra.max, key == "#ziqiao__skill_jin002_1-loss" and lose(ai) or extra.max))
    return R.reply(ai)
  elseif key == "#ziqiao__skill_jin002_1-discard" then
    return D.payment(ai, math.min(cycle(ai), tonumber(fields[4]) or 1))
  elseif key == "#ziqiao__skill_jin018_1-self" then
    local first, second, best
    local ids = ai:getEnabledCards()
    for i, a in ipairs(ids) do
      for j = i + 1, #ids do
        local b = ids[j]
        local gain = Fk:getCardById(a).type == Fk:getCardById(b).type and Health.selfLoss(ai, 1) or 0
        if not best or gain > best then first, second, best = a, b, gain end
      end
    end
    if not first then return "" end
    ai:selectCard(first, true)
    ai:selectCard(second, true)
    return R.reply(ai)
  elseif key == "#ziqiao__skill_jin018_1-own" then
    return D.payment(ai, 1, nil, function(id)
      return Cost.value(ai, id) * 0.1 - (Fk:getCardById(id).type == Card.TypeBasic and 2 or 0)
    end)
  elseif key == "#ziqiao__skill_han004_1-give" or key == "#ziqiao__skill_qun017_1-discard"
    or key == "#ziqiao__skill_wu023_1-discard-self" or key == "#ziqiao__skill_wei032_2-give" then
    return D.payment(ai, key == "#ziqiao__skill_qun017_1-discard" and 2 or 1)
  end
end

local function fanjian(ai)
  local effect = ai.room.logic:getCurrentEvent():findParent(GameEvent.SkillEffect, true)
  local id = effect and effect.data.cards and effect.data.cards[1]
  if not id then
    ai.room.logic:getEventsOfScope(GameEvent.MoveCards, 1, function(e)
      for _, move in ipairs(e.data) do
        if move.to == ai.player and move.skillName == "ziqiao__skill_wu005_2" and move.moveInfo[1] then
          id = move.moveInfo[1].cardId
          return true
        end
      end
    end, Player.HistoryTurn)
  end
  local cost = 0
  if id then
    for _, cid in ipairs(ai.player:getCardIds("h")) do
      if Fk:getCardById(cid).suit == Fk:getCardById(id).suit then cost = cost + Cost.value(ai, cid) end
    end
  end
  return ai.player.hp == 1 or cost <= Health.selfLoss(ai, 1)
end

function M.choice(ai, name, choices, fields)
  local p, key = ai.player, fields[1]
  if key == "#ziqiao__imperial_order-choice" then
    if table.contains(choices, "imperial_order_reveal") then return "imperial_order_reveal" end
    if not table.contains(choices, "imperial_order_discard") then return "loseHp" end
    local _, price = R.bestCard(p:getCardIds("he"), function(id)
      if Fk:getCardById(id).type == Card.TypeEquip and not p:prohibitDiscard(id) then return -Cost.value(ai, id) end
    end)
    if p.hp > 1 and price and -price > Health.selfLoss(ai, 1) and table.contains(choices, "loseHp") then return "loseHp" end
    return "imperial_order_discard"
  elseif key == "#ziqiao__skill_han004_1-hide" then
    return R.bestOutcome(choices, function(c)
      local deputy = c == "deputyGeneral"
      local general = Exchange.actualGeneral(p, deputy)
      if Fk.generals[general] and table.contains(Fk.generals[general]:getSkillNameList(true), "ziqiao__skill_han004_1") then return 10 end
      return -G.value(ai, general, p, deputy)
    end)
  elseif key == "#ziqiao__skill_jin010_2-choice" then
    local frame = R.context(ai, "ziqiao__skill_jin010_2")
    local hit = frame and D.damage(ai, frame.data.to, frame.data.damageType)
    if not hit then return "" end
    local sources = require("packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_sources").choices(p)
    return R.bestOutcome(choices, function(c)
      local item = sources[tonumber(c:match("^%[(%d+)%]"))]
      if not item then return end
      local price = item.source and 3 or item.retinueId and 5 or 8
      if frame.data.to.hp == frame.data.damage + 1 then price = price * 0.5 end
      return hit - price
    end, 0) or ""
  elseif key == "#ziqiao__skill_wu005_2-choice" then
    return table.contains(choices, "#ziqiao__skill_wu005_2-accept") and fanjian(ai)
      and "#ziqiao__skill_wu005_2-accept" or "#ziqiao__skill_wu005_2-lose"
  elseif key == "#ziqiao__skill_jin023_1-target-group" then
    local effect = ai.room.logic:getCurrentEvent():findParent(GameEvent.SkillEffect, true)
    local other = effect and table.find(effect.data.tos or {}, function(to) return to ~= p end)
    if other and table.contains(choices, "ziqiao__skill_jin023_1-queue") then
      local net = 0
      for _, to in ipairs(H.getFormationRelation(other) or {}) do
        if to ~= other and to ~= p then
          net = net + (D.slash(ai, to) or (ai:isFriend(to) and -Health.damage(ai, 1) or 0))
        end
      end
      if net > 0 then return "ziqiao__skill_jin023_1-queue" end
    end
    return "ziqiao__skill_jin023_1-single"
  elseif key == "#ziqiao__skill_jin024_2-choice" then
    return table.contains(choices, "#ziqiao__skill_jin024_2-opt1") and "#ziqiao__skill_jin024_2-opt1" or choices[1]
  elseif key == "#ziqiao__skill_jin024_2-remove" then
    local to = D.player(ai, fields[3])
    return R.bestOutcome(choices, function(c)
      local weight = Fk.generals[c] and G.value(ai, c, to, c == to.deputyGeneral) or 3
      return ai:isFriend(to) and -weight or weight
    end)
  elseif name == "ziqiao__skill_shuwei052_1" and choices[1]:startsWith("ziqiao_shi_exchange:::") then
    return R.bestOutcome(choices, function(c)
      local slots = c:split(":")
      return G.value(ai, slots[4], p, false) - G.value(ai, slots[5], p, false)
    end)
  end
end

function M.chosen(ai, key, target, areas)
  if key == "#ziqiao__skill_jin007_1-card" or key == "#ziqiao__skill_jin018_1-other" then
    local id = Removal.loot(ai, target, areas)
    return id or -1
  elseif key == "#ziqiao__skill_qun017_1-card" or key == "#ziqiao__skill_wei006_1-card"
    or key == "#ziqiao__skill_jin023_1-equip" then
    local ids = type(areas) == "table" and R.publicCards(areas) or target:getCardIds("e")
    return R.bestCard(ids, function(id)
      return (ai:isFriend(target) and -1 or 1) * Board.equipScore(target:getVirtualEquip(id) or Fk:getCardById(id))
    end)
  elseif key == "#ziqiao__skill_wu023_1-discard" then
    return Removal.choose(ai, target, areas, false)
  elseif key == "#ziqiao__em_wei001_zongyu-card" then
    return R.bestCard(R.publicCards(areas), function(id)
      local owner = ai.room:getCardOwner(id)
      return owner and -Diplomacy.sideValue(ai, owner) or 0
    end)
  end
end

function M.panel(ai, data)
  local key = (data.prompt or ""):split(":")[1]
  local shangyi = key == "#ziqiao__skill_wu017_1-discard"
  if not shangyi and key ~= "#ziqiao__skill_wei011_1-panel" then return end
  local chosen, suits = {}, {}
  for _ = 1, shangyi and 2 or 1 do
    local id = R.bestCard(data.cards, function(cid)
      local c = Fk:getCardById(cid)
      if not table.contains(data.disabled or {}, cid) and not suits[c.suit] then return Cost.value(ai, cid) end
    end)
    if not id then break end
    table.insert(chosen, id)
    suits[Fk:getCardById(id).suit] = true
  end
  return {cards = chosen, choice = shangyi and (#chosen > 0 and "#ziqiao__skill_wu017_1-confirm-discard"
    or "#ziqiao__skill_wu017_1-end") or "#ziqiao__skill_wei011_1-discard"}
end

function M.dialog(ai, component)
  if not component then return end
  local prop = component.prop or component.model and component.model.prop
  if not prop then return end
  local key = (prop.prompt or ""):split(":")[1]
  if key == "#ziqiao__skill_jin007_1-declare" then
    for _, id in ipairs(ai.player:getCardIds("h")) do
      local card = Fk:getCardById(id, true)
      if prop.prompt:find(card:toLogString(), 1, true) then
        local match = table.find(prop.choices, function(c) return Fk.all_card_types[c].trueName == card.trueName end)
        if match then return {match} end
      end
    end
    return {prop.choices[1]}
  elseif key == "#ziqiao__skill_qun009_1-choice" or key == "#ziqiao__skill_wei041_1-keep"
    or key == "#ziqiao__skill_han024_2-choose" then
    local function value(c) return G.value(ai, c, ai.player, true) end
    local best, gain = R.bestOutcome(prop.candidates, value)
    if key ~= "#ziqiao__skill_qun009_1-choice" then return {general = best} end
    local change = "#ziqiao__skill_qun009_1-opt-change"
    if table.contains(prop.actions, change) and gain > value(Exchange.actualGeneral(ai.player, true)) then
      return {general = best, action = change}
    end
    local worst = R.bestOutcome(prop.candidates, function(c) return -value(c) end)
    return {general = worst, action = "#ziqiao__skill_qun009_1-opt-remove"}
  end
end

return M
