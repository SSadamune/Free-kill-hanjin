local Board = require "packages.qiao.pkg.qiao_mode.ai.board"
local Bian = require "packages.qiao.pkg.qiao_generals.util.bian_common"
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local D = require "packages.qiao.pkg.qiao_mode.ai.skill_decisions"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local G = require "packages.qiao.pkg.qiao_mode.ai.general_value"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local H = require "packages.hegemony.util"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local R = require "packages.qiao.pkg.qiao_mode.ai.requests"
local Wu = require "packages.qiao.pkg.qiao_generals.util.zhen_shi_lord_wu"

local M = {}

-- Only the owner can value an unrevealed deputy. We do not inspect the
-- replacement pool before the server offers its actual candidates.
function M.change(ai, to)
  if not to or not ai:isFriend(to) then return false end
  local deputy = to == ai.player and Exchange.actualGeneral(to, true) or Exchange.publicGeneral(to, true)
  if not deputy or deputy == "anjiang" or deputy == "" then return false end
  return G.value(ai, deputy, to, true) < 4
end

function M.choice(ai, key, fields, choices)
  if key == "#qiao__wei020_change" or key == "#qiao__skill_wu022_2-change" then
    return table.contains(choices, "changeDeputy") and M.change(ai, ai.player) and "changeDeputy" or "Cancel"
  elseif key == "#qiao__skill_han003_1-hide" then
    local target = D.player(ai, fields[3])
    if not target then return end
    return R.bestOutcome(choices, function(option)
      local general = option:split(":")[4]
      if Fk.generals[general] then
        local value = G.value(ai, general, target, option:startsWith("qiao_han003_hide_deputy"))
        return ai:isFriend(target) and -value or value
      end
    end)
  end
end

-- Keep the cheapest combination per card count and translated name length.
-- Length eight and above has the same HP penalty.
local function fangzhu(ai)
  local p = ai.player
  if p.faceup then return "" end
  local dp = {[0] = {[0] = {price = 0, ids = {}}}, {}, {}, {}, {}}
  for _, id in ipairs(ai:getEnabledCards()) do
    local text = Fk:translate(Fk:getCardById(id).name)
    local size, price = utf8.len(text) or #text, Cost.value(ai, id)
    for n = 4, 1, -1 do
      for length, plan in pairs(dp[n-1]) do
        local total = math.min(8, size + length)
        if not dp[n][total] or dp[n][total].price > plan.price + price then
          local ids = table.simpleClone(plan.ids)
          table.insert(ids, id)
          dp[n][total] = {ids = ids, price = plan.price + price}
        end
      end
    end
  end
  local best, budget = nil, Income.drawValue(ai, p, Income.drawPhaseCount(ai, p))
    + Health.damage(ai, 1) + math.max(0, p:getHandcardNum() - p:getMaxCards())
  for length = 4, 8 do
    local plan = dp[4][length]
    if plan and (length < 8 or p.hp > 1) then
      local cost = plan.price + (length > 7 and Health.selfLoss(ai, 1) or 0)
      if cost < budget then best, budget = plan.ids, cost end
    end
  end
  if not best then return "" end
  for _, id in ipairs(best) do ai:selectCard(id, true) end
  return R.reply(ai)
end

local function diaoduMove(ai, from, to, id)
  if not H.compareKingdomWith(from, ai.player) or not ai:isFriend(to)
    or from == to or not Bian.canMoveEquipTo(from, to, id, ai.player) then return end
  local value = Board.moveScore(ai, from, to, id)
  if value then return value + D.draw(ai, to) end
end

function M.diaoduCard(ai, from, ids)
  local p = ai.player
  if p:isHandAreaSealed() or not H.compareKingdomWith(from, p) then return end
  return R.bestCard(ids, function(id)
    if from ~= p and from:hasShownSkill(Wu.JUBAO) and Wu.isProtectedTreasure(from, p, id) then return end
    local card = Fk:getCardById(id)
    local reuse = p:canSkip(Player.Play) and not p:prohibitUse(card) and not p:isProhibited(p, card)
      and not from:getVirtualEquip(id)
    if p == from then
      if reuse and card.sub_type == Card.SubtypeWeapon then return D.draw(ai, p) + 1 end
    elseif reuse and p:hasEmptyEquipSlot(card.sub_type) then
      return (Board.moveScore(ai, from, p, id) or 0) + D.draw(ai, p)
    elseif from:getVirtualEquip(id) then
      return (Board.moveScore(ai, from, nil, id) or 0) + Cost.gainValue(ai, p, card)
    end
  end)
