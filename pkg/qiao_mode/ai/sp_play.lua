local Cards = require "packages.qiao.pkg.qiao_mode.ai.cards"
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Removal = require "packages.qiao.pkg.qiao_mode.ai.removal"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"
local V = require "packages.qiao.pkg.qiao_mode.ai.sp_values"
local ViewAs = require "packages.qiao.pkg.qiao_mode.ai.sp_view_as"
local PairHp = require "packages.qiao.pkg.qiao_mode.rules.pair_hp"
local Draft = require "packages.qiao.pkg.qiao_mode.rules.selection"
local Heg = require "packages.hegemony.util"

local M = {}
local policies = {}
local alliance = "qiao__alliance"
local heyi = "qiao__skill_wu054_1"
local tried = setmetatable({}, { __mode = "k" })

local function targets(ai, score, max)
  return Requests.targets(ai, V.positive(score), max)
end

function policies.han016b_1(ai)
  local player = ai.player
  local ids = ai:getEnabledCards()
  table.sort(ids, function(a, b) return Cost.value(ai, a) < Cost.value(ai, b) end)
  for i = 1, math.min(2, #ids) do
    ai:selectCard(ids[i], true)
    local reply = targets(ai, function(to)
      local side = V.side(ai, to)
      if side == 0 then return end
      local ownHand = player:getHandcardNum()
      local loss, gift = 0, 0
      for _, id in ipairs(ai:getSelectedCards()) do
        if ai.room:getCardArea(id) == Card.PlayerHand then ownHand = ownHand - 1 end
        loss = loss + Cost.value(ai, id)
        gift = gift + Cost.gainValue(ai, to, Fk:getCardById(id))
      end
      local minimum = math.huge
      for _, p in ipairs(ai.room:getPresentPlayers()) do
        if p ~= player then minimum = math.min(minimum, p:getHandcardNum()) end
      end
      local draw = to:getHandcardNum() <= math.min(minimum, player:getHandcardNum())
        or ownHand <= minimum
      local transfer = side * Income.received(ai, to, gift * 0.55, i)
      local balance = (draw and 1 or 0) + ownHand - player:getHandcardNum()
      return transfer + (draw and Income.unknown(ai, player) or 0)
        + Income.handChange(ai, player, balance) - loss
    end)
    if reply ~= "" then return reply end
    ai:unSelectAllTargets()
  end
end

function policies.han050_1(ai)
  local target, gain = Cards.bestTarget(ai, V.positive(function(to)
    local value = Damage.enemyValue(ai, to, 1, fk.NormalDamage, { source = ai.player })
    if value and to.hp + to.shield > 1 then
      -- The victim can end the whole turn. Price the actions still in hand.
      value = value - math.max(Income.unknown(ai, to), 0.75 * ai.player:getHandcardNum())
    end
    return value
  end))
  if not target then return end
  ai:selectTarget(target, true)
  if Cost.select(ai, 1, gain) then return Requests.reply(ai) end
end

function policies.qun019_1(ai)
  local slashes = #table.filter(ai.player:getHandlyIds(), function(id)
    return Fk:getCardById(id).trueName == "slash"
  end)
  return targets(ai, function(to)
    if not ai:isEnemy(to) then return end
    local chance = 0.75 ^ math.max(0, to:getHandcardNum() - slashes)
    local gain = V.damage(ai, to, ai.player) + V.draw(ai, ai.player)
    local risk = -V.damage(ai, ai.player, to) + V.draw(ai, ai.player, 0.3)
    return chance * gain - (1 - chance) * risk
  end)
end

function policies.shu050_1(ai)
  return targets(ai, function(to)
    if not ai:isEnemy(to) then return end
    local win, cost = V.winPindian(ai, to)
    return win * (V.draw(ai, ai.player, 3) + V.draw(ai, to))
      + (1 - win) * (V.draw(ai, to, 3) + V.draw(ai, ai.player)) - (cost or 0)
  end)
end

function policies.wu015b_1(ai)
  return targets(ai, function(to)
    local draw = math.max(0, math.min(5, to:getHandcardNum() - 1) - (ai.player:getHandcardNum() - 1))
    local lose = draw > 0 and V.draw(ai, ai.player, draw) or Health.recovery(ai, ai.player, 1)
    local win, cost = V.winPindian(ai, to)
    local otherDraw = math.max(0, math.min(5, ai.player:getHandcardNum() - 1) - (to:getHandcardNum() - 1))
    local help = otherDraw > 0 and V.draw(ai, to, otherDraw) or V.side(ai, to) * Health.recovery(ai, to, 1)
    return (1 - win) * lose + win * help - 0.5 * (cost or 0)
  end)
end

