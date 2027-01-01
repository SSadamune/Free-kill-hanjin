local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"

local M = {}
local givePrompts = {
  ["#ziqiao__skill_han005_1-give"] = true,
  ["#ziqiao_lizhi-give"] = true,
}
local BOTONG = "ziqiao__skill_han012_2"
local distributeSkills = {
  [BOTONG] = true,
  ziqiao__skill_han055_2 = true,
  ziqiao__skill_wei003_2 = true,
  ziqiao__sihai_guiping_skill = true,
}

local function giftValue(ai, target, id)
  return Cost.gainValue(ai, target, Fk:getCardById(id))
end

local function transferScore(ai, target, gift, cost, count)
  return Diplomacy.actionScore(ai, { [target] = Income.received(ai, target, gift, count) }, -cost)
end

local function bundle(ai, target, count, cards)
  if #cards < count then return end
  local remaining, picked = table.simpleClone(cards), {}
  local gift, cost, score = 0, 0, 0
  for index = 1, count do
    local id, value = Requests.bestCard(remaining, function(candidate)
      return transferScore(ai, target, gift + giftValue(ai, target, candidate), cost + Cost.value(ai, candidate), index)
    end)
    table.removeOne(remaining, id)
    table.insert(picked, id)
    gift = gift + giftValue(ai, target, id)
    cost, score = cost + Cost.value(ai, id), value
  end
  return { cards = picked, score = score }
end

local function chooseBundle(ai, targets, count, cancelable)
  local candidates = {}
  local enabled = ai:getEnabledCards()
  for _, target in ipairs(targets) do
    local plan = bundle(ai, target, count, enabled)
    if plan then table.insert(candidates, plan) end
  end
  local best = Requests.bestOutcome(candidates, function(plan) return plan.score end, cancelable and 0 or nil)
  if not best then return "" end
  for _, id in ipairs(best.cards) do
    if not table.contains(ai:getEnabledCards(), id) then return "" end
    ai:selectCard(id, true)
  end
  return Requests.reply(ai)
end

local function distribute(ai, extra, cancelable)
  local candidates, cards = {}, ai:getEnabledCards()
  local targets = ai:getEnabledTargets()
  table.sort(targets, function(a, b) return a.seat < b.seat end)
  for _, target in ipairs(targets) do
    if (extra.residued_list[tostring(target.id)] or 0) > 0 then
      local id, value = Requests.bestCard(cards, function(id)
        -- 〖博通〗的材料已在处理区，分配时无需再次支付留牌价值。
        local cost = extra.skillName == BOTONG and 0 or Cost.value(ai, id)
        return transferScore(ai, target, giftValue(ai, target, id), cost, 1)
      end)
      if id then table.insert(candidates, { target = target, id = id, score = value }) end
    end
  end
  local best = Requests.bestOutcome(candidates, function(plan) return plan.score end, cancelable and 0 or nil)
  if not best then return "" end
  ai:selectTarget(best.target, true)
  if not table.contains(ai:getEnabledCards(), best.id) then return "" end
  ai:selectCard(best.id, true)
  return Requests.reply(ai)
end

function M.active(ai, data)
  local skill, prompt, cancelable, extra = table.unpack(data)
  extra = extra or {}
  if skill == "distribution_select_skill" and distributeSkills[extra.skillName] then
    return distribute(ai, extra, cancelable)
  end
  if skill ~= "choose_cards_skill" then return end
  local fields = (prompt or ""):split(":")
  if givePrompts[fields[1]] then
    local id = tonumber(fields[3])
    local target = id and ai.room:getPlayerById(id)
    if target then return chooseBundle(ai, { target }, extra.min_num, cancelable) end
  elseif fields[1] == "#ziqiao__skill_wei003_2-choose" then
    return chooseBundle(ai, ai.room:getOtherPlayers(ai.player), extra.min_num, cancelable)
  end
end

return M
