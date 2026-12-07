local Cards = require "packages.qiao.pkg.qiao_mode.ai.cards"
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Removal = require "packages.qiao.pkg.qiao_mode.ai.removal"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"
local SlashDefense = require "packages.qiao.pkg.qiao_mode.ai.slash_defense"
local V = require "packages.qiao.pkg.qiao_mode.ai.sp_values"
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local M = {}

local jiebing = "qiao__skill_han016b_2"
local suxing = "qiao__skill_han088_2"
local baierbing = "qiao__retinue_skill_baierbing"
local yufo = "qiao__skill_han056_1"
local runweiSlash = SP.RUNWEI_SLASH_ATTACHED
local runweiMark = SP.RUNWEI_MARK_ATTACHED

local stages = {
  [yufo] = { setup = true },
  [suxing] = { damage = true },
  [SP.SUXING_ATTACHED] = { damage = true },
  [baierbing] = { damage = true },
  [jiebing] = { last = true },
  [SP.JIEBING_ATTACHED] = { last = true },
  [runweiSlash] = { damage = true },
  [runweiMark] = { draw = true },
  qiao__skill_jin043_2 = { disrupt = true },
  qiao__skill_qun058_2 = { draw = true },
  qiao__skill_shu018a_1 = { draw = true, damage = true },
  qiao__skill_wei163_1 = { damage = true },
}

local function strength(ai, kind, owner)
  local value = Income.unknown(ai, owner)
  if kind == "companion" then return math.max(2 * value, Health.recovery(ai, owner, 1)) end
  if kind == "vanguard" then return math.max(1, 4 - owner:getHandcardNum()) * value end
  if kind == "wild" then return math.max(2, 4 - owner:getHandcardNum()) * value + 1 end
  return value
end

local function markCost(ai, kind, owner)
  if ai:isEnemy(owner) then return 0 end
  local rebate = SP.totalHegMarks(owner) == 1 and Income.unknown(ai, owner) or 0
  return math.max(0, 0.75 * strength(ai, kind, owner) - rebate)
end

local function cheapestMark(ai, kinds, excludeSelf)
  local best
  for _, owner in ipairs(SP.runweiSources(ai.room, ai.player)) do
    if not excludeSelf or owner ~= ai.player then
      for _, kind in ipairs(SP.availableHegMarks(owner)) do
        if not kinds or table.contains(kinds, kind) then
          best = math.min(best or math.huge, markCost(ai, kind, owner))
        end
      end
    end
  end
  return best or math.huge
end

function M.markChoice(ai, choices, key)
  local sources = table.filter(SP.runweiSources(ai.room, ai.player), function(p)
    return (key == "#qiao__runwei_other-pick" or p ~= ai.player) and #SP.availableHegMarks(p) > 0
  end)
  local best, low
  for _, choice in ipairs(choices) do
    local id, kind = choice:match("^qiao_runwei_mark_owner:([%-0-9]+)::(.+)$")
    local owner = id and ai.room:getPlayerById(tonumber(id))
    if not kind then
      kind = choice:match("^@!!(.+)$")
      owner = table.find(sources, function(p) return kind and p:getMark("@!!" .. kind) > 0 end)
    end
    if kind and owner then
      local cost = markCost(ai, kind, owner)
      if not low or cost < low then best, low = choice, cost end
    end
  end
  return best
end

local names = {
  [jiebing] = { "qiao__slash", "qiao__nullification" },
  [SP.JIEBING_ATTACHED] = { "qiao__slash", "qiao__nullification" },
  [runweiSlash] = { "qiao__slash", "qiao__jink" },
  qiao__skill_qun058_2 = { "qiao__befriend_attacking", "qiao__known_both" },
  qiao__skill_shu018a_1 = { "ex_nihilo", "qiao__duel" },
}
local damageNames = {
  "qiao__slash", "qiao__fire__slash", "qiao__thunder__slash", "qiao__ice__slash",
  "qiao__duel", "qiao__fire_attack", "qiao__archery_attack", "qiao__savage_assault",
  "qiao__drowning", "qiao__unexpectation", "qiao__burning_camps", "qiao__collateral",
}
names[suxing], names[SP.SUXING_ATTACHED] = damageNames, damageNames

