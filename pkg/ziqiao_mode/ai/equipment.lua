local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Reactions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_reactions"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local SlashDefense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local ViewAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.view_as"
local Zouyu = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.skills.zouyu_fan"

local M = {}

local function fanRisk(ai)
  local current = ai.room.current
  local harm = Health.harm(ai, ai.player, 0, 1)
  local exposed = current and current.phase <= Player.Play and current:getHandcardNum() > 0
    and not ai:isFriend(current)
  return (harm + 3) * (exposed and 0.35 or 0.15)
end

-- 防具在真正的打出请求中另行询问，预览选牌时尚无对应的【闪】。
function M.armourJinkResponseCost(ai)
  local player = ai.player
  if Cost.effectable(player, "ziqiao__eight_diagram_skill")
    and not player:prohibitResponse(Fk:cloneCard("ziqiao__jink")) then return 0 end
  if Zouyu.isAvailable(player) and not player:prohibitResponse(Fk:cloneCard("jink")) then
    return fanRisk(ai)
  end
end

function M.fanInvoke(ai, frame)
  if not frame then return false end
  local name = Zouyu.requestedName(frame.data)
  if not name then return false end
  local use = frame.event.class == fk.AskForCardUse
  local command = use and "AskForUseCard" or "AskForResponseCard"
  local reply = ViewAs.previewAnswer(ai, name, command, frame.data)
  local risk = fanRisk(ai)
  local cost = Reactions.responseCost(ai, reply, name)
  if cost and cost <= math.max(3.5, risk) then return false end
  if use and name == "slash" then
    local card = Fk:cloneCard("ziqiao__slash", nil, nil, Zouyu.name)
    return table.find(Zouyu.slashTargets(ai.player, frame.data, card), function(target)
      return (Cards.attackValue(ai, card, target) or 0) > risk
    end) ~= nil
  end
  local effect = Damage.effect(ai, ai.player)
  if not effect then return true end
  local incoming = effect.card.trueName
  if (name == "jink" and (incoming == "slash" or incoming == "archery_attack"))
    or (name == "slash" and (incoming == "savage_assault" or incoming == "duel")) then
    local accept, outcome = Damage.acceptIncoming(ai, effect, risk)
    return not accept and (outcome.unsafe or outcome.propagates or -Damage.value(outcome) > risk)
  end
  return not reply
end

function M.target(ai, key, target)
  if key == "#ziqiao__zouyu-target" then
    local slash = Fk:cloneCard("ziqiao__slash", nil, nil, Zouyu.name)
    local value = Cards.attackValue(ai, slash, target)
    if value and value > fanRisk(ai) then return value end
  elseif key == "#wooden_ox-move" then
    local owner = ai.player
    if not ai:isFriend(target) or target:isHandAreaSealed()
      or not target:hasEmptyEquipSlot(Card.SubtypeTreasure) then return end
    local cargo = owner:getPile("$sa_carriage")
    local gift, keep = 0, 0
    for _, id in ipairs(cargo) do
      local card = Fk:getCardById(id)
      gift = gift + Cost.gainValue(ai, target, card)
      keep = keep + Cost.value(ai, id)
      if (card.trueName == "jink" or card.trueName == "peach") and owner.hp <= 2 then return end
    end
    local need = math.min(3, owner:getHandcardNum() - target:getHandcardNum()) + (target.hp <= 2 and 1 or 0)
    if gift + need > keep + 2 then return gift + need - keep end
  elseif key == "#jade_seal-ask" then
    local hidden = (target.general == "anjiang" and 1 or 0) + (target.deputyGeneral == "anjiang" and 1 or 0)
    local relation = ai:isEnemy(target) and 4 or (ai:isFriend(target) and -4 or 3)
    return relation + math.min(target:getHandcardNum(), 5) * 0.5 + hidden
      + (ai.player:inMyAttackRange(target) and 1 or 0)
  end
end

function M.isTargetPrompt(key)
  return key == "#ziqiao__zouyu-target" or key == "#wooden_ox-move" or key == "#jade_seal-ask"
end

function M.give(ai, target)
  if not ai:isFriend(target) or target:isHandAreaSealed() then return "" end
  local id = Requests.bestCard(ai:getEnabledCards(), function(cardId)
    local card = Fk:getCardById(cardId)
    local cost = Cost.value(ai, cardId)
    local gain = Cost.gainValue(ai, target, card)
    if gain > 0 and target.hp <= 2 and (card.trueName == "jink" or card.trueName == "peach") then
      gain = gain + 2
    end
    if ai.player.hp <= 2 and (card.trueName == "jink" or card.trueName == "peach") then return end
    if cost <= 4 and gain > cost then return gain - cost end
  end)
  if not id then return "" end
  ai:selectCard(id, true)
  return Requests.reply(ai)
end

function M.doubleSwords(ai, source)
  if ai:isFriend(source) then return "" end
  local budget = source and Income.unknown(ai, source) or 0
  if budget > 0 and Cost.discard(ai, 1, budget - 0.01) then return Requests.reply(ai) end
  return ""
end

function M.chixiao(ai)
  local frame = Requests.context(ai, "ziqiao__chixiao_sword_skill")
  local aim = frame and frame.data
  local player = ai.player
  if not aim or aim.to ~= player or aim:isUnoffsetable(player) or aim:isDisresponsive(player)
    or aim:isNullified() or aim:getResponseTimes(player) > 1 then return "" end
  local source, slash = aim.from, aim.card
  if SlashDefense.armorBlocks(source, slash, player, aim.use) then return "" end
  local amount = Damage.cardAmount(slash, aim.use, source) + Damage.targetBonus(ai.room, aim.use, player)
  local outcome = Damage.assess(ai, player, amount, Damage.cardNature(slash, aim.use), {
    source = source, card = slash, ignoreTargetArmor = SlashDefense.ignoresArmor(source, slash, aim.use),
  })
  if outcome.direct == 0 then return "" end
  local armor = SlashDefense.jinkArmor(source, slash, player, aim.use)
  local id = Requests.bestCard(ai:getEnabledCards(), function(cardId)
    local reply = ViewAs.previewAnswer(ai, "jink", "AskForUseCard", { pattern = "jink" }, cardId)
    local response = Reactions.responseCost(ai, reply, "jink") or (armor == "eight_diagram" and 3 or armor and fanRisk(ai))
    if not response then return end
    local card = Fk:getCardById(cardId)
    local cost = Cost.value(ai, cardId) + response
    if not ai:isFriend(source) then cost = cost + Cost.gainValue(ai, source, card) * 0.5 end
    local benefit = -Damage.value(outcome) * (not reply and armor == "eight_diagram" and 0.5 or 1)
    if benefit > cost then return benefit - cost end
  end)
  if not id then return "" end
  ai:selectCard(id, true)
  return Requests.reply(ai)
end

return M
