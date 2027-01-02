-- 比较武将牌自身的机会与大旗的新增收益。只读取本席位暗将和公开场面。
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Attack = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.attack_skills"
local Defense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local Slash = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_supply"
local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.commander"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Prelight = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_prelight"
local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"

local M = {}
local shuFlag = "ziqiao__skill_em_shu001_flag"
local lieyong, kuanggu = "ziqiao__skill_shu008_1", "ziqiao__skill_shu009_1"

local function available(p, phase)
  local event = p.room.logic:getCurrentEvent()
  return not event or not event:findParent(GameEvent.Turn, true) or p:canSkip(phase)
end

local function hiddenSkills(ai)
  local p, hidden = ai.player, {}
  for _, deputy in ipairs({false, true}) do
    if (deputy and p.deputyGeneral or p.general) == "anjiang" and not p:prohibitReveal(deputy) then
      for id, name in pairs(Exchange.positionSkillKeys(ai.room, p, deputy, false)) do
        if p:isFakeSkill(id) and Fk.skills[id]:isEffectable(p) then hidden[name] = id end
      end
    end
  end
  return hidden
end

-- 保留暗将的价值来自延后公开进攻手段和防御能力。已确定势力，不重复计身份收益。
local function concealment(ai, hidden)
  local n = 0
  for _ in pairs(hidden) do n = n + 1 end
  return math.min(0.45, n * 0.15) * Income.unknown(ai, ai.player)
end

-- 已有暗将可以到时直接发动。比较借技后继续隐藏与两份分别触发的增量。
local function bestGrant(ai, choices, values, wait, stack)
  local p, hidden = ai.player, hiddenSkills(ai)
  local saved = concealment(ai, hidden)
  local best, value = nil, 0
  for _, name in ipairs(choices) do
    local score = values[name] or 0
    if p:hasShownSkill(name) or not Fk.skills[name]:isEffectable(p) then
      score = 0
    elseif hidden[name] and (wait[name] or 0) > 0 and Prelight.canPrelight(hidden[name]) then
      local direct = wait[name]
      score = math.min(direct, saved) + math.max(0, score - direct)
      score = math.max(score, stack and stack[name] or 0)
    end
    if score > value then best, value = name, score end
  end
  return best, value
end

local function remaining(p, zone, paid)
  return table.filter(p:getCardIds(zone), function(id) return not table.contains(paid, id) end)
end

