local Cards = require "packages.qiao.pkg.qiao_mode.ai.cards"
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Personality = require "packages.qiao.pkg.qiao_mode.ai.personality"
local Removal = require "packages.qiao.pkg.qiao_mode.ai.removal"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"
local Targets = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"
local Z = require "packages.qiao.pkg.qiao_zongheng.manoeuvre"

local Delayed = require "packages.qiao.pkg.qiao_mode.ai.delayed_tricks"

local M = {}
local lieshi, gushe, weimeng = "qiao__skill_han027_1", "qiao__skill_wei058_1", "qiao__skill_shu074_2"
local boyan, fenglue, cihuang = "qiao__skill_wu089_2", "qiao__skill_qun078_1", "qiao__skill_jin042_1"
local suffix = "_zongheng"
local pindian = { [gushe] = true, [fenglue] = true, [cihuang] = true }
local slashPolicy = Targets.explicit({ other_roles = true }, { names = { "qiao__slash" } })

local function base(name)
  local variant = name:endsWith(suffix)
  return variant and name:sub(1, -#suffix - 1) or name, variant
end

local function slashValue(ai, source, target)
  local card = Fk:cloneCard("qiao__slash")
  if source == target or not source:inMyAttackRange(target) or source:prohibitUse(card)
    or not table.contains(Targets.effectCandidates(ai.room, source, card, slashPolicy), target) then return end
  return Cards.attackValue(ai, card, target, nil, source)
end

local function pressure(ai, target)
  return Removal.handLoss(ai, target)
end

local function cardValue(ai, card, target)
  if card.trueName == "peach" and ai:isFriend(target) then return Health.recovery(ai, target, 1) end
  if target == ai.player and (card.trueName == "ex_nihilo" or card.name == "qiao__foresight") then
    return 2 * Income.unknown(ai, target)
  end
  return Cards.scoreTarget(ai, card, target)
end

local function recordedValue(ai)
  local best = 0
  for _, name in ipairs(ai.player:getTableMark(Z.responses)) do
    local card = Fk:cloneCard(name)
    for _, to in ipairs(card:getAvailableTargets(ai.player, { bypass_times = true })) do
      best = math.max(best, cardValue(ai, card, to) or 0)
    end
  end
  return best
end

local function pindianPayoffs(ai, name, variant, target)
  local player = ai.player
  if name == gushe then
    local gain = target:getHandcardNum() > 1 and pressure(ai, target) + Income.unknown(ai, player) or 0
    local loss = 0
    if Cost.effectable(player, "qiao__skill_wei058_2") then
      local result = Damage.assess(ai, player, 1, fk.NormalDamage, { source = target })
      loss = Damage.value(result) + 3 * Income.unknown(ai, player)
    end
    return gain, loss, 0
  elseif name == fenglue then
    local available = math.max(0, target:getHandcardNum() - 1) + #target:getCardIds("ej")
    local gain = math.min(variant and 1 or 2, available) * (Income.unknown(ai, player) + Income.unknown(ai, target))
    local cost = Removal.discardLoss(ai, player, variant and 2 or 1)
    local gifts = (variant and 2 or 1) * Income.unknown(ai, target)
    return gain, -cost - gifts, 0
  end
  local value = recordedValue(ai)
  return value, -value, 0
end

local function pindianCard(ai, name, variant, target, ids)
  local hand = target:getHandcardNum()
  local gain, loss, tie = pindianPayoffs(ai, name, variant, target)
  return Requests.bestCard(ids, function(id)
    local number = Fk:getCardById(id).number
    local win = ((number - 1) / 13) ^ hand
    local draw = (number / 13) ^ hand - win
    return Personality.expectedValue(ai, win * gain + draw * tie + (1 - win - draw) * loss)
      - Cost.value(ai, id)
  end)
end

local function exchangeValue(ai, target, count)
  local player = ai.player
  local payments = math.min(count, #player:getCardIds("he"))
  -- Extra cards beyond the robot's existing payment options may have to be returned.
  local value = payments * (2 * Income.unknown(ai, player) - Income.unknown(ai, target))
  return math.max(0, value - Removal.discardLoss(ai, player, payments))
end

local function playValue(ai, name, variant, target)
  local player = ai.player
  if not ai:isEnemy(target) then return end
  local value = 0
  if pindian[name] then
    local _, score = pindianCard(ai, name, variant, target, player:getCardIds("h"))
    value = score or 0
  elseif name == lieshi then
    for _, source in ipairs(ai.room:getPresentPlayers()) do
      if ai:isFriend(source) then
        local gain = slashValue(ai, source, target) or 0
        if source == player then
          for _, id in ipairs(source:getCardIds("h")) do
            local card = Fk:getCardById(id)
            if (variant and card.suit == Card.Heart or not variant and card.color == Card.Red)
              and not source:prohibitDiscard(id) then value = math.max(value, gain - Cost.value(ai, id)) end
          end
        elseif source:getHandcardNum() > 0 then
          local chance = 1 - (variant and 0.75 or 0.5) ^ source:getHandcardNum()
          value = value + Personality.expectedValue(ai, chance * math.max(0, gain - Income.unknown(ai, source)))
        end
      end
    end
  elseif name == weimeng then
    local count = math.min(variant and player.maxHp or player.hp, target:getHandcardNum())
    for n = 1, count do value = math.max(value, exchangeValue(ai, target, n)) end
  elseif name == boyan then
    local best = 0
    for _, id in ipairs(player:getHandlyIds()) do
      local card = Fk:getCardById(id)
      if Cards.isHarmful(card) and player:canUseTo(card, target) then
        best = math.max(best, Cards.scoreTarget(ai, card, target) or 0)
      end
    end
    local hand = target:getHandcardNum()
    local draws = variant and 0 or math.max(0, target.maxHp - hand)
    if hand + draws > 0 and target:getMark(Z.handBan) == 0 then
      value = best * (1 - 0.65 ^ (hand + draws)) - draws * Income.unknown(ai, target)
    end
  end
  if value > 0.5 then return ai:hostileScore(target, value) end
end

function M.play(ai, name)
  local original, variant = base(name)
  if not (pindian[original] or original == lieshi or original == weimeng or original == boyan) then return end
  ai:selectSkill(name, true)
  local reply = Requests.targets(ai, function(target) return playValue(ai, original, variant, target) end)
  if reply ~= "" then return reply end
  ai:unSelectAll()
end

function M.active(ai, key, fields, extra)
  if key == "#qiao-zongheng-grant" then
    return Requests.targets(ai, function(to)
      if ai:isFriend(to) then
        local name = base(fields[4] or "")
        local readiness = pindian[name] and math.min(3, to:getHandcardNum()) or math.min(3, to.maxHp)
        return ai:supportScore(to, 1 + readiness * Delayed.playReadiness(ai, to))
      end
    end)
  elseif key == "#qiao-lieshi" or key == "#qiao_lieshi-heart" then
    local id = tonumber(fields[3])
    local target = id and ai.room:getPlayerById(id)
    local value = target and slashValue(ai, ai.player, target)
    return value and Cost.select(ai, 1, value) and Requests.reply(ai) or ""
  elseif key == "#askForPindian" and type(extra.reason) == "string" then
    local original, variant = base(extra.reason)
    if not pindian[original] then return end
    local current = ai.room.logic:getCurrentEvent()
    local event = current and current:findParent(GameEvent.Pindian, true)
    if not event then return end
    local pd, ids = event.data, ai:getEnabledCards()
    local id
    if pd.from == ai.player then
      id = pindianCard(ai, original, variant, pd.tos[1], ids)
    else
      id = Requests.bestCard(ids, function(cardId)
        local number = Fk:getCardById(cardId).number
        local value = ai:isEnemy(pd.from) and 2 * Income.unknown(ai, ai.player) or 0
        return number / 13 * value - Cost.value(ai, cardId)
      end)
    end
    if id then
      ai:selectCard(id, true)
      return Requests.reply(ai)
    end
  elseif key == "#qiao_cihuang-use" or key == "#qiao_cihuang-use-variant" then
    local player, options = ai.player, {}
    for _, name in ipairs(extra.choices or {}) do
      local card = Fk:cloneCard(name)
      card.skillName = extra.skillName
      local fixed = card:getFixedTargets(player, extra)
      local value = 0
      for _, to in ipairs(fixed or card:getAvailableTargets(player, extra)) do
        local gain = cardValue(ai, card, to) or (Cards.isHarmful(card) and -Health.damage(ai, 1) or 0)
        value = fixed and (value + gain) or math.max(value, gain)
      end
      table.insert(options, { name = name, value = value })
    end
    table.sort(options, function(a, b) return a.value == b.value and a.name < b.name or a.value > b.value end)
    for _, option in ipairs(options) do
      if extra.namebox then
        ai.handler:updateInteraction({ elemType = "ExpandItem", name = option.name,
          cid = table.findIndex(extra.all_choices, function(name) return name == option.name end) })
      end
      local card = ai.handler:getUsingCard()
      if card then
        local reply = Requests.targets(ai, function(to) return cardValue(ai, card, to) end)
        if reply ~= "" then return reply end
        ai:unSelectAllTargets()
      end
    end
  end
end

local function transferCost(ai, recipient, id)
  local card = ai.player:getVirtualEquip(id) or Fk:getCardById(id)
  local cost = Cost.value(ai, id)
  if ai.room:getCardArea(id) == Card.PlayerJudge then cost = -(Removal.judgeValue(ai, ai.player, card) or 0) end
  local gift = Cost.gainValue(ai, recipient, card)
  return ai:isFriend(recipient) and cost - gift or cost + gift
end

function M.poxi(ai, data)
  local extra = data.extra_data
  local fields = (extra.prompt or ""):split(":")
  if fields[1] == "#qiao-zongheng-give" then
    local id = tonumber(fields[3])
    local recipient = id and ai.room:getPlayerById(id)
    if not recipient or extra.to ~= ai.player.id then return end
    local ids = Requests.publicCards({ card_data = data.data })
    table.sort(ids, function(a, b)
      local av, bv = transferCost(ai, recipient, a), transferCost(ai, recipient, b)
      return av == bv and a < b or av < bv
    end)
    return table.slice(ids, 1, extra.min + 1)
  end
  if fields[1] == "#qiao_shejian-discard" then
    local target = ai.room:getPlayerById(extra.to)
    local selected = {}
    for _ = 1, extra.min do
      local groups = table.map(data.data, function(group)
        return { group[1], table.filter(group[2], function(id) return not table.contains(selected, id) end) }
      end)
      local areas = { card_data = groups, visible_data = extra.visible_data }
      local id = Removal.choose(ai, target, areas, false) or Requests.publicCards(areas)[1]
      if not id then break end
      table.insert(selected, id)
    end
    return selected
  end
  if type(extra.skillName) ~= "string" or base(extra.skillName) ~= weimeng then return end
  local to = ai.room:getPlayerById(extra.to)
  if not to then return end
  local count, best = extra.min, -math.huge
  for n = extra.min, extra.max do
    local gain = exchangeValue(ai, to, n)
    if gain > best then count, best = n, gain end
  end
  local ids = Requests.publicCards({ card_data = data.data })
  local value, position = {}, {}
  for i, id in ipairs(ids) do
    position[id] = i
    if (extra.visible_data or {})[tostring(id)] == false then
      value[id] = Income.unknown(ai, ai.player)
    else
      value[id] = Cost.gainValue(ai, ai.player, Fk:getCardById(id))
    end
  end
  table.sort(ids, function(a, b) return value[a] == value[b] and position[a] < position[b] or value[a] > value[b] end)
  return table.slice(ids, 1, count + 1)
end

function M.chosen(ai, key, fields, target, areas)
  if key == "#qiao-zongheng-give" and target == ai.player then
    local id = tonumber(fields[3])
    local recipient = id and ai.room:getPlayerById(id)
    if recipient then
      local ids = type(areas) == "string" and target:getCardIds(areas) or Requests.publicCards(areas)
      return Requests.bestCard(ids, function(card) return -transferCost(ai, recipient, card) end)
    end
  end
  if key == "#qiao_weimeng-take" then
    return Removal.loot(ai, target, areas)
  end
end

return M
