local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Heg = require "packages.hegemony.util"
local Junling = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.junling"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"

local M = {}

local changling = "ziqiao__skill_wei024_1"
local yujue = "ziqiao__skill_han003_1"
local yongsi = "ziqiao__skill_qun021_1"
local buyi = "ziqiao__skill_wu024_1"
local zhuizhu = "ziqiao__skill_jin021_2"
local fuxiao, duwu = "ziqiao__skill_wei086_1", "ziqiao__skill_wu042_2"

local function commandData(ai)
  local current = ai.room.logic:getCurrentEvent()
  local event = current and current:findParent(Heg.GameEvent.Command, true)
  return event and event.data
end

local function supported(name)
  return name == changling or name == yujue or name == yongsi or name == buyi or name == zhuizhu
    or name == fuxiao or name == duwu
end

local function otherGainCost(ai, recipient, amount)
  if not ai:isFriend(recipient) and not ai:isEnemy(recipient) then return 0.6 * amount end
  return -Diplomacy.resourceScore(ai, recipient, amount)
end

local function mayDraw(ai, from)
  if from:isHandAreaSealed() then return false end
  local event = ai.room.logic:getCurrentEvent()
  local turn = event and event:findParent(GameEvent.Turn, true)
  return not turn or (ai.room.current == from and from:canSkip(Player.Draw))
end

function M.transferPrice(ai, source, id)
  return Cost.value(ai, id) + otherGainCost(ai, source, Income.received(ai, source, Cost.gainValue(ai, source, Fk:getCardById(id)), 1))
end

local function transferCost(ai, source)
  local draw = Income.unknown(ai, ai.player)
  if source == ai.player then return -draw end
  local candidates = {}
  if draw > 0 then table.insert(candidates, { cost = draw, gain = Income.unknown(ai, source) }) end
  for _, id in ipairs(ai.player:getCardIds("he")) do
    table.insert(candidates, { cost = Cost.value(ai, id), gain = Cost.gainValue(ai, source, Fk:getCardById(id)) })
  end
  if #candidates < 2 then
    local only = candidates[1]
    return only and only.cost + otherGainCost(ai, source, Income.received(ai, source, only.gain, 1)) - draw or -draw
  end
  local cost = math.huge
  for i = 1, #candidates - 1 do
    local first = candidates[i]
    for j = i + 1, #candidates do
      local second = candidates[j]
      local gain = Income.received(ai, source, first.gain + second.gain, 2)
      cost = math.min(cost, first.cost + second.cost + otherGainCost(ai, source, gain))
    end
  end
  return cost - draw
end

local function defenseLockCost(ai)
  local player = ai.player
  if player:getMark("@@command4_effect-turn") > 0 then return 0 end
  if ai.room.current == player then return 9 end
  local defenses = 0
  for _, id in ipairs(player:getCardIds("h")) do
    local card = Fk:getCardById(id)
    if card.trueName == "slash" or card.trueName == "jink" or card.trueName == "peach"
      or card.trueName == "nullification" or card.trueName == "analeptic" then defenses = defenses + 1 end
  end
  local count = #table.filter(player:getAllSkills(), function(skill)
    return not skill.attached_equip and not skill:hasTag(Skill.Compulsory) and skill:isEffectable(player)
  end)
  local low = player.hp <= 2 and defenses > 0 and (player.hp == 1 and 5 or 2) or 0
  return math.min(3, defenses) + math.min(2, count) + low
end

local function trimCost(ai, area)
  local total, keep, count = 0, 0, 0
  for _, id in ipairs(ai.player:getCardIds(area)) do
    if not ai.player:prohibitDiscard(id) then
      local value = Cost.value(ai, id)
      total, keep, count = total + value, math.max(keep, value), count + 1
    end
  end
  if area == "e" then
    total = total - math.max(0, count - 1) * Income.equipmentLossDraw(ai, ai.player)
  end
  return math.max(0, total - keep)
end

