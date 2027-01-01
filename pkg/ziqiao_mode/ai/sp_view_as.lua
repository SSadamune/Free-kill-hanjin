local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local MarkerValue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local SlashDefense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local V = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_values"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local M = {}

local jiebing = "ziqiao__skill_han016b_2"
local suxing = "ziqiao__skill_han088_2"
local baierbing = "ziqiao__retinue_skill_baierbing"
local yufo = "ziqiao__skill_han056_1"
local runweiSlash = SP.RUNWEI_SLASH_ATTACHED
local runweiMark = SP.RUNWEI_MARK_ATTACHED

local stages = {
  ziqiao__skill_han061_2 = { damage = true },
  [yufo] = { setup = true },
  [suxing] = { damage = true },
  [SP.SUXING_ATTACHED] = { damage = true },
  [baierbing] = { damage = true },
  [jiebing] = { last = true },
  [SP.JIEBING_ATTACHED] = { last = true },
  [runweiSlash] = { damage = true },
  [runweiMark] = { draw = true },
  ziqiao__skill_jin043_2 = { disrupt = true },
  ziqiao__skill_qun058_2 = { draw = true },
  ziqiao__skill_shu018a_1 = { draw = true, damage = true },
  ziqiao__skill_wei163_1 = { damage = true },
}

local function markCost(ai, kind, owner)
  local price = MarkerValue.baseValue(ai.room, owner, kind)
  local last = SP.totalHegMarks(owner) == 1
  local shuanghuai = "ziqiao__skill_wu078_2"
  if last and (owner == ai.player or owner:hasShownSkill(shuanghuai)) and Cost.effectable(owner, shuanghuai) then
    price = price - Income.drawValue(ai, owner, 1)
  end
  return -Diplomacy.resourceScore(ai, owner, -price)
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
    return (key == "#ziqiao__runwei_other-pick" or p ~= ai.player) and #SP.availableHegMarks(p) > 0
  end)
  local best, low
  for _, choice in ipairs(choices) do
    local id, kind = choice:match("^ziqiao_runwei_mark_owner:([%-0-9]+)::(.+)$")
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
  [jiebing] = { "ziqiao__slash", "ziqiao__nullification" },
  [SP.JIEBING_ATTACHED] = { "ziqiao__slash", "ziqiao__nullification" },
  [runweiSlash] = { "ziqiao__slash", "ziqiao__jink" },
  ziqiao__skill_qun058_2 = { "ziqiao__befriend_attacking", "ziqiao__known_both" },
  ziqiao__skill_shu018a_1 = { "ex_nihilo", "ziqiao__duel" },
}
local damageNames = {
  "ziqiao__slash", "ziqiao__fire__slash", "ziqiao__thunder__slash", "ziqiao__ice__slash",
  "ziqiao__duel", "ziqiao__fire_attack", "ziqiao__archery_attack", "ziqiao__savage_assault",
  "ziqiao__drowning", "ziqiao__unexpectation", "ziqiao__burning_camps", "ziqiao__collateral",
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
    elseif button == suxing or button == SP.SUXING_ATTACHED or button == "ziqiao__skill_jin043_2" then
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
  if button == "ziqiao__skill_han061_2" then
    local chance = 0.5
    if card.trueName == "fire_attack" then
      local suits = {}
      for _, id in ipairs(ai.player:getCardIds("h")) do
        if not table.contains(card.subcards, id) and not ai.player:prohibitDiscard(id) then
          table.insertIfNeed(suits, Fk:getCardById(id).suit)
        end
      end
      if #suits == 0 then return math.huge end
      chance = #suits / 4
    end
    cost = cost - require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality").binaryValue(ai, chance,
      Income.drawValue(ai, ai.player, 2))
  end
  if button == "ziqiao__skill_jin058_1" then
    local current = ai.room.current
    -- 减掉本回合的最后一次出杀会打断队友的计划，保留救命无懈的余地。
    local trust = Diplomacy.allianceTrust(ai, current)
    if trust > 0 and current ~= ai.player and current.phase <= Player.Play then
      local Timing = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
      local scope = current.phase == Player.Play and Player.HistoryPhase or Player.HistoryTurn
      local last = Timing.remainingUses(current, scope) == 1
      cost = cost + trust * Health.baseUnit(ai) * (last and 1.6 or 0.8) * Diplomacy.supportWeight(ai, current)
    else
      cost = cost - Diplomacy.resourceScore(ai, current, -0.5 * Health.baseUnit(ai))
    end
  end
  return cost
end

local function evaluate(ai, button, pattern, stage, budget)
  local card = ai.handler:getUsingCard()
  if not card or (pattern and card.trueName ~= pattern) then return end
  if button == "ziqiao__skill_shu018a_1" and stage
    and ((stage == "draw") ~= (card.trueName == "ex_nihilo")) then return end
  local cost = valueOfMaterials(ai, button, card)
  local reply, gain
  if budget then
    if budget > cost then reply, gain = Requests.reply(ai), budget - cost end
  elseif card.trueName == "collateral" then
    if Cards.selectCollateral(ai, card) then
      local holder, victim = table.unpack(ai:getSelectedTargets())
      local slash = Fk:cloneCard("ziqiao__slash")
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
  { name = "ziqiao_runwei_companion_peach", kind = "companion", recover = true },
  { name = "ziqiao_runwei_companion_draw", kind = "companion", draw = 2 },
  { name = "ziqiao_runwei_vanguard", kind = "vanguard" },
  { name = "ziqiao_runwei_yinyang_draw", kind = "yinyangfish", draw = 1 },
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
  nullification = { "ziqiao__skill_jin058_1", jiebing, SP.JIEBING_ATTACHED },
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
