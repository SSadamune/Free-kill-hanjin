local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_simayi"
local Placement = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mount_placement"
local Fangzhu = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.fangzhu"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
local Judgment = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.judgment"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local gifts = S.gifts
local M = {}

local function crownValue(ai)
  local room, p = ai.room, ai.player
  local function crown(id) return Fk:getCardById(id).name == "ziqiao__xuwang_zhimian" end
  local id = table.find(room.discard_pile, crown)
  for _, other in ipairs(room:getPresentPlayers()) do
    id = id or table.find(other:getCardIds("ej"), crown)
  end
  if not id or not Placement.canPut(p, id, p) then return 0 end
  local gain = 2 * Income.unknown(ai, p)
  if p:getHandcardNum() >= p:getMaxCards() - 1 then gain = gain - Income.unknown(ai, p) end
  if not p:hasEmptyEquipSlot(Card.SubtypeTreasure) then
    local loss = math.huge
    for _, old in ipairs(p:getEquipments(Card.SubtypeTreasure)) do loss = math.min(loss, Cost.value(ai, old)) end
    gain = gain - loss
  end
  local owner = room:getCardOwner(id)
  if owner and owner ~= p then gain = gain - ai:attitude(owner) * 2 * Income.unknown(ai, owner) end
  return gain
end