local function valueOfMaterials(ai, button, card)
  if button == runweiSlash then return cheapestMark(ai) end
  if button == runweiMark then return cheapestMark(ai, { "companion", "wild" }, true) end
  local cost = 0
  for _, id in ipairs(card.subcards) do
    if button == yufo then
      local owner = ai.room:getCardOwner(id)
      if not owner or owner == ai.player then return math.huge end
      cost = cost - V.remove(ai, owner, {card_data = {{ "$Equip", { id } }}}, false)
        - V.draw(ai, ai.player) - V.draw(ai, owner)
    elseif button == suxing or button == SP.SUXING_ATTACHED or button == "qiao__skill_jin043_2" then
      cost = cost + 0.4 * Income.unknown(ai, ai.player)
    else
      cost = cost + Cost.value(ai, id, card.trueName)
    end
  end
  if button == baierbing and #card.subcards == 1 then
    local trick = Fk:getCardById(card.subcards[1], true)
    local _, gain = Cards.bestCandidate(ai, trick:getAvailableTargets(ai.player, { bypass_times = true }), function(to)
      return V.card(ai, trick, to)
    end)
    cost = cost - math.max(0, gain or 0) * 0.45
  end
  if button == "qiao__skill_jin058_1" then
    cost = cost - Diplomacy.resourceScore(ai, ai.room.current, -0.5 * Health.baseUnit(ai))
  end
  return cost
end

local function evaluate(ai, button, pattern, stage, budget)
  local card = ai.handler:getUsingCard()
  if not card or (pattern and card.trueName ~= pattern) then return end
  if button == "qiao__skill_shu018a_1" and stage
    and ((stage == "draw") ~= (card.trueName == "ex_nihilo")) then return end
  local cost = valueOfMaterials(ai, button, card)
  local reply, gain
  if budget then
    if budget > cost then reply, gain = Requests.reply(ai), budget - cost end
  elseif card.trueName == "collateral" then
    if Cards.selectCollateral(ai, card) then
      local holder, victim = table.unpack(ai:getSelectedTargets())
      local slash = Fk:cloneCard("qiao__slash")
      gain = victim and Cards.attackValue(ai, slash, victim, nil, holder)
      if gain and gain > cost then reply = Requests.reply(ai) end
    end
  else
    reply, gain = V.selectCardTargets(ai, card, 1, cost)
  end
  if type(reply) ~= "table" then return end
  if button == jiebing or button == SP.JIEBING_ATTACHED then
    reply.card.subcards = table.simpleClone(card.subcards)
  end
  return reply, budget and gain or gain - cost
end

local function use(ai, button, pattern, stage, budget, selected)
  local best, score
  local options = names[button] or { false }
  for _, option in ipairs(options) do
    if not selected then ai:selectSkill(button, true) end
    if option then ai.handler:updateInteraction(option) end
    local function consider()
      local reply, gain = evaluate(ai, button, pattern, stage, budget)
      if reply and (not score or gain > score) then best, score = reply, gain end
      ai:unSelectAllTargets()
    end
    consider()
    for _, id in ipairs(ai:getEnabledCards()) do
      ai:selectCard(id, true)
      if button == suxing or button == SP.SUXING_ATTACHED then
        consider()
        if ai.handler:getUsingCard() then break end
      else
        consider()
        ai:selectCard(id, false)
      end
    end
    if selected then
      for _, id in ipairs(ai:getSelectedCards()) do ai:selectCard(id, false) end
    else
      ai:unSelectAll()
    end
  end
  return best, score
end