end

local function bestMove(ai, filter, zone)
  local source, dest, value = nil, nil, 0
  local players = ai.room:getPresentPlayers()
  for _, from in ipairs(players) do
    for _, id in ipairs(from:getCardIds(zone)) do
      for _, to in ipairs(players) do
        local score = filter(ai, from, to, id)
        if score and score > value then source, dest, value = from, to, score end
      end
    end
  end
  return source, dest, value
end

function M.diaodu(ai, choices)
  local take, move = "#qiao__skill_wu022_1-obtain", "#qiao__skill_wu022_1-move"
  local gain, shift = 0, 0
  if table.contains(choices, take) then
    for _, from in ipairs(ai.room:getPresentPlayers()) do
      local _, value = M.diaoduCard(ai, from, from:getCardIds("e"))
      gain = math.max(gain, value or 0)
    end
  end
  if table.contains(choices, move) then
    local _, _, value = bestMove(ai, diaoduMove, "e")
    shift = value
  end
  if shift > 0 and shift >= gain then return move end
  return gain > 0 and take or "Cancel"
end

local function qiaobian(ai)
  local _, _, gain = bestMove(ai, function(robot, from, to, id)
    if from ~= to and from:canMoveCardInBoardTo(to, id) then return Board.moveScore(robot, from, to, id) end
  end, "ej")
  if gain <= 0 then return "" end
  local opportunity = 0
  for _, id in ipairs(ai.player:getCardIds("h")) do
    local card = Fk:getCardById(id)
    if ai.player:canUse(card) and not ai.player:prohibitUse(card) then
      opportunity = opportunity + Cost.holdValue(ai, id)
    end
  end
  return D.payment(ai, 1, gain - opportunity)
end

function M.active(ai, key)
  if key == "#qiao__skill_wei014_2-discard" then return fangzhu(ai) end
  if key == "#qiao__skill_wei009_1-discard-play" then return qiaobian(ai) end
  if key == "#qiao__skill_wu022_1-move-pair" then
    local from, to = bestMove(ai, diaoduMove, "e")
    if from and table.contains(ai:getEnabledTargets(), from) then
      ai:selectTarget(from, true)
      if table.contains(ai:getEnabledTargets(), to) then
        ai:selectTarget(to, true)
        return R.reply(ai)
      end
      ai:unSelectAllTargets()
    end
    return Board.choosePlayers(ai, "e", function(a,b,id) return diaoduMove(ai,a,b,id) ~= nil end)
  end
end

function M.qice(ai)
  local V = require "packages.qiao.pkg.qiao_mode.ai.sp_values"
  local p, hand = ai.player, ai.player:getCardIds("h")
  local item = ai.handler.scene:getAllItems("Interaction")["1"]
  local best, threshold = nil, 0
  for _, id in ipairs(hand) do threshold = threshold + Cost.value(ai, id) end
  for _, name in ipairs(item and item.spec.choices or {}) do
    local card = Fk:cloneCard(name)
    card.skillName = "qiao__skill_wei020_1"
    card:addSubcards(hand)
    ai.handler:updateInteraction(name)
    local reply, score
    if card.trueName == "alliance_feast" then
      local target, value = R.bestOutcome(ai:getEnabledTargets(), function(to) return D.feast(ai, to) end, threshold)
      if target then
        ai:selectTarget(target, true)
        reply, score = R.reply(ai), value
      end
    else
      reply, score = V.selectCardTargets(ai, card, math.min(#hand, card.skill:getMaxTargetNum(p, card)), threshold)
    end
    if type(reply) == "table" and (score > threshold or score == threshold and name == "qiao__foresight") then
      best, threshold = reply, score
    end
    ai:unSelectAllTargets()
  end
  return best
end

return M
