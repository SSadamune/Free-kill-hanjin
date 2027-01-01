local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Cards = require "packages.qiao.pkg.qiao_mode.ai.cards"
local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"
local R = require "packages.qiao.pkg.qiao_mode.ai.requests"
local View = require "packages.qiao.pkg.qiao_mode.ai.sp_view_as"
local Delayed = require "packages.qiao.pkg.qiao_mode.ai.delayed_tricks"
local M = {}

function M.signValue(ai, id)
  local card = Fk:getCardById(id, true)
  if card.is_passive or card.type == Card.TypeEquip or card.sub_type == Card.SubtypeDelayedTrick then return 0 end
  return Cost.gainValue(ai, ai.player, card)
end

function M.panel(ai, data)
  local key = (data.prompt or ""):split(":")[1]
  local request = ai.room.current_request
  if key == "$ViewCards" and request and request.focus_text == "qiao__skill_wu100_1" then
    -- 仅记下私看时收到的牌名。猜牌请求不读取用牌事件或实际手牌。
    local known = {}
    for _, id in ipairs(data.cards) do
      local name = Fk:getCardById(id).trueName
      known[name] = (known[name] or 0) + 1
    end
    ai.qiaoYingyan = known
    return {cards = {}, choice = data.choices[1]}
  end
  if key ~= "#qiao-yunzhuan" and key ~= "#qiao-dianhua-pay" then return end
  local keep, seen = {}, {}
  for _, id in ipairs(data.cards) do
    local card = Fk:getCardById(id, true)
    local value = M.signValue(ai, id)
    if key == "#qiao-dianhua-pay" then
      value = #table.filter(ai.player:getCardIds("h"), function(cid)
        return Fk:getCardById(cid).suit == card.suit
      end)
      value = -value -- 先消耗容易补回的花色
    elseif seen[card.trueName] then value = value * 0.25 end
    seen[card.trueName] = true
    keep[id] = value
  end
  local ids = table.simpleClone(data.cards)
  table.sort(ids, function(a, b) return keep[a] == keep[b] and a < b or keep[a] < keep[b] end)
  return {cards = table.slice(ids, 1, data.min + 1), choice = "OK"}
end

function M.guess(ai, prop)
  local known, pending = ai.qiaoYingyan or {}, prop.pending
  local external = table.find(pending.targets, function(seat) return seat ~= pending.from end)
  local function score(entry)
    local name = entry.name
    local count = known[name] or 0
    local common = external and "slash" or "ex_nihilo"
    if external and (name == "peach" or name == "analeptic" or name == "ex_nihilo"
      or name == "jink" or name == "nullification") then return 0 end
    if not external and (name == "slash" or name == "duel" or name == "dismantlement") then return 0 end
    return count + (name == common and 0.5 or 0)
  end
  local entry = R.bestOutcome(prop.names, score)
  if not entry then return "" end
  if known[entry.name] then known[entry.name] = math.max(0, known[entry.name] - 1) end
  return {name = entry.name}
end

-- 优先在自己的准备阶段借卜算安排刚置入的判定，其他回合需承担自然判定风险。
function M.mingjie(ai)
  local p = ai.player
  local immediate = ai.room.current == p and p.phase == Player.Start and p:canSkip(Player.Judge)
  local reward = Income.unknown(ai, p) * (immediate and 1.4 or 0.8)
  local id = R.bestOutcome(ai:getEnabledCards(), function(cid)
    local c = Fk:getCardById(cid)
    local name = c.sub_type == Card.SubtypeDelayedTrick and c.trueName
      or c.color == Card.Black and "supply_shortage" or "indulgence"
    local risk = name == "supply_shortage" and Income.drawValue(ai, p, 2)
      or name == "lightning" and Health.selfLoss(ai, 3) or 2 + p:getHandcardNum() * 2
    local chance = name == "lightning" and 8/52 or 0.75
    if immediate then chance = chance ^ 5 end
    return reward + Personality.binaryValue(ai, chance, -risk * Delayed.phaseWeight(ai, p)) - Cost.value(ai, cid)
  end, 0)
  if not id then return "" end
  ai:selectCard(id, true)
  return R.reply(ai)
end

local function better(ai, a, b)
  local va, vb = Cost.value(ai, a), Cost.value(ai, b)
  return va == vb and a < b or va > vb
end

function M.arrange(ai, data, name)
  if name ~= "qiao__skill_wei059_1" and name ~= "qiao__skill_shu061_1" then return end
  local cards = table.connect(table.unpack(data.cards))
  table.sort(cards, function(a, b) return better(ai, a, b) end)
  -- 祈禳取走最好的牌，原位换回展示牌，使三项都能匹配。
  if name == "qiao__skill_shu061_1" then return {cards, {}} end
  local top = {}
  local current = ai.room.current
  for _, id in ipairs(table.reverse(current:getCardIds("j"))) do
    local trick = current:getVirtualEquip(id) or Fk:getCardById(id)
    local card = R.bestCard(cards, function(cid)
      local c = Fk:getCardById(cid)
      local safe = trick.trueName == "indulgence" and c.suit == Card.Heart
        or trick.trueName == "supply_shortage" and c.suit == Card.Club
        or trick.trueName == "lightning" and (c.suit ~= Card.Spade or c.number < 2 or c.number > 9)
      if safe ~= Delayed.hasJuxian(ai, current) then return -Cost.value(ai, cid) end
    end)
    if not card then break end
    table.insert(top, card)
    table.removeOne(cards, card)
  end
  local count = #top
  -- 换走的高价值牌放到底行，不破坏判定，也不让队友摸到换出的低价值牌。
  local bottom = {}
  if #cards > 0 and not ai.player:isKongcheng() then table.insert(bottom, table.remove(cards, 1)) end
  while #cards > 0 and #top < count + 2 do table.insert(top, table.remove(cards, 1)) end
  table.insertTable(bottom, cards)
  return {top, bottom}