function policies.jin019_1(ai)
  return targets(ai, function(to)
    local count = math.max(0, to.maxHp - to:getHandcardNum())
    if ai:isFriend(to) then return V.draw(ai, to, count) - V.draw(ai, ai.player, 0.75) end
    if ai:isEnemy(to) then
      local hand = math.max(to.maxHp, to:getHandcardNum())
      return (math.ceil(hand / 4) - count - 0.75) * Income.unknown(ai, to)
    end
  end, math.floor(#ai.room:getPresentPlayers() / 2))
end

function policies.jin025_1(ai)
  local own = ai.player:getHandcardNum()
  local high, low = own, math.huge
  for _, p in ipairs(ai.room:getOtherPlayers(ai.player, false)) do
    if not p:isRemoved() then high, low = math.max(high, p:getHandcardNum()), math.min(low, p:getHandcardNum()) end
  end
  local draw = math.min(5, high + 1 - own)
  local discard = own + draw - low
  local enemy = table.find(ai.room:getPresentPlayers(), function(p)
    return ai:isEnemy(p) and p:getHandcardNum() > 0 and p:getHandcardNum() <= discard
  end)
  if draw > 0 and (discard <= draw or (enemy and low + enemy:getHandcardNum() >= own)) then
    return Requests.reply(ai)
  end
end

function policies.jin035_2(ai)
  if not Cost.select(ai, 1, Income.unknown(ai, ai.player)) then return end
  return targets(ai, function(to) return M.factionCard(ai, "qiao__fight_together", to) end)
end

function M.factionCard(ai, name, to)
  local card = Fk:cloneCard(name)
  local sum = 0
  for _, p in ipairs(ai.room:getPresentPlayers()) do
    if p == to or Heg.compareKingdomWith(to, p) or (name == "qiao__alliance_feast" and p == ai.player) then
      if not ai.player:isProhibited(p, card) then sum = sum + V.card(ai, card, p) end
    end
  end
  if name == "qiao__fight_together" and to.chained ~= true and not ai.player.chained then
    local _, damage = Cards.bestCandidate(ai, ai.room:getPresentPlayers(), function(p)
      if not p.chained and not Heg.compareKingdomWith(to, p) then
        return Damage.enemyValue(ai, p, 1, fk.NormalDamage, { source = ai.player })
      end
    end)
    sum = sum + 0.6 * (damage or 0)
  end
  return sum
end

function policies.han070_1(ai)
  local total = 0
  for _, name in ipairs({ "qiao__fight_together", "qiao__alliance_feast" }) do
    local card = Fk:cloneCard(name)
    local _, score = Cards.bestCandidate(ai, card:getAvailableTargets(ai.player), function(to)
      return M.factionCard(ai, name, to)
    end)
    total = total + math.max(0, score or 0)
  end
  if total >= 1.5 * Income.unknown(ai, ai.player) then return Requests.reply(ai) end
end

function policies.wei042_1(ai)
  if not table.find(ai.room:getPresentPlayers(), function(p) return ai:isFriend(p) and p ~= ai.player end)
    and ai.player.hp <= 2 then return end
  return targets(ai, function(to) return V.remove(ai, to, "ej", false) end)
end

function policies.wei067_1(ai)
  for _, first in ipairs(ai:getEnabledTargets()) do
    if ai:isEnemy(first) then
      ai:selectTarget(first, true)
      while not ai:okButtonEnabled() do
        local nextTarget = Cards.bestTarget(ai, function(to)
          if ai:isEnemy(to) then return #to:getCardIds("he") - Health.recovery(ai, to, 1) * 0.1 end
        end)
        if not nextTarget then break end
        ai:selectTarget(nextTarget, true)
      end
      if ai:okButtonEnabled() then return Requests.reply(ai) end
      ai:unSelectAllTargets()
    end
  end
end

function policies.wu031_1(ai)
  local skill = Fk.skills[ai.handler.skill_name]
  local count = skill:getMinCardNum(ai.player)
  local target, gain = Cards.bestTarget(ai, V.positive(function(to)
    if count <= 2 then return V.remove(ai, to, "he", count == 2) end
    if count == 3 then return Damage.enemyValue(ai, to, 1, fk.NormalDamage, { source = ai.player }) end
    if ai:isFriend(to) then return V.draw(ai, ai.player, 2) + V.draw(ai, to, 2) end
  end))
  if not target then return end
  ai:selectTarget(target, true)
  if Cost.discard(ai, count, gain) then return Requests.reply(ai) end
end

local stages = {
  han016b_1 = "support", han050_1 = "damage", han070_1 = "support",
  jin019_1 = "draw", jin025_1 = "draw", jin035_2 = "damage",
  qun019_1 = "damage", shu050_1 = "draw", wei042_1 = "disrupt", wei067_1 = "disrupt",
  wu015b_1 = "support", wu031_1 = "disrupt",
}

function M.selected(ai, name)
  local code = name and name:match("^qiao__skill_(.+)$")
  local policy = policies[code]
  if policy then
    local reply = policy(ai)
    if type(reply) == "table" then return reply end
    return ""
  end
end

local function allianceValue(ai, card, target)
  if not Heg.compareKingdomWith(ai.player, target, true) then return end
  local count = ai.player:hasShownSkill("qiao__skill_wu054_2") and 2 or 1
  local value = V.draw(ai, ai.player, count) - Cost.value(ai, card)
    - Income.received(ai, target, 0.5 * Cost.gainValue(ai, target, Fk:getCardById(card)), 1)
  if value > 0 then return value end
end

local function allianceAvailable(ai)
  local button, player = Fk.skills[alliance], ai.player
  for _, id in ipairs(player:getCardIds("he")) do
    if button:cardFilter(player, id, {}) and table.find(ai.room:getPresentPlayers(), function(to)
      return to ~= player and not to:isHandAreaSealed() and allianceValue(ai, id, to)
    end) then return true end
  end
end

function M.alliance(ai)
  local player = ai.player
  if ai.command == "PlayCard" then
    if not player:hasShownSkill("qiao__skill_wu054_2") or not ai.handler:skillButtonValidity(alliance) then return end
    ai.handler:selectSkill(alliance, { selected = true })
  end
  for _, id in ipairs(ai:getEnabledCards()) do
    ai:selectCard(id, true)
    local reply = targets(ai, function(to) return allianceValue(ai, id, to) end)
    if type(reply) == "table" then return reply end
    ai:unSelectAllTargets()
    ai:selectCard(id, false)
  end
  if ai.command == "PlayCard" then ai:unSelectAll() end
end

local function borrowOptions(ai)
  local button = Fk.skills[heyi]
  local options = button and button:getSkeleton().qiaoBorrowOptions
  if options then return options(ai.player) end
  return false, {}, {}
end

local function phaseAttempts(ai)
  local event = ai.room.logic:getCurrentEvent()
  local phase = event and event:findParent(GameEvent.Phase, true)
  local state = tried[ai.player]
  if not state or state.phase ~= phase then
    state = { phase = phase, options = {} }
    tried[ai.player] = state
  end
  return state.options
end

local function borrowChoice(ai, choices)
  local attempts = phaseAttempts(ai)
  if table.contains(choices, alliance) and not attempts[alliance] and allianceAvailable(ai) then return alliance end
  for _, name in ipairs(choices) do
    local code = name:match("^qiao__skill_(.+)$")
    if name ~= "Cancel" and name ~= alliance and not attempts[name] and (policies[code] or Fk.skills[name]) then
      return name
    end
  end
end

function M.borrowChoice(ai, choices, donor)
  if donor then
    -- Prefer spending an unused action with no dedicated viable play left.
    return table.find(choices, function(name)
      return name ~= "Cancel" and not policies[name:match("^qiao__skill_(.+)$")]
    end) or table.find(choices, function(name) return name ~= "Cancel" end)
  end
  local choice = borrowChoice(ai, choices)
  if choice then phaseAttempts(ai)[choice] = true end
  return choice or "Cancel"
end

function M.borrowedRequest(ai, button)
  if button == alliance then return M.alliance(ai) or "" end
  return M.selected(ai, button) or ViewAs.selected(ai, button)
end

function M.generalPair(component)
  if not component or (component.url ~= Draft.choose_url and component.url ~= Draft.redraw_url) then return end
  local prop = component.model and component.model.prop
  local bonuses = prop and prop.extraData and prop.extraData.yingqiBonuses
  if not bonuses then return end
  local best, score
  for _, main in ipairs(prop.generals or {}) do
    for _, deputy in ipairs(prop.generals or {}) do
      local bonus = bonuses[main] and bonuses[main][deputy]
      if bonus and PairHp.jinqiBonus(main, deputy) + PairHp.jinqiBonus(deputy, main) > 0 then
        local hp = PairHp.base_half_hp(main, deputy) + bonus
        if not score or hp > score then best, score = { main, deputy }, hp end
      end
    end
  end
  return best
end

function M.play(ai, name, stage)
  if name == heyi and stage == "last" then
    local canAlliance, _, choices = borrowOptions(ai)
    if canAlliance then table.insert(choices, 1, alliance) end
    if borrowChoice(ai, choices) then
      ai:selectSkill(name, true)
      local reply = Requests.reply(ai)
      if type(reply) == "table" then return reply end
      ai:unSelectAll()
    end
    return
  end
  local code = name:match("^qiao__skill_(.+)$")
  if stages[code] ~= stage then return end
  ai:selectSkill(name, true)
  local reply = M.selected(ai, name)
  if type(reply) == "table" then return reply end
  ai:unSelectAll()
end

return M
