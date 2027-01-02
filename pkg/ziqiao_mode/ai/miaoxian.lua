local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local D = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_decisions"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Timing = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local V = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_values"
local View = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_view_as"
local Panels = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.miaoxian_panels"
local M = {}

local function needsCards(ai, to)
  return Protection.visible(ai, to, "ziqiao__skill_wu081_1") and to:getHandcardNum() <= to.hp
end

function M.invoke(ai, name, key, fields)
  local p = ai.player
  if key == "#ziqiao-fenye-wild" then
    -- 孤军也可能仍有暗置同伴。已有明确同伴或可预期的同势力配合时保留原归属。
    return not table.find(ai.room:getOtherPlayers(p), function(to)
      return to.kingdom == p.kingdom or to.kingdom == "unknown"
    end) and not table.find(p:getCardIds("h"), function(id)
      return Fk:getCardById(id).type == Card.TypeTrick and not Fk:getCardById(id).is_passive
    end)
  elseif key == "#ziqiao-tuiyan-self" then
    return true
  elseif key == "#ziqiao-yingyan" then
    local to = V.player(ai, fields, 3)
    return to and not to:isKongcheng() and (not p:isHandAreaSealed() or ai:isFriend(to))
  elseif key == "#ziqiao-huiling" then
    local frame = R.context(ai, name)
    local data = frame and frame.data
    if data and data.card and data.to then
      return Nullification.threat(ai, data) > Nullification.minimumThreat
    end
    if needsCards(ai, p) then return true end
    return data and data.pattern and not table.find(p:getHandlyIds(), function(id)
      local card = Fk:getCardById(id)
      return Exppattern:Parse(data.pattern):match(card) and not p:prohibitUse(card)
    end) or false
  elseif key ~= "" then return end
  if name == "ziqiao__skill_han059_1" then return Income.drawValue(ai, p, 1) > 0 end
  if name == "ziqiao__skill_jin101_2" or name == "ziqiao__skill_qun073_1" then return true end
  if name == "ziqiao__skill_shu061_2" then
    local frame = R.context(ai, name)
    local aim = frame and frame.data
    if not aim or not aim.card then return false end
    if aim.card.trueName == "slash" then return true end
    if aim.use and aim.card.type == Card.TypeTrick then
      local prevented = Nullification.prevent(ai, aim.use, {p})
      if prevented ~= 0 then return prevented > 0 end
    end
    return Cards.isHarmful(aim.card) and not ai:isFriend(aim.from)
  end
end

local function dujie(ai, n)
  local p = ai.player
  local canSeek = p:hasSkill("ziqiao__skill_jin101_2") and p:canSkip(Player.Finish)
  local draw = canSeek and (math.min(2, n) + 0.2 * n) * Diplomacy.pointsPerCard or 0
  if n == 0 then return draw end
  -- 每次判定命中时三点雷伤先减去本次保留的防护，再考虑连环与濒死。
  local hit = Damage.assess(ai, p, n, fk.ThunderDamage)
  local value = Damage.positionValue(ai, hit)
  local chance = Cost.effectable(p, "ziqiao__skill_wu011_2") and 0 or 8 / 52
  return draw + n * Personality.binaryValue(ai, chance, value)
end