end

local function swap(ai, groups)
  local judged = #ai.room.current:getCardIds("j")
  local ids = table.connect(table.slice(groups[1][2], judged + 1), groups[2][2])
  local take, value = R.bestCard(ids, function(id) return Cost.value(ai, id) end)
  local put, saving = R.bestCard(groups[3][2], function(id) return -Cost.value(ai, id) end)
  if take and put and value + saving > 0 then return {take, put} end
  return {}
end

local function conversion(ai, name, option, play)
  local p = ai.player
  local score, ids
  if name == "qiao__luminous_pearl" then
    for _, id in ipairs(p:getCardIds("he")) do
      if not p:prohibitDiscard(id) and Cost.replacementValue(ai, id) < Income.unknown(ai, p) - 1.5 then return 2, {} end
    end
  elseif name == "qiao__wooden_ox" then
    if p:getHandcardNum() > p:getMaxCards() then return 2, {} end
  elseif name == "qiao__sihai_liuqian" then
    if table.find(ai.room:getOtherPlayers(p), function(to) return ai:isEnemy(to) and not to:isNude() end) then return 2, {} end
  elseif name == "qiao__xuehai_mowangzun" then
    if p.dying then return 30, {} end
    if table.find(p:getHandlyIds(), function(id)
      local card = Fk:getCardById(id)
      return card.trueName == "slash" and table.find(card:getAvailableTargets(p), function(to)
        return Cards.attackValue(ai, card, to)
      end)
    end) then return 3, {} end
  elseif option.materials then
    local slash = Fk:cloneCard("qiao__slash")
    local budget = Health.baseUnit(ai)
    if play then
      local _, best = R.bestOutcome(slash:getAvailableTargets(p), function(to)
        if ai:isEnemy(to) then return Cards.attackBenefit(ai, slash, to) end
      end)
      if not best then return end
      budget = best
    end
    for key, others in pairs(option.materials) do
      local first = tonumber(key)
      local price = Cost.holdValue(ai, first)
      if option.count == 1 then
        if not score or score < budget - price then score, ids = budget - price, {first} end
      else
        for _, second in ipairs(others) do
          local gain = budget - price - Cost.holdValue(ai, second)
          if not score or score < gain then score, ids = gain, {first, second} end
        end
      end
    end
  end
  return score, ids
end

function M.borrow(ai, button)
  local D = require "packages.qiao.pkg.qiao_miaoxian.dianhua"
  -- 主动入口没有次数限制。后续取消时，同一阶段不反复提交相同的空发动。
  if ai.player:usedSkillTimes(button, Player.HistoryPhase) > 0 then return false end
  return table.find(D.options(ai.player, {play = true}), function(item)
    local gain = conversion(ai, item.name, item, true)
    return gain and gain > 1
  end)
end

local function equipment(ai, name, frame)
  local data = frame and frame.data or {}
  if name == "qiao__vine" and data.damage then return end
  if name == "qiao__dark_armor" or name == "qiao__jinxiu_zhengpao" or name == "qiao__vine" then
    if not data.card or not Cards.isHarmful(data.card) then return end
    return 7
  end
  if name == "qiao__peace_spell" or name == "qiao__breastplate" or name == "qiao__nioh_shield" then return 9 end
  if name == "qiao__eight_diagram" or name == "qiao__zouyu_fan" then return 5 end
  if name == "qiao__jade_seal" or name == "qiao__xuwang_zhimian" then return 4 end
  if name == "qiao__qinggang_sword" and (not data.to or #data.to:getEquipments(Card.SubtypeArmor) == 0) then return end
  if data.to and type(data.to) == "table" and data.to ~= ai.player and ai:isFriend(data.to) then return end
  return 2
end

function M.poxi(ai, data)
  local extra = data.extra_data or {}
  if data.type == "qiao_scry_exchange" then return swap(ai, data.data) end
  if extra.prompt == "#qiao-qirang-swap" then
    local id = data.data[1][2][1] or data.data[2][2][1]
    return id and {id} or {}
  end
  if data.type ~= "qiao_dianhua_select" then return end
  local frame = R.context(ai, "qiao__skill_qun073_2") or R.context(ai, "qiao_dianhua&")
  local chosen, best = {}, 1
  for _, id in ipairs(data.data[1][2]) do
    local key = tostring(id)
    local name = extra.virtualNames[key] or Fk:getCardById(id).name
    local option = extra.options[key]
    local gain, ids
    if option.materials or extra.prompt == "#qiao-dianhua-convert" and
      (name == "qiao__xuehai_mowangzun" or name == "qiao__wooden_ox"
       or name == "qiao__sihai_liuqian" or name == "qiao__luminous_pearl") then
      gain, ids = conversion(ai, name, option, not frame)
    else
      gain, ids = equipment(ai, name, frame), {}
    end
    if gain and gain > best then chosen, best = table.connect({id}, ids), gain end
  end
  return chosen
end

function M.active(ai, skill, extra)
  if skill == "virtual_viewas" and (extra.skillName == "qiao__spear_skill"
    or extra.skillName == "qiao__five_elements_fan_skill") then
    return View.nativeCard(ai, skill, extra)
  end
  if skill == "qiao__luminous_pearl_skill" or skill == "qiao__wooden_ox_skill" or skill == "qiao__sihai_liuqian_skill" then
    return require("packages.qiao.pkg.qiao_mode.ai.play_policies").selectedEquipment(ai, skill) or ""
  end
end

return M