local function executionCost(ai, data)
  local player, from = ai.player, data.from
  if data.command == "command1" then
    local targets = data.command_data and data.command_data.tos
    local target = targets and targets[1]
    if not target or target.dead then return 0 end
    local result = Damage.assess(ai, target, 1, fk.NormalDamage, { source = player })
    return result.unsafe and math.huge or -Damage.positionValue(ai, result)
  elseif data.command == "command2" then
    return transferCost(ai, from)
  elseif data.command == "command3" then
    if player.hp <= 1 then return math.huge end
    local cost = Health.harm(ai, player, 0, 1)
    if Cost.zhaxiangTrade(player) then return cost - 3 * Income.unknown(ai, player) end
    return cost + (player.hp == 2 and 2.5 or 0)
  elseif data.command == "command4" then
    return defenseLockCost(ai)
  elseif data.command == "command5" then
    local locksHealing = player:getMark("@@command5_effect-turn") == 0
    local context = Junling.context(ai.room, data)
    local protected = data.skillName == zhuizhu and ai:isFriend(data.from) and context and context.damage
    if player.hp <= 1 and locksHealing and not protected then return math.huge end
    return (player.faceup and 8 or 0) + (locksHealing and player:isWounded() and 2 or 0)
  elseif data.command == "command6" then
    return 0.65 * (trimCost(ai, "h") + trimCost(ai, "e"))
  end
  return math.huge
end