function M.choice(ai, name, choices, fields)
  local key = fields[1]
  if key == "#ziqiao-zhengyi" then
    local to = V.player(ai, fields, 3)
    if to and ai:isFriend(to) and to:usedCardTimes("slash", Player.HistoryPhase) > 0 then
      return "ziqiao-zhengyi-reset"
    end
    if to and ai:isEnemy(to) and Diplomacy.canAttack(ai, to) and Timing.remainingUses(to, Player.HistoryPhase) > 0 then
      return "ziqiao-zhengyi-consume"
    end
    return "Cancel"
  elseif key == "#ziqiao-dujie" then
    return R.bestOutcome(choices, function(choice)
      local n = tonumber(choice:match("^ziqiao%-dujie%-(%d)$"))
      if n then return dujie(ai, n) end
    end)
  elseif key == "#ziqiao-zhenyi" then
    local frame = R.context(ai, name)
    local data = frame and frame.data
    if not data or not data.to then return "Cancel" end
    local function score(nature)
      local hit = Damage.assess(ai, data.to, data.damage, nature, {
        source = data.from, card = data.card, alreadyChained = data.chain,
      })
      local value = Damage.positionValue(ai, hit)
      if nature == fk.IceDamage and data.from == ai.player and not data.chain and ai:isEnemy(data.to) then
        return math.max(value, Removal.iceValue(ai, data.to) or value)
      end
      return value
    end
    local nature = R.bestOutcome({fk.FireDamage, fk.ThunderDamage, fk.IceDamage}, function(n)
      if table.contains(choices, Fk:getDamageNatureName(n)) then return score(n) end
    end, score(fk.NormalDamage))
    return nature and Fk:getDamageNatureName(nature) or "Cancel"
  end
end

local draw = { ["#ziqiao-chongxu"] = true, ["#ziqiao-yingyan-draw"] = true,
  ["#ziqiao-shangqing"] = true, ["#ziqiao-fenye"] = true }

local function yindan(ai)
  -- 多个势力的弃牌均可在本回合使用，折价计入实际可用的牌，扣除少摸的两张。
  local p = ai.player
  if not p:canSkip(Player.Play) then return "" end
  local total, cost = 0, Income.drawValue(ai, p, 2)
  for _ = 1, #ai.room.players do
    local to, gain = R.bestOutcome(ai:getEnabledTargets(), function(target)
      if target:isHandAreaSealed() then return end
      local filter = V.draw(ai, target) * 0.55
      local reuse = 2 * Diplomacy.pointsPerCard * (target == p and 0.85 or 0.52)
      return filter + reuse
    end, 0)
    if not to then break end
    ai:selectTarget(to, true)
    total = total + gain
  end
  return total > cost and R.reply(ai) or ""
end

local function give(ai, to, tuiyan)
  if not to or not ai:isFriend(to) then return "" end
  local frame = not tuiyan and R.context(ai, "ziqiao__skill_wu081_2")
  local pattern = frame and frame.data and frame.data.pattern
  local id = R.bestOutcome(ai:getEnabledCards(), function(cid)
    local card = Fk:getCardById(cid)
    local need = pattern and Exppattern:Parse(pattern):match(card)
    local gain = Income.unknown(ai, to) + (tuiyan and 1 or needsCards(ai, to) and 2 or 0)
    if need then gain = gain + Health.baseUnit(ai) end
    return gain - Cost.value(ai, cid)
  end, 0)
  if not id then return "" end
  ai:selectCard(id, true)
  return R.reply(ai)
end