function M.zhibian(ai)
  local p, n = ai.player, S.limit(ai.player)
  if n <= 0 then return false end
  local window = S.window(ai.room, p)
  -- Losing the last slot also disables retrieval of future flag payments.
  local horizon = math.min(3, #ai.room:getPresentPlayers() / 2)
  local loss = horizon * Income.unknown(ai, p)
  if n == 1 then loss = loss + Health.baseUnit(ai) end
  if window[n] then loss = loss + Cost.value(ai, window[n]) end
  local turn = p.faceup and Fangzhu.turnValue(ai, p) or 0
  return turn + crownValue(ai) > loss
end

-- A payment remains usable while it is inside the private bottom window.
-- Losing a use, displacing a visible card, or paying a pure response still costs us.
local function paymentCost(ai, id)
  local p = ai.player
  local cost = Cost.value(ai, id)
  local n = S.limit(p)
  if n <= p:getMark(S.used) or not p:hasShownSkill(S.bottom) then return cost end
  local last = S.window(ai.room, p)[n]
  local displaced = last and Cost.value(ai, last) or 0
  return cost * 0.45 + 0.15 * displaced
end

local function cycle(ai, payment, ids)
  local p, hand, other = ai.player, {}, {}
  local unit = Income.unknown(ai, p)
  local gain = {}
  for _, id in ipairs(ids) do
    if id ~= payment and Fk.skills[gifts.wu]:cardFilter(p, id, {}, {}) then
      gain[id] = unit - Cost.replacementValue(ai, id)
      table.insert(ai.room:getCardArea(id) == Card.PlayerHand and hand or other, id)
    end
  end
  local function fill(pool, selected, score)
    table.sort(pool, function(a, b) return gain[a] > gain[b] end)
    for _, id in ipairs(pool) do
      if #selected >= p.maxHp or gain[id] <= 0 then break end
      table.insert(selected, id)
      score = score + gain[id]
    end
    return {cards = selected, value = score}
  end
  local best = fill(table.connect(hand, other), {}, 0)
  -- 〖制衡〗检查是否弃光手牌时，旗的消耗已置于牌堆底。
  if #hand > 0 and #hand == p:getHandcardNum() - 1 and #hand <= p.maxHp then
    local total = unit
    for _, id in ipairs(hand) do total = total + gain[id] end
    local all = fill(other, hand, total)
    if all.value > best.value then best = all end
  end
  if #best.cards > 0 then return best end
end

local function lianji(ai, payment, ids)
  local p, original, best = ai.player, Fk.skills[gifts.han]
  local attacks = table.filter(p:getCardIds("h"), function(id)
    return id ~= payment and Fk:getCardById(id).trueName == "slash"
  end)
  if #attacks == 0 then return end
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    if ai:isEnemy(to) and to:getMark("ziqiao_skill_han006_1_next_damage-turn") == 0 then
      for _, attack in ipairs(attacks) do
        local slash = Fk:getCardById(attack)
        if p:canUseTo(slash, to) then
          local before = Cards.attackBenefit(ai, slash, to)
          local after = Cards.attackBenefit(ai, slash, to, nil, p, 1)
          if before and after and after > before then
            local id, score = R.bestCard(ids, function(cid)
              if cid ~= attack and cid ~= payment and original:cardFilter(p, cid, {}, {})
                and original:targetFilter(p, to, {}, {cid}) then
                local gift = Cost.gainValue(ai, to, Fk:getCardById(cid))
                return after - before + Diplomacy.actionScore(ai, {[to] = gift}, -Cost.value(ai, cid))
              end
            end)
            if id and (not best or score > best.value) then best = {cards = {id}, target = to, value = score} end
          end
        end
      end
    end
  end
  return best
end

local function plan(ai, payment, names, ids)
  local best
  for _, name in ipairs(names) do
    local key = name == gifts.wu and "wu" or name == gifts.han and "han"
    if key and S.canBorrow(ai.player, key) and Fk.skills[name]:canUse(ai.player) then
      local choose = key == "wu" and cycle or lianji
      local action = choose(ai, payment, ids)
      if action then
        action.value = action.value - paymentCost(ai, payment)
        action.skill, action.payment = name, payment
        if not best or action.value > best.value then best = action end
      end
    end
  end
  return best
end

function M.play(ai, stage)
  if not ai.player:hasShownSkill(S.banner) or not table.contains(ai:getEnabledSkills(), S.banner) then return end
  local ids = ai.player:getCardIds("he")
  ai:selectSkill(S.banner, true)
  local best
  for _, id in ipairs(ai:getEnabledCards()) do
    local action = plan(ai, id, {gifts.han, gifts.wu}, ids)
    if action and action.value > 0 and (not best or action.value > best.value) then best = action end
  end
  if best and (stage == "last" or best.skill == gifts.han) then
    ai:selectCard(best.payment, true)
    local reply = R.reply(ai)
    if reply ~= "" then return reply end
  end
  ai:unSelectAll()
end

function M.choice(ai, choices)
  local _, data = R.context(ai, S.banner)
  local id = data and data.cards and data.cards[1]
  local action = id and plan(ai, id, choices, ai.player:getCardIds("he"))
  return {action and action.skill or choices[1]}
end

function M.select(ai, extra)
  local action = plan(ai, extra.payment, {extra.source}, ai:getEnabledCards())
  if not action or action.value <= 0 then return "" end
  for _, id in ipairs(action.cards) do
    if not table.contains(ai:getEnabledCards(), id) then return "" end
    ai:selectCard(id, true)
  end
  if action.target then
    if not table.contains(ai:getEnabledTargets(), action.target) then return "" end
    ai:selectTarget(action.target, true)
  end
  return R.reply(ai)
end

function M.borrowing(ai)
  local frame = Selection.currentCost(ai.player)
  if frame and frame.skill:getSkeleton().name == S.banner then return frame end
end

local function benefit(ai, name, frame)
  local target, p = frame.target, ai.player
  if name == gifts.shu then return Income.drawValue(ai, p, 1) end
  if name == gifts.wei then
    local _, value = R.bestOutcome(ai.room:getPresentPlayers(), function(to)
      if to.faceup then return Fangzhu.score(ai, to) end
    end)
    return value
  end
  if name == gifts.hidden then
    local source = frame.data.from
    if source and ai:isEnemy(source) then
      local _, value = Removal.pick(ai, source, "he", true)
      return value
    end
  elseif name == gifts.qun and ai:isEnemy(target) then
    local rescuers = table.filter(ai.room:getPresentPlayers(), function(other)
      return other ~= p and other ~= target and not other:isKongcheng() and not ai:isFriend(other)
    end)
    if #rescuers > 0 then return Health.damage(ai, 1) end
  elseif name == gifts.jin and ai:isEnemy(target) then
    local _, value = R.bestOutcome(target:getCardIds("e"), function(id)
      if target:canMoveCardInBoardTo(p, id) then return Board.moveScore(ai, target, p, id) end
    end)
    return value
  end
end

function M.pay(ai, name)
  local frame = M.borrowing(ai)
  if not frame then return "" end
  local value = benefit(ai, name, frame)
  local best, gain = R.bestCard(ai:getEnabledCards(), function(id)
    local reward = value
    if name == gifts.shown then
      local legal = table.filter(ai.player:getCardIds("he"), function(other)
        return other ~= id and not ai.player:prohibitResponse(Fk:getCardById(other))
      end)
      local _, score = Judgment.bestRetrial(ai, false, legal)
      reward = score
    end
    if reward then return reward - paymentCost(ai, id) end
  end)
  if not best or gain <= 0 then return "" end
  ai:selectCard(best, true)
  return R.reply(ai)
end

return M