local function refusalCost(ai, data)
  local name, player = data.skillName, ai.player
  if name == fuxiao then
    local candidates = ai.room:getPresentPlayers()
    local maximum, draw, recipient = 0, 0
    for _, to in ipairs(candidates) do maximum = math.max(maximum, math.min(5, to:getHandcardNum())) end
    for _, to in ipairs(candidates) do
      if Heg.compareKingdomWith(data.from, to) then
        local gain = Income.drawValue(ai, to, math.max(0, maximum - to:getHandcardNum()))
        if gain > draw then draw, recipient = gain, to end
      end
    end
    return recipient and otherGainCost(ai, recipient, draw) or 0
  elseif name == duwu then
    local hit = Damage.assess(ai, player, 1, fk.NormalDamage, { source = data.from })
    if hit.unsafe then return math.huge end
    local changes = { [data.from] = Income.drawValue(ai, data.from, 1) }
    local own = Damage.addPositionChanges(hit, changes, 1)
    return -Diplomacy.actionScore(ai, changes, own)
  elseif name == changling then
    return otherGainCost(ai, data.from, mayDraw(ai, data.from) and Income.drawValue(ai, data.from, 2) or -Income.unknown(ai, data.from))
  elseif name == yujue then
    local penalty = 0
    if Quan.hasHiddenGeneral(player) then
      penalty = player.faceup and 8 or 0
    elseif Quan.canHideGeneralPosition(player, false) or Quan.canHideGeneralPosition(player, true) then
      penalty = 4
    end
    local canAttack = ai.room.current == player and table.find(player:getCardIds("h"), function(id)
      local card = Fk:getCardById(id)
      return card.is_damage_card and table.find(card:getAvailableTargets(player), function(target)
        return ai:isEnemy(target)
      end) ~= nil
    end)
    local reward = canAttack and data.command ~= "command4" and 2 * Income.unknown(ai, player) or 0
    return penalty + reward
  elseif name == yongsi then
    if data.from:isHandAreaSealed() then return 0 end
    local hand, paid, gain = player:getCardIds("h"), 0, 0
    for _, id in ipairs(hand) do
      paid = paid + Cost.value(ai, id)
      gain = gain + Cost.gainValue(ai, data.from, Fk:getCardById(id))
    end
    local replacement = 0.75 * Income.drawValue(ai, player, #hand)
    local received = Income.received(ai, data.from, gain, #hand) - 0.75 * Income.drawValue(ai, data.from, #hand)
    return paid - replacement + otherGainCost(ai, data.from, received)
  end
  local context = Junling.context(ai.room, data)
  if name == buyi then
    local target = context and context.recoveryTarget
    local recovery = Health.recovery(ai, target, 1)
    if recovery == 0 then return 0 end
    return otherGainCost(ai, target, recovery)
  elseif name == zhuizhu then
    local damage = context and context.damage
    if not damage then return end
    if ai:isFriend(data.from) and damage.damage > player.shield then return 25 end
    return Health.harm(ai, player, damage.damage)
  end
end

function M.choice(ai, choices)
  local data = commandData(ai)
  if not data or not supported(data.skillName) or not table.contains(data.tos, ai.player)
    or not table.contains(choices, data.command) or not table.contains(choices, "Cancel") then return end
  local refusal = refusalCost(ai, data)
  if refusal == nil then return end
  return executionCost(ai, data) < refusal and data.command or "Cancel"
end

local function damageTargetScore(ai, actor, target)
  if not actor or target == actor then return end
  local result = Damage.assess(ai, target, 1, fk.NormalDamage, { source = actor })
  return Damage.positionValue(ai, result)
end

function M.damageTargetScore(ai, target)
  local data = commandData(ai)
  if not data or data.from ~= ai.player or not supported(data.skillName) then return end
  return damageTargetScore(ai, data.tos[1], target)
end

local function issueValue(ai, actor, command)
  if command == "command1" then
    local best
    for _, target in ipairs(ai.room:getPresentPlayers()) do
      local value = damageTargetScore(ai, actor, target)
      if value then best = math.max(best or value, value) end
    end
    return best or 0
  elseif command == "command2" then
    local draw = Income.unknown(ai, actor)
    if actor == ai.player then return draw end
    local count = math.min(2, actor:getHandcardNum() + #actor:getCardIds("e") + (draw > 0 and 1 or 0))
    return Income.drawValue(ai, ai.player, count) + otherGainCost(ai, actor, (count - 1) * draw)
  elseif command == "command3" then
    local loss = ai:isFriend(actor) and 10 or (actor.hp <= 2 and 8 or 5)
    return otherGainCost(ai, actor, loss)
  elseif command == "command4" then
    return otherGainCost(ai, actor, ai.room.current == actor and 7 or 2)
  elseif command == "command5" then
    return otherGainCost(ai, actor, actor.faceup and 8 or (actor:isWounded() and 2 or 0))
  elseif command == "command6" then
    local hand = actor:getHandcardNum()
    local gear = math.max(0, #actor:getCardIds("e") - 1)
    local loss = math.max(0, hand - 1) * Removal.handLoss(ai, actor, hand)
      + gear * math.max(0, 3.5 - Income.equipmentLossDraw(ai, actor))
    return otherGainCost(ai, actor, loss)
  end
end

function M.issueChoice(ai, skillName, choices)
  if not supported(skillName) then return end
  -- Native Command:prepare prompts before the event is pushed onto the stack.
  local pending = Junling.pending(ai.room)
  local actors
  if pending and pending.from == ai.player and pending.skillName == skillName then
    actors = { pending.to }
  elseif skillName == duwu then
    actors = table.filter(ai.room:getPresentPlayers(), function(to)
      return not Heg.compareKingdomWith(ai.player, to) and ai.player:inMyAttackRange(to)
    end)
  end
  if not actors or #actors == 0 then return end
  local best, bestScore
  for _, command in ipairs(choices) do
    local score = 0
    for _, actor in ipairs(actors) do score = score + (issueValue(ai, actor, command) or 0) end
    if not bestScore or score > bestScore then best, bestScore = command, score end
  end
  return best
end

function M.keep(ai)
  while not ai:okButtonEnabled() do
    local best, score
    for _, id in ipairs(ai:getEnabledCards()) do
      local value = Cost.value(ai, id)
      if not ai.player:prohibitDiscard(id) and (not best or value > score or (value == score and id < best)) then
        best, score = id, value
      end
    end
    -- The native request still requires a selection from an area containing
    -- only cards that cannot be discarded.
    best = best or ai:getEnabledCards()[1]
    if not best then return false end
    ai:selectCard(best, true)
  end
  return true
end

return M
