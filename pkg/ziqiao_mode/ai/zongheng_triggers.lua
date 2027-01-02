local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Judgment = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.judgment"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local CardRules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local Heg = require "packages.hegemony.util"
local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"

local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local G = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_value"
local M = {}

local function otherPosition(p)
  local owner = Exchange.skillOwner(p, "ziqiao__skill_wei084_1")
  if owner then return Exchange.actualGeneral(p, false) == owner end
end
local shejian, yusui = "ziqiao__skill_qun060_2", "ziqiao__skill_wu089_1"
local wanggui, qiAo, yuyan = "ziqiao__skill_wei084_1", "ziqiao__skill_shu078_1", "ziqiao__skill_shu078_2"
local jizhan = "ziqiao__skill_jin045_1"

local function targetFrom(ai, fields, index)
  local id = tonumber(fields[index])
  return id and ai.room:getPlayerById(id)
end

local function damageValue(ai, to, amount)
  return Damage.enemyBenefit(ai, to, amount, fk.NormalDamage, { source = ai.player }) or 0
end

local function hpValue(ai, target, n)
  if n <= 0 then return 0 end
  local value = Health.harm(ai, target, 0, n)
  return value
end

local function sourceOf(ai, name)
  local frame = Selection.currentCost(ai.player)
  local data = frame and frame.data
  if data and data.from then return data.from, data end
  local event = Requests.context(ai, name)
  return event and event.data.from, event and event.data
end