function M.active(ai, skill, key, fields, extra)
  local p = ai.player
  if skill == "discard_skill" and extra.skillName == "await_exhausted_skill" then
    local use = V.event(ai, GameEvent.UseCard)
    if use and table.contains(use.card.skillNames, "ziqiao__skill_qun240_1") then
      -- 交给葛玄的是本回合使用权，不能用来打出【闪】等响应。
      local function price(bot, id)
        local card = Fk:getCardById(id)
        local keep = Cost.value(bot, id)
        if card.is_passive then return keep end
        local usable = Cost.gainValue(bot, use.from, card)
        return keep - 0.65 * Diplomacy.resourceScore(bot, use.from, usable)
      end
      return Cost.discard(ai, extra.min_num, nil, false, price) and R.reply(ai) or ""
    end
  end
  if draw[key] then
    -- 冲虚四次选人全部完成后才统一摸牌。先补到能用牌，再考虑受益者。
    local allocation
    if key == "#ziqiao-chongxu" then
      if fields[4] == "1" or not ai.ziqiaoChongxu then ai.ziqiaoChongxu = {} end
      allocation = ai.ziqiaoChongxu
    end
    local reply = D.targets(ai, function(to)
      local value = allocation and Income.unknown(ai, to) or V.draw(ai, to)
      if ai:isFriend(to) and value > 0 then
        local count = allocation and allocation[to.id] or 0
        local hand = to:getHandcardNum() + count
        value = value + 1 / (1 + hand) - count * 0.5
        if hand <= to.hp and needsCards(ai, to) then value = value + Health.baseUnit(ai) end
      end
      return value
    end, key == "#ziqiao-fenye" and 0 or 1)
    if allocation and type(reply) == "table" and reply.targets[1] then
      local id = reply.targets[1]
      allocation[id] = (allocation[id] or 0) + 1
      if fields[4] == "4" then ai.ziqiaoChongxu = nil end
    end
    return reply
  elseif key == "#ziqiao-tuiyan" or key == "#ziqiao-huiling-give" then
    return give(ai, V.player(ai, fields, 3), key == "#ziqiao-tuiyan")
  elseif key == "#ziqiao-wumei" then
    return D.targets(ai, function(to)
      if ai:isFriend(to) then
        return Income.drawValue(ai, to, 2) + math.min(5, to:getHandcardNum()) - Diplomacy.pointsPerCard
      end
    end)
  elseif key == "#ziqiao-wumei-discard" then
    return D.payment(ai, 1, nil, function(id)
      local card = Fk:getCardById(id)
      local cost = Cost.value(ai, id)
      for _, to in ipairs(not card.is_passive and card:getAvailableTargets(p) or {}) do
        if ai:isEnemy(to) and to.hp <= 1 then cost = cost - Health.baseUnit(ai) end
      end
      return cost
    end)
  elseif key == "#ziqiao-qirang" then
    return D.payment(ai, 1, Income.drawValue(ai, p, 2) + Diplomacy.pointsPerCard)
  elseif key == "#ziqiao-mingjie" then
    return Panels.mingjie(ai)
  elseif key == "#ziqiao-yindan" then
    return yindan(ai)
  elseif key == "#ziqiao-chigui" then
    local use = V.event(ai, GameEvent.UseCard)
    if not use then return "" end
    return D.targets(ai, function(to)
      if use.card.trueName == "collateral" then
        return Cards.extraTarget(ai, use, to, function(other) return ai:hostileScore(other, 3) end)
      end
      return V.extraTarget(ai, use, to)
    end)
  elseif key == "#ziqiao-cunsi" then
    local frame = R.context(ai, "ziqiao__skill_jin061_2")
    local data = frame and frame.data
    if not data then return "" end
    local function loss(n)
      return -Damage.positionValue(ai, Damage.assess(ai, p, n, data.damageType, {
        source = data.from, card = data.card, resolvedAmount = true, alreadyChained = data.chain,
      }))
    end
    local budget = loss(data.damage) - loss(data.damage - 1)
    return budget > 0 and Cost.discard(ai, extra.min_num, budget) and R.reply(ai) or ""
  elseif key == "#ziqiao-xundao" or key == "#ziqiao-qiuqian-use" then
    return View.nativeCard(ai, skill, extra)
  end
  return Panels.active(ai, skill, extra)
end

M.stages = {
  ziqiao__skill_shu056_2 = "draw", ziqiao__skill_wu081_2 = "draw", ziqiao__skill_han061_2 = "damage",
  ziqiao__skill_qun073_2 = "last", ["ziqiao_dianhua&"] = "last",
}

function M.play(ai, name, stage, button)
  if M.stages[name] ~= stage or name == "ziqiao__skill_han061_2" then return end
  button = button or name
  local p = ai.player
  if name == "ziqiao__skill_shu056_2" then
    local seen = p:getTableMark("ziqiao_qiuqian-round")
    if not table.find(p:getPile("$ziqiao_qian"), function(id)
      local card = Fk:getCardById(id, true)
      return not table.contains(seen, card.trueName) and Panels.signValue(ai, id) > 0
    end) then return end
  elseif name == "ziqiao__skill_wu081_2" then
    if not needsCards(ai, p) and p:getHandcardNum() >= p:getMaxCards() then return end
  elseif not Panels.borrow(ai, button) then return end
  ai:selectSkill(button, true)
  local reply = R.reply(ai)
  if type(reply) == "table" then return reply end
  ai:unSelectAll()
end

return M