local function shuValues(ai, paid, future)
  local p = ai.player
  local hand, materials = remaining(p, "h", paid), remaining(p, "he", paid)
  local plan = Slash.plan(ai, {cards = hand, safe = Cards.safeDamage, future = future})
  local normal = math.min(plan.normal, plan.limit)
  local damage, draw = Health.damage(ai, 1), Income.unknown(ai, p)
  local range = p:getAttackRange()
  local before, after = 1, 1
  for _, id in ipairs(p:getEquipments(Card.SubtypeWeapon)) do
    local reach = (p:getVirtualEquip(id) or Fk:getCardById(id)):getAttackRange(p)
    before = math.max(before, reach)
    if not table.contains(paid, id) then after = math.max(after, reach) end
  end
  range = math.max(0, range + after - before)
  local values, wait, stack = {}, {}, {}
  local base, bonus, near, tieqi, lethal, inRange = 0, 0, false, 0, false, false
  local slash = Fk:cloneCard("ziqiao__slash")
  local used = not future and p:usedCardTimes("slash", Player.HistoryPhase) or 0
  local canAttack = normal + plan.free > 0
  local far = Slash.plan(ai, {cards = hand, safe = Cards.safeDamage, future = future, far = true})
  local hasSlash = math.min(far.normal, far.limit) + far.free > 0
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    if ai:isEnemy(to) and p:canUseTo(slash, to, {bypass_times = true, bypass_distances = true})
      and Cards.safeDamage(ai, slash, to) and not Defense.armorBlocks(p, slash, to) then
      local distance = p:distanceTo(to)
      local fragile = to.hp + to.shield <= 1
      local hit = damage * (fragile and 1.4 or 1)
      if distance <= range then
        inRange = true
        lethal = lethal or fragile
        if canAttack then
          near = near or distance <= 1
          local defense = 1 - Defense.hitChance(p, slash, to, nil, "ziqiao__skill_shu006_2")
          tieqi = math.max(tieqi, hit * defense)
          if to:getHandcardNum() <= #hand - 1 or to.hp >= p.hp then
            local chance = Defense.hitChance(p, slash, to, nil, lieyong)
            -- 单份选强命或加伤，第二份只计算同时取得两项的增量。
            local one = math.max(1, 2 * chance)
            base = math.max(base, hit * (one - chance))
            stack[lieyong] = math.max(stack[lieyong] or 0, hit * (2 - one))
          end
        end
      elseif hasSlash and distance <= range + math.max(1, p:getLostHp()) then
        bonus = math.max(bonus, hit)
      end
      if used == 0 and normal == 0 then
        for _, id in ipairs(materials) do
          local c = Fk:getCardById(id)
          local score = hit - Cost.value(ai, id)
          if c.color == Card.Red and c.trueName ~= "peach" and (distance <= range or c.suit == Card.Diamond) then
            values.ziqiao__skill_shu002_1 = math.max(values.ziqiao__skill_shu002_1 or 0, score)
          end
          if c.trueName == "jink" and distance <= range then
            values.ziqiao__skill_shu005_1 = math.max(values.ziqiao__skill_shu005_1 or 0, score)
          end
        end
      end
    end
  end
  local extra = math.min(2, plan.normal - normal)
  local turnUses = not future and p:usedCardTimes("slash", Player.HistoryTurn) or 0
  local second = turnUses < 2 and turnUses + plan.normal + plan.free >= 2
  values.ziqiao__skill_shu003_1 = inRange and (extra * damage * (lethal and 1.3 or 1) + (second and draw or 0)) or 0
  -- 范围内已有同等目标时，不为多一个普通目标另算整次伤害。
  if canAttack and inRange then bonus = math.max(0, bonus - damage * (lethal and 1.4 or 1)) end
  values[lieyong] = math.max(bonus, base)
  values[kuanggu] = near and math.max(Health.recovery(ai, p, 1), draw) or 0
  stack[kuanggu] = near and draw or 0
  values.ziqiao__skill_shu006_2 = tieqi
  wait[lieyong], wait[kuanggu], wait.ziqiao__skill_shu006_2 = base, values[kuanggu], tieqi
  return values, wait, stack
end

function M.shu(ai, choices, paid)
  return bestGrant(ai, choices, shuValues(ai, paid or {}, false))
end