function M.invoke(ai, name, key, fields)
  local player = ai.player
  if key == "#ziqiao-feidu" then
    local target = targetFrom(ai, fields, 3)
    return ai:isEnemy(target) and target:getMark(Z.responseBan) == 0
      and (target:getHandcardNum() > 0 or #target:getCardIds("e") > 0)
  elseif key == "#ziqiao-wanggui-hide" then
    local deputy = otherPosition(player)
    if deputy == nil or player:prohibitReveal(deputy) then return false end
    local value = G.value(ai, Exchange.actualGeneral(player, deputy), player, deputy)
    -- A hidden card leaves 望归's HP-loss option available next turn.
    return value <= 3 and table.find(ai.room:getOtherPlayers(player), function(to)
      return ai:isEnemy(to) and to.hp <= 2
    end) ~= nil
  elseif name == "ziqiao__skill_han045_1" or name == "ziqiao__skill_wu018_3" then
    return Income.unknown(ai, player) > 0
  elseif name == "ziqiao__skill_shu074_1" or name == wanggui then
    return table.find(ai.room:getPresentPlayers(), function(to)
      return ai:isFriend(to) and Income.unknown(ai, to) > 0
    end) ~= nil
  elseif name == qiAo or name == yusui or name == shejian then
    local to = sourceOf(ai, name)
    if not ai:isEnemy(to) then return false end
    if name == qiAo then
      local _, value = Removal.pick(ai, to, "he", false)
      return value ~= nil and value > Removal.discardLoss(ai, player, 1)
    elseif name == yusui then
      if player.hp <= 1 then return false end
      local loss = hpValue(ai, to, to.hp - player.hp + 1)
      return math.max(loss, Removal.discardLoss(ai, to, to.maxHp)) > hpValue(ai, player, 1)
    end
    local hand, cost = player:getCardIds("h"), 0
    for _, id in ipairs(hand) do cost = cost + Cost.value(ai, id) end
    local _, discard = Removal.pick(ai, to, "he", false)
    local damage = damageValue(ai, to, 1)
    local loss = (discard or 0) * math.min(#hand, #to:getCardIds("he"))
    return math.max(damage, -ai:attitude(to) * loss) > cost
  elseif name == "ziqiao__skill_qun078_2" then
    local from, damage = sourceOf(ai, name)
    local to = damage and damage.to
    if not ai:isFriend(from) or not ai:isEnemy(to) or damage.damage <= 0 then return false end
    local options = { source = from, card = damage.card, alreadyChained = damage.chain }
    local before = Damage.assess(ai, to, damage.damage, damage.damageType, options)
    local after = Damage.assess(ai, to, damage.damage * 2, damage.damageType, options)
    if not Damage.worth(after) then return false end
    local shown = Heg.getGeneralsRevealedNum(to)
    local cost = 0
    if shown > 0 then
      if player.hp <= 1 then return false end
      cost = hpValue(ai, player, 1) + (shown >= 2 and Income.unknown(ai, player) or 0)
    end
    return Damage.value(after) - Damage.value(before) > cost
  end
end

function M.active(ai, key, fields)
  if key == "#ziqiao-honghuan" then
    return Judgment.choose(ai, true) and Requests.reply(ai) or ""
  elseif key == "#ziqiao_xunshou-discard" then
    local to = targetFrom(ai, fields, 3)
    local value = to and damageValue(ai, to, 1)
    return value and value > 0 and Cost.discard(ai, 1, value) and Requests.reply(ai) or ""
  elseif key == "#ziqiao-wanggui" then
    return Requests.targets(ai, function(to) return ai:hostileScore(to, hpValue(ai, to, 1)) end)
  elseif key == "#ziqiao-yuyan" then
    return Requests.targets(ai, function(to)
      if not ai:isEnemy(to) then return end
      local _, loss = Removal.pick(ai, to, "he", false)
      if loss then return ai:hostileScore(to, loss) end
    end)
  elseif key == "#ziqiao-dunmu" then
    local player = ai.player
    if player.phase > Player.Play or player:usedSkillTimes("ziqiao__alliance", Player.HistoryPhase) > 0
      or not table.find(ai.room:getPresentPlayers(), function(to) return ai:isEnemy(to) and not to:isHandAreaSealed() end) then
      return ""
    end
    return Cost.select(ai, 1, Income.unknown(ai, player), function(id)
      local card = Fk:getCardById(id)
      return not CardRules.hasAllianceMark(card) and not CardRules.isHeji(card)
    end) and Requests.reply(ai) or ""
  end
end

function M.revealWanggui(ai, choices)
  local p = ai.player
  local deputy = otherPosition(p)
  if deputy == nil or p:prohibitReveal(deputy) then return "Cancel" end
  local key = deputy and "revealDeputy:::" or "revealMain:::"
  local id = Exchange.actualGeneral(p, deputy)
  local allies = table.find(ai.room:getOtherPlayers(p), function(to) return ai:isFriend(to) end)
  if table.contains(choices, key .. id) and (allies or G.value(ai, id, p, deputy) >= 4) then return key .. id end
  return "Cancel"
end

function M.choice(ai, name, choices, fields)
  local player = ai.player
  if name == "ziqiao__skill_han027_2" then
    local to = targetFrom(ai, fields, 3)
    if not to or not ai:isFriend(to) then return "Cancel" end
    local gain = Income.drawValue(ai, to, 2)
    local deputy = Exchange.actualGeneral(player, true)
    local keep = G.value(ai, deputy, player, true)
    local hp = player.maxHp > 1 and (player.hp < player.maxHp and Health.baseUnit(ai) / player.maxHp
      or Health.selfLoss(ai, 1) + 1) or math.huge
    local remove = table.contains(choices, "ziqiao-qiongjie-deputy") and keep or math.huge
    if Exchange.skillOwner(player, name) == deputy then remove = remove + Health.baseUnit(ai) end
    if gain > remove and remove < hp then return "ziqiao-qiongjie-deputy" end
    if gain > hp and table.contains(choices, "ziqiao-qiongjie-hp") then return "ziqiao-qiongjie-hp" end
    return "Cancel"
  elseif name == yusui and table.contains(choices, "ziqiao-yusui-hp") then
    local to = sourceOf(ai, name)
    if to and table.contains(choices, "ziqiao-yusui-discard")
      and Removal.discardLoss(ai, to, to.maxHp) > hpValue(ai, to, to.hp - player.hp) then return "ziqiao-yusui-discard" end
    return "ziqiao-yusui-hp"
  elseif name == shejian and table.contains(choices, "ziqiao-shejian-discard") then
    local to = sourceOf(ai, name)
    local _, loss
    if to then _, loss = Removal.pick(ai, to, "he", false) end
    if loss and -ai:attitude(to) * loss > damageValue(ai, to, 1) then return "ziqiao-shejian-discard" end
    return "ziqiao-shejian-damage"
  elseif name == yuyan and table.contains(choices, "ziqiao-yuyan-give") then
    local owner = targetFrom(ai, fields, 3)
    if ai:isFriend(owner) then return "ziqiao-yuyan-give" end
    local removal = Removal.maxLoss(ai, player, false) or 0
    local _, gift = Requests.bestCard(player:getCardIds("h"), function(id)
      return -Cost.value(ai, id) - (owner and Cost.gainValue(ai, owner, Fk:getCardById(id)) or 0)
    end)
    if gift and -gift < removal then return "ziqiao-yuyan-give" end
    return "ziqiao-yuyan-discard"
  end
end

function M.chosen(ai, key, _, target, areas)
  if key == "#ziqiao_ziqiao-first-discard" or key == "#ziqiao_yuyan-discard" or key == "#ziqiao_shejian-discard" then
    return Removal.choose(ai, target, areas, false)
  end
end

function M.lureValue(ai, target, excluded)
  if not ai:isFriend(target) or target == ai.player then return end
  for _, id in ipairs(ai.player:getHandlyIds()) do
    local card = Fk:getCardById(id)
    if id ~= excluded and (card.trueName == "archery_attack" or card.trueName == "savage_assault")
      and not ai.player:prohibitUse(card) then
      local targets = card:getAvailableTargets(ai.player)
      if table.contains(targets, target) then
        local before = Damage.group(ai, card, targets)
        local after = Damage.group(ai, card, table.filter(targets, function(to) return to ~= target end))
        if Damage.worth(after) and not Damage.worth(before) then return after.balance - before.balance end
      end
    end
  end
end

function M.play(ai, name, button)
  if name ~= jizhan then return end
  ai:selectSkill(button or name, true)
  ai.handler:updateInteraction("ziqiao__lure_tiger")
  local id, price = Cost.cheapest(ai, nil, "lure_tiger")
  if id then
    ai:selectCard(id, true)
    local reply = Requests.targets(ai, function(to)
      local value = M.lureValue(ai, to, id)
      if value and value > price then return value end
    end)
    if reply ~= "" then return reply end
    ai:selectCard(id, false)
  end
  ai.handler:updateInteraction("ziqiao__archery_attack")
  local materials = ai:getEnabledCards()
  table.sort(materials, function(a, b)
    local av, bv = Cost.value(ai, a, "archery_attack"), Cost.value(ai, b, "archery_attack")
    return av == bv and a < b or av < bv
  end)
  for _, material in ipairs(materials) do
    ai:selectCard(material, true)
    local card = ai.handler:getUsingCard()
    if card then
      local targets = card:getAvailableTargets(ai.player)
      local payoff = 0
      for _, to in ipairs(targets) do
        local amount = Damage.cardAmount(card, nil, ai.player)
        local result = Damage.assess(ai, to, amount, fk.NormalDamage, {
          card = card, source = ai.player, ignoreTargetArmor = true,
        })
        payoff = payoff + Personality.expectedValue(ai, 0.85 ^ to:getHandcardNum() * Damage.value(result))
      end
      if payoff > Cost.value(ai, material, "archery_attack") then
        local reply = Requests.reply(ai)
        if reply ~= "" then return reply end
      end
    end
    ai:selectCard(material, false)
  end
  ai:unSelectAll()
end

return M
