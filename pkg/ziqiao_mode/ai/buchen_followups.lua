local D = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_decisions"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Phases = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.phase_decisions"
local N = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local E = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local H = require "packages.hegemony.util"
local M = {}

local function placing(ai)
  local p = ai.player
  local nextSeat = p:getNextAlive()
  return R.bestCard(ai:getEnabledCards(), function(id)
    local card = Fk:getCardById(id)
    local gain = Cost.gainValue(ai, nextSeat, card) - Income.unknown(ai, nextSeat)
    return Diplomacy.resourceScore(ai, nextSeat, gain) - Cost.value(ai, id)
  end)
end

local function rangjie(ai)
  local p = ai.player
  local ids, n, price = p:getCardIds("h"), 0, math.huge
  for _, id in ipairs(ids) do
    if Fk:getCardById(id).suit == Card.Heart then n = n + 1 end
    price = math.min(price, Cost.value(ai, id))
  end
  if #ids == 0 then return false end
  local change = Phases.change(ai, p) and 1 or -1
  return Personality.binaryValue(ai, n / #ids, change, Health.recovery(ai, p, 1) - price) > 0
end

local function juyi(ai)
  local p, n = ai.player, 0
  for _ in pairs(H.getKingdomPlayersNum(ai.room)) do n = n + 1 end
  local value = Income.drawValue(ai, p, n)
  if p.general ~= "ziqiao_heg__weiwu050" or p.kingdom == "wild" then return value > 0 end
  local loss = 0
  for _, to in ipairs(ai.room:getOtherPlayers(p)) do
    if to.kingdom == "unknown" then return value > 0 end
    if ai:isFriend(to) then loss = loss + Health.damage(ai, to.hp * 0.5) + Income.unknown(ai, to) end
  end
  return value + require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value").wild > loss
end

function M.invoke(ai, name, key)
  if name == "ziqiao__skill_han042_1" then return rangjie(ai) end
  if name == "ziqiao__skill_shu017_2" then
    local frame = R.context(ai, name)
    local to = frame and frame.target
    return to ~= nil and ai:isFriend(to) and frame.data.damage >= to.hp
  end
  if name == "ziqiao__skill_shujin082_1" then
    local frame = R.context(ai, name)
    local from = frame and frame.data.from
    return from ~= nil and ai:isEnemy(from) and (Removal.pick(ai, from, "he", false) ~= nil)
  end
  if key == "#ziqiao_juyi-wild" then return juyi(ai) end
end

local function liejie(ai)
  local frame = R.context(ai, "ziqiao__skill_hanwei032_2")
  local from, p = frame and frame.data.from, ai.player
  local draw = Income.unknown(ai, p)
  for _ = 1, 2 do
    local id = R.bestOutcome(ai:getEnabledCards(), function(cid)
      local card = Fk:getCardById(cid)
      if card.trueName == "peach" and Health.spendPeach(ai, card) then return end
      local value = draw - Cost.value(ai, cid)
      if from and not from.dead and card.color == Card.Red then
        local loss = from:isNude() and draw or -Diplomacy.resourceScore(ai, from, Income.unknown(ai, from))
        value = value + (ai:isFriend(from) and draw or math.min(draw, math.max(0, loss)))
      end
      return value
    end, 0)
    if not id then break end
    ai:selectCard(id, true)
  end
  return R.reply(ai)
end

local function targetGain(ai, use, to, remove)
  if remove then
    local gain = N.prevent(ai, use, {to})
    local _, loot = Removal.pick(ai, to, "he", true)
    if ai:isFriend(to) then
      gain = gain - (to:isNude() and 0 or Income.unknown(ai, to))
    else
      gain = gain + (loot or 0)
    end
    return gain
  end
  if use.card.trueName == "collateral" then
    return ai:hostileScore(to, #to:getEquipments(Card.SubtypeWeapon))
  end
  return require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_values").extraTarget(ai, use, to)
end

local function jianmu(ai, choices, name)
  local frame = R.context(ai, name)
  local use = frame and frame.data
  if not use then return "" end
  local best, score = nil, 0
  for _, choice in ipairs(choices) do
    local remove = choice == "ziqiao_jianmu_remove"
    if remove or choice == "ziqiao_jianmu_add" then
      local value = 0
      for _, to in ipairs(remove and use.tos or E.candidates(ai.room, use)) do
        if to ~= ai.player and ai.player:distanceTo(to) <= 1 then
          value = value + math.max(0, targetGain(ai, use, to, remove) or 0)
        end
      end
      if value > score then best, score = choice, value end
    end
  end
  return best or ""
end

function M.choice(ai, name, choices)
  if table.contains(choices, "ziqiao_jieshou_hp") then
    local p = ai.player
    local gain = Income.drawValue(ai, p, 2) + (p:isKongcheng() and Income.unknown(ai, p) or 0)
    return p.hp > 1 and gain > Health.selfLoss(ai, 1) and "ziqiao_jieshou_hp" or "ziqiao_jieshou_stop"
  elseif table.contains(choices, "ziqiao_jianmu_add") or table.contains(choices, "ziqiao_jianmu_remove") then
    return jianmu(ai, choices, "ziqiao__skill_am_qunhan068_1")
  end
end

function M.active(ai, key, fields, extra)
  if key == "#ziqiao_rangjie-top" then
    local id = placing(ai)
    if id then ai:selectCard(id, true) return R.reply(ai) end
  elseif key == "#ziqiao_liejie-cost" then
    return liejie(ai)
  elseif key == "#ziqiao_liejie-pay" then
    return D.payment(ai, extra.min_num)
  elseif key == "#ziqiao_juxian-damage" then
    local cost = D.pay(ai, 1)
    if not cost then return "" end
    local draw = Income.drawValue(ai, ai.player, 1)
    return D.targets(ai, function(to)
      local value = Damage.attackPayoff(ai, to, 1, fk.NormalDamage, { source = ai.player })
      if value and -ai:attitude(to) * value > draw + cost then return ai:hostileScore(to, value) end
    end)
  elseif key == "#ziqiao_jianmu-add" or key == "#ziqiao_jianmu-remove" then
    local frame = R.context(ai, "ziqiao__skill_am_qunhan068_1")
    if not frame then return "" end
    return D.targets(ai, function(to) return targetGain(ai, frame.data, to, key == "#ziqiao_jianmu-remove") end, 0, extra.num)
  elseif key == "#ziqiao_jincai-add-target" then
    local frame = R.context(ai, "ziqiao__skill_shuqun072_2")
    if not frame then return "" end
    local use = frame.data
    return D.targets(ai, function(to)
      local fixed = extra.ziqiaoFixedTargetRoles or (extra.extra_data or {}).ziqiaoFixedTargetRoles
      if fixed then return D.slash(ai, to, D.player(ai, next(fixed))) end
      local value = targetGain(ai, use, to, false)
      if not value or value <= 0 then return end
      if ai:isEnemy(to) and not to:isKongcheng() then
        local n = to:getHandcardNum()
        if ai.player.hp <= 1 then return end
        local decline = -Diplomacy.resourceScore(ai, to, n * Income.unknown(ai, to)) - Health.selfLoss(ai, 1)
        return Personality.binaryValue(ai, 1 / (n + 1), decline, value)
      end
      return value
    end)
  end
end

function M.chosen(ai, key, target, areas)
  if key == "#ziqiao_jieshou-discard" then return Removal.choose(ai, target, areas, false) end
  if key == "#ziqiao_rangjie-reveal" then
    local ids = target:getCardIds("h")
    local best = R.bestCard(ids, function(id)
      if not ai.player:cardVisible(id, nil, true) then return 0 end
      local heart = Fk:getCardById(id).suit == Card.Heart
      return (heart == ai:isEnemy(target)) and 1 or -1
    end)
    if best and ai.player:cardVisible(best, nil, true) then return best end
    return -1
  end
end

return M