local markActions = {
  { name = "qiao_runwei_companion_peach", kind = "companion", recover = true },
  { name = "qiao_runwei_companion_draw", kind = "companion", draw = 2 },
  { name = "qiao_runwei_vanguard", kind = "vanguard" },
  { name = "qiao_runwei_yinyang_draw", kind = "yinyangfish", draw = 1 },
}

local function markPlay(ai)
  ai:selectSkill(runweiMark, true)
  local best, reply = 0
  for _, action in ipairs(markActions) do
    local gain = action.recover and Health.recovery(ai, ai.player, 1)
      or V.draw(ai, ai.player, action.draw or math.max(0, 4 - ai.player:getHandcardNum()))
    local value = gain - cheapestMark(ai, { action.kind, "wild" }, true)
    if value > best then
      ai.handler:updateInteraction(action.name)
      local attempt = Requests.reply(ai)
      if type(attempt) == "table" then best, reply = value, attempt end
    end
  end
  ai:unSelectAll()
  return reply
end

function M.play(ai, stage)
  for _, button in ipairs(ai:getEnabledSkills()) do
    if stages[button] and stages[button][stage] then
      local reply
      if button == runweiMark then reply = markPlay(ai) else reply = use(ai, button, nil, stage) end
      if reply then return reply end
    end
  end
end

local answers = {
  slash = { baierbing, suxing, SP.SUXING_ATTACHED, runweiSlash, jiebing, SP.JIEBING_ATTACHED },
  jink = { runweiSlash },
  peach = { yufo, runweiMark },
  nullification = { "qiao__skill_jin058_1", jiebing, SP.JIEBING_ATTACHED },
}

function M.answer(ai, name, budget)
  local best, score
  local enabled = ai:getEnabledSkills()
  for _, button in ipairs(answers[name] or {}) do
    if table.contains(enabled, button) then
      local reply, gain = use(ai, button, name, nil, budget)
      if reply and (not score or gain > score) then best, score = reply, gain end
    end
  end
  return best
end

function M.selected(ai, button)
  if not stages[button] or button == runweiMark then return end
  return use(ai, button, nil, nil, nil, true) or ""
end

function M.nativeCard(ai, skill, extra)
  if skill == "userealcard_skill" then
    local best, score
    for _, id in ipairs(ai:getEnabledCards()) do
      ai:selectCard(id, true)
      local card = ai.handler:getUsingCard()
      if card then
        local reply, gain = V.selectCardTargets(ai, card, card.skill:getMaxTargetNum(ai.player, card))
        if type(reply) == "table" and (not score or gain > score) then best, score = reply, gain end
      end
      ai:unSelectAllTargets()
      ai:selectCard(id, false)
    end
    return best or ""
  end
  if skill == "virtual_viewas" then
    local best, score
    for _, name in ipairs(extra.choices or {}) do
      if extra.namebox or #(extra.all_choices or {}) > 1 then
        local i = table.indexOf(extra.all_choices, name)
        ai.handler:updateInteraction({ elemType = "OptionBox", option = "OK" })
        ai.handler:updateInteraction({ elemType = "ExpandItem", name = name, cid = i })
      end
      local paid = #ai:getSelectedCards() > 0 or not extra.card_filter or extra.card_filter.n[1] == 0
        or Cost.select(ai, extra.card_filter.n[1])
      local card = paid and ai.handler:getUsingCard()
      if card then
        local cost = 0
        for _, id in ipairs(ai:getSelectedCards()) do cost = cost + Cost.value(ai, id) end
        if card.trueName == "collateral" then
          local reply = Cards.selectCollateral(ai, card)
          if reply then return Requests.reply(ai) end
        else
          local reply, gain = V.selectCardTargets(ai, card, card.skill:getMaxTargetNum(ai.player, card), cost)
          if type(reply) == "table" and (not score or gain - cost > score) then best, score = reply, gain - cost end
        end
      end
      ai:unSelectAllTargets()
    end
    return best or ""
  end
end

return M