local function weiValues(ai, paid)
  local p = ai.player
  local hand, materials = remaining(p, "h", paid), remaining(p, "he", paid)
  local draw, damage = Income.unknown(ai, p), Health.damage(ai, 1)
  local play = available(p, Player.Play) and Delayed.playReadiness(ai, p) or 0
  local drawing = available(p, Player.Draw) and not p:isHandAreaSealed()
  local cheap, basic, total, discard = math.huge, math.huge, 0, math.huge
  local shortage = {}
  for _, id in ipairs(materials) do
    local card, price = Fk:getCardById(id), Cost.value(ai, id)
    if not p:prohibitDiscard(id) then
      discard = math.min(discard, price)
      if card.type == Card.TypeBasic then basic = math.min(basic, price) end
    end
    if card.color == Card.Black and card.type ~= Card.TypeTrick then
      local trick = Fk:cloneCard("ziqiao__supply_shortage")
      trick.skillName = "ziqiao__skill_wei010_1"
      trick:addSubcard(id)
      table.insert(shortage, {card = trick, price = price})
    end
  end
  for _, id in ipairs(hand) do
    local price = Cost.value(ai, id)
    cheap, total = math.min(cheap, price), total + price
  end
  local hands, tiger, block, raid, finish, gap, threats, orders = 0, 0, 0, 0, 0, 0, 0, false
  local slash = Fk:cloneCard("ziqiao__slash")
  local canSlash = table.find(hand, function(id) return Fk:getCardById(id).trueName == "slash" end)
  for _, to in ipairs(ai.room:getPresentPlayers()) do
    if ai:isEnemy(to) then
      if to.kingdom ~= "wei" and not to:isHandAreaSealed() then orders = true end
      if not to:isKongcheng() then hands = hands + 1 end
      if to:inMyAttackRange(p) and not to:isKongcheng() then
        threats = threats + 1
        gap = math.max(gap, to:getHandcardNum() - #hand)
      end
      if #hand > 0 and to.hp > p.hp and p:canPindian(to) then
        local _, net = Attack.pindianCard(ai, Attack.driveTiger, to, hand)
        tiger = math.max(tiger, net or 0)
      end
      for _, item in ipairs(shortage) do
        if p:canUseTo(item.card, to) then
          block = math.max(block, Income.blockDraw(ai, to) - item.price)
        end
      end
      if basic <= 2 then
        raid = math.max(raid, (#to:getCardIds("e") == 0 and damage or draw) - basic)
      end
      if to.hp + to.shield <= 1 and canSlash and p:canUseTo(slash, to, {bypass_times = true})
        and Cards.safeDamage(ai, slash, to) and not Defense.armorBlocks(p, slash, to) then
        finish = damage
      end
    end
  end
  local delayed = p:hasDelayedTrick("ziqiao__indulgence") or p:hasDelayedTrick("ziqiao__supply_shortage")
  local skip = delayed and available(p, Player.Judge) and damage or 0
  local reaction = math.min(0.9, 0.3 * threats + (p.hp <= 2 and 0.2 or 0))
  -- 只预估已有材料。摸牌后〖奇策〗仍按整手牌及真实锦囊目标数决定是否发动。
  local cycle = 0
  if #hand > 0 then
    local trick = Fk:cloneCard("ziqiao__foresight")
    trick.skillName = "ziqiao__skill_wei020_1"
    trick:addSubcards(hand)
    if p:canUse(trick) then cycle = math.max(0, 2 * draw - total) end
  end
  local values = {
    ziqiao__skill_wei004_1 = drawing and math.min(hands, Income.drawPhaseCount(ai, p)) * draw * 0.7 or 0,
    ziqiao__skill_wei009_1 = math.max(0, math.max(skip, drawing and math.min(hands, 2) * draw * 0.6 or 0) - discard),
    ziqiao__skill_wei010_1 = block * play,
    ziqiao__skill_wei016_1 = raid,
    ziqiao__skill_wei024_1 = orders and drawing and cheap <= draw * 0.6 and (draw * 1.4 - cheap) or 0,
    ziqiao__skill_wei013_1 = tiger * play,
    ziqiao__skill_wei020_1 = cycle * play,
    ziqiao__skill_qun007_1 = finish * play,
    ziqiao__skill_wei044_1 = draw * math.min(5, gap) * reaction,
    ziqiao__skill_wei006_2 = 2 * draw * reaction,
  }
  return values
end

-- 〖断粮〗可以预亮的是跳过摸牌后的触发，不能以此替代出牌阶段的转化。
local function weiWait(values)
  local wait = {}
  for name, value in pairs(values) do
    if name ~= "ziqiao__skill_wei010_1" and Prelight.canPrelight(name) then wait[name] = value end
  end
  return wait
end

function M.wei(ai, choices)
  local values = weiValues(ai, {})
  return bestGrant(ai, choices, values, weiWait(values))
end

-- 预选和实际弃牌各自按当时可弃的牌重算，避免把准备弃掉的牌计作拼点或转化材料。
function M.weiPlan(ai, choices, ids)
  local p = ai.player
  local candidates = Fk.skills[Wei.BANNER]:getSkeleton().ziqiaoHideCandidates(ai.room, p)
  local payments, prices = {}, {}
  for _, id in ipairs(ids or Discard.discardableCards(p, {include_equip = true})) do
    local price = Cost.value(ai, id)
    if ai.room:getCardArea(id) == Card.PlayerEquip then price = price - Income.equipmentLossDraw(ai, p) end
    prices[id] = price
    table.insert(payments, id)
  end
  table.sort(payments, function(a, b)
    return prices[a] < prices[b] or (prices[a] == prices[b] and a < b)
  end)
  local position, payment, net, chosen = "Cancel", nil, 0, nil
  local current = weiValues(ai, {})
  local losses = {}
  for _, c in ipairs(candidates) do losses[c] = Commander.hidePrice(ai, c.isDeputy, current) end
  -- 限制大手牌时反复枚举的开销，优先比较四张最低代价的牌。
  for i = 1, math.min(4, #payments) do
    local id = payments[i]
    local values = weiValues(ai, {id})
    local wait = weiWait(values)
    for _, c in ipairs(candidates) do
      local option = c.isDeputy and "deputyGeneral" or "mainGeneral"
      if not choices or table.contains(choices, option) then
        local name, gain = bestGrant(ai, c.skills, values, wait)
        local score = gain - losses[c] - prices[id]
        if name and score > net then position, payment, net, chosen = option, id, score, name end
      end
    end
  end
  return position, payment, net, chosen
end

function M.shuPrice(ai, lord, ids)
  local price = 0
  for _, id in ipairs(ids) do
    price = price + Cost.value(ai, id) - 0.6 * Cost.gainValue(ai, lord, Fk:getCardById(id))
  end
  return price
end

-- 回合开始只能选择当前提示中合法的明置位置。错过主动明置后，
-- 攻击范围等状态效果不能靠预亮取得，触发技仍能在对应时机明置。
function M.turnReveal(ai, choices)
  local p = ai.player
  if not table.contains(choices, "Cancel") then return end
  local hidden = hiddenSkills(ai)
  if not next(hidden) then return end
  local values, wait, alternatives = {}, {}, {}
  if p.kingdom == "shu" then
    local flag = Fk.skills[shuFlag]:getSkeleton()
    local lord = flag.ziqiaoLordFor(p)
    if not lord or not ai:isFriend(lord) then return end
    values, wait = shuValues(ai, {}, true)
    local ids = p:getCardIds("he")
    if #ids >= 2 then
      table.sort(ids, function(a, b) return Cost.value(ai, a) < Cost.value(ai, b) end)
      local paid = {ids[1], ids[2]}
      local after = shuValues(ai, paid, true)
      local price = M.shuPrice(ai, lord, paid)
      for _, name in ipairs(flag.ziqiaoAvailable()) do
        if (after[name] or 0) > 0 then alternatives[name] = after[name] - price end
      end
    end
  elseif p.kingdom == "wei" and Wei.lord(ai.room) then
    values = weiValues(ai, {})
    -- 需要出牌按钮或转化材料的技能提前明置。其他技能等真实触发时再判断。
    wait = weiWait(values)
    local _, _, net, name = M.weiPlan(ai)
    if name then alternatives[name] = net end
  elseif p.kingdom == "wu" and Wu.lord(ai.room) then
    local draw = Income.unknown(ai, p)
    values[Wu.YINGZI] = available(p, Player.Draw) and draw or 0
    values[Wu.HAOSHI] = available(p, Player.Draw) and Income.haoshiGain(ai, p, Income.baseDrawCount(ai, p), 0) or 0
    values[Wu.DUSHI] = available(p, Player.Play) and M.dushi(ai) or 0
    wait[Wu.HAOSHI], wait[Wu.YINGZI] = values[Wu.HAOSHI], values[Wu.YINGZI]
  else
    return
  end
  local best, net, relevant = "Cancel", 0, false
  for _, deputy in ipairs({true, false}) do
    local prefix = deputy and "revealDeputy:::" or "revealMain:::"
    local option = table.find(choices, function(c)
      return c:startsWith(prefix) or c == (deputy and "ziqiao_turn_reveal_also_deputy" or "ziqiao_turn_reveal_also_main")
    end)
    if option then
      local score = -concealment(ai, hidden)
      for id, name in pairs(Exchange.positionSkillKeys(ai.room, p, deputy, false)) do
        if hidden[name] == id and values[name] ~= nil then
          relevant = true
          score = score + math.max(0, values[name] - math.max(wait[name] or 0, alternatives[name] or 0))
        end
      end
      if score > net then net, best = score, option end
    end
  end
  if relevant then return best, net, wait end
end

function M.dushi(ai)
  local p = ai.player
  local history = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history"
  local suits = {}
  for _, id in ipairs(p:getCardIds("he")) do
    local card = Fk:getCardById(id)
    if card.suit ~= Card.NoSuit and not history.hasSuit(p, card.suit) and not p:prohibitUse(card) then
      suits[card.suit] = true
    end
  end
  local count = 0
  for _ in pairs(suits) do count = count + 1 end
  return count * Income.unknown(ai, p) * 0.55
end

-- 估算烽火台的增量时也计入预计会在摸牌阶段明置的本将技。
function M.wuDrawExtras(ai)
  local hidden = hiddenSkills(ai)
  local function pending(name)
    return hidden[name] and Prelight.canPrelight(hidden[name]) and 1 or 0
  end
  return pending(Wu.YINGZI), pending(Wu.HAOSHI)
end

return M
