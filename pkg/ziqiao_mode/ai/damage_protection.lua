local Effects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local MarkerCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local WuProtection = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local HanLord = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
local SunChen = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"

local M = {}
M.mingShi = "ziqiao__skill_han035_1"
M.yuanYu = "ziqiao__skill_qun058_1"
M.miZhong = "ziqiao__skill_wu032_1"
M.zhuanPeng = HanLord.ZHUANPENG

function M.visible(ai, player, name)
  return player and (player == ai.player or player:hasShownSkill(name)) and Effects.effectable(player, name)
end

function M.hidden(player)
  return player and (player.general == "anjiang" or player.deputyGeneral == "anjiang")
end

function M.youyouCancels(ai, target, card)
  return card.type == Card.TypeTrick and ai.room.current ~= target
    and target:getMark("ziqiao_youyou_targets-turn") == 1
    and M.visible(ai, target, "ziqiao__skill_jinqun080_1")
end

function M.cardImmune(ai, target, card)
  return M.youyouCancels(ai, target, card)
    or (target:getMark(SP.QIANYA_MARK) > 0 and (card.trueName == "slash" or card.type == Card.TypeTrick))
end

function M.sourceBlocked(ai, source)
  if not source then return false end
  if source:getMark("@@ziqiao__skill_han008_1_no_damage-turn") > 0 then return true end
  local record = ai.room:getTag("ziqiao_han019_1_prevent")
  if record and record.player == source.id then
    local current = ai.room.logic:getCurrentEvent()
    local turn = current and current:findParent(GameEvent.Turn, true)
    return record.turn == (turn and turn.id or 0)
  end
  return false
end

function M.yinbing(ai, target)
  local mem = ai.mem
  if mem and mem.spYinbing then return mem.spYinbing[target.id] or 0 end
  local counts = {}
  for _, owner in ipairs(ai.room:getPresentPlayers()) do
    -- The protected target was indicated publicly. Use only each pile's
    -- assignment and count.
    for _, id in ipairs(owner:getPile("ziqiao_sp_ze")) do
      local instance = MarkerCards.sourceOf(ai.room, id)
      local protected = instance and instance.protectedPlayer
      if protected then counts[protected] = (counts[protected] or 0) + 1 end
    end
  end
  if mem then mem.spYinbing = counts end
  return counts[target.id] or 0
end

local function xiongnue(ai, holder, other)
  return other and holder ~= other and M.visible(ai, holder, "ziqiao__skill_am_wu122_2")
    and table.contains(holder:getTableMark(SunChen.factions), other.kingdom)
end

function M.reduction(ai, target, source, attempts, options)
  local count = not options.skipWard and WuProtection.pending(target) > attempts and 1 or 0
  count = count + target:getMark("ziqiao_dujie-turn")
  local hand = target:getHandcardNum()
  if hand == target.hp and M.visible(ai, target, M.miZhong) then count = count + 1 end
  if source then
    if (not options.card or options.card.trueName ~= "slash") and xiongnue(ai, target, source) then
      count = count + 1
    end
    if M.hidden(source) and not options.revealedSource and M.visible(ai, target, M.mingShi) then count = count + 1 end
    if M.visible(ai, target, M.yuanYu) and not options.inAttackRange and not source:inMyAttackRange(target) then
      count = count + 1
    end
  end
  return count
end

function M.tianxiangChance(ai, target, source)
  local name = "ziqiao__skill_wu011_1"
  if not M.visible(ai, target, name) or target:isNude() or not ai:isEnemy(target) then return 0 end
  local skill = Fk.skills[name]:getSkeleton()
  if #skill.availableOptions(target, { from = source }) == 0 then return 0 end
  local hongyan = M.visible(ai, target, "ziqiao__skill_wu011_2")
  local unknown = 0
  for _, id in ipairs(target:getCardIds("he")) do
    if ai.room:getCardArea(id) == Card.PlayerEquip or ai.player:cardVisible(id, nil, true) then
      local material = Fk:getCardById(id)
      if (material.suit == Card.Heart or hongyan and material.suit == Card.Spade)
        and not target:prohibitDiscard(id) then return 0.85 end
    else
      unknown = unknown + 1
    end
  end
  return 0.85 * (1 - (hongyan and 0.5 or 0.75) ^ unknown)
end

function M.optionalReduction(ai, target, source, using)
  if not source or source == target or not ai:isEnemy(target) then return 0 end
  local probability = 0
  if source.hp >= target.hp and M.visible(ai, target, "ziqiao__skill_han024_1") then
    local redEquip = table.find(target:getCardIds("e"), function(id)
      return Fk:getCardById(id).color == Card.Red and not target:prohibitDiscard(id)
    end)
    probability = redEquip and 0.78 or 0.78 * (1 - 0.5 ^ target:getHandcardNum())
  end
  local ownHand = source:getHandcardNum()
  if using then
    for _, id in ipairs(Card:getIdList(using)) do
      if ai.room:getCardArea(id) == Card.PlayerHand and ai.room:getCardOwner(id) == source then ownHand = ownHand - 1 end
    end
  end
  if ownHand > 0 and not target:isKongcheng() and M.visible(ai, target, "ziqiao__skill_jin018_1")
    and target:usedSkillTimes("ziqiao__skill_jin018_1", Player.HistoryTurn) == 0 then
    probability = 1 - (1 - probability) * 0.55
  end
  return probability
end

function M.addition(ai, target, source, nature, options)
  local amount = 0
  if nature == fk.FireDamage then
    amount = (source and source:getMark(SP.XINGHUO_MARK) or 0) + target:getMark(SP.XIONGLING_MARK)
  end
  local lingren = options.use and options.use.extra_data and options.use.extra_data.ziqiao_sp_lingren_plus
  if options.card and options.card.trueName == "slash" then
    if xiongnue(ai, source, target) then amount = amount + 1 end
    if xiongnue(ai, target, source) then amount = amount + 1 end
  end
  amount = amount + (lingren and lingren[target.id] or 0)
  local mark = "ziqiao__skill_wei068_1"
  if (M.visible(ai, source, mark) or M.visible(ai, target, mark))
    and table.every(ai.room:getPresentPlayers(), function(p) return p.kingdom ~= "unknown" end)
    and ((source and SP.isGujun(ai.room, source)) or SP.isGujun(ai.room, target)) then
    if M.visible(ai, source, mark) then amount = amount + 1 end
    if source ~= target and M.visible(ai, target, mark) then amount = amount + 1 end
  end
  return amount
end

function M.zhuanpeng(ai, source, target, card, use)
  if not card.is_damage_card or not M.visible(ai, target, M.zhuanPeng) or not source then return end
  if use and use.tos and (#use.tos > 1 or (use.tos[1] and use.tos[1] ~= target)) then return end
  if HanLord.hasUsedFactionTrick(target, source.kingdom) then return "give" end
  if not target:isNude() then return "cancel" end
end

local function attackPressure(ai, target)
  local memory = ai.mem
  if memory and memory.handProtectionPressure and memory.handProtectionPressure[target] then
    return memory.handProtectionPressure[target]
  end
  local price = Health.damage(ai, 0.34)
  local source = ai.player
  if source ~= target and ai.room.current == source and source.phase == Player.Play and ai:isEnemy(target) then
    local attack = table.find(source:getHandlyIds(), function(id)
      local card = Fk:getCardById(id)
      return card.is_damage_card and not M.cardImmune(ai, target, card) and source:canUseTo(card, target)
    end)
    if attack then
      local survival = math.min(1, 0.9 ^ math.max(0, target:getHandcardNum() - 1))
      price = math.max(price, Health.harm(ai, target, 1, 0) * 0.82 * survival)
    end
  end
  if memory then
    memory.handProtectionPressure = memory.handProtectionPressure or {}
    memory.handProtectionPressure[target] = price
  end
  return price
end

local function publicPayment(target, equips, accepted)
  return table.find(equips, function(id)
    return not target:prohibitDiscard(id) and accepted(Fk:getCardById(id))
  end) ~= nil
end

local function handProtection(ai, target, hand, equips)
  local value = 0
  if hand > target.hp and M.visible(ai, target, "ziqiao__skill_wu081_1") then
    value = value + 1
  end
  if M.visible(ai, target, M.miZhong) then
    local gap = math.abs(hand - target.hp)
    -- Even outside the exact guard condition, the next draw or loss may
    -- turn it back on. Score this lower than protection available now.
    value = value + (gap == 0 and 1 or 0.32 / (gap * gap))
  end
  if M.visible(ai, target, M.zhuanPeng) then
    local resources = hand + #equips
    if not HanLord.hasUsedFactionTrick(target, ai.player.kingdom) and resources > 0 then
      value = value + 0.75 + 0.1 * (1 - 0.5 ^ (resources - 1))
    end
  end
  if M.visible(ai, target, "ziqiao__skill_wu011_1")
    and #Fk.skills["ziqiao__skill_wu011_1"]:getSkeleton().availableOptions(target, { from = ai.player }) > 0 then
    local hongyan = M.visible(ai, target, "ziqiao__skill_wu011_2")
    local certain = publicPayment(target, equips, function(card)
      return card.suit == Card.Heart or hongyan and card.suit == Card.Spade
    end)
    value = value + 0.7 * (certain and 1 or 1 - (hongyan and 0.5 or 0.75) ^ hand)
  end
  if ai.player.hp >= target.hp and M.visible(ai, target, "ziqiao__skill_han024_1") then
    local certain = publicPayment(target, equips, function(card) return card.color == Card.Red end)
    value = value + 0.62 * (certain and 1 or 1 - 0.5 ^ hand)
  end
  if hand > 0 then
    local huru = "ziqiao__skill_jin018_1"
    if not ai.player:isKongcheng() and M.visible(ai, target, huru)
      and target:usedSkillTimes(huru, Player.HistoryTurn) == 0 then value = value + 0.4 end
  end
  return value
end

-- Marginal value to the recipient of a change in their public resources.
-- Draw, gift and removal all use the same before/after comparison.
function M.handChange(ai, target, delta, before)
  before = before or target:getHandcardNum()
  local after = math.max(0, before + delta)
  if before == after then return 0 end
  local equips = target:getCardIds("e")
  local value = handProtection(ai, target, after, equips) - handProtection(ai, target, before, equips)
  if value ~= 0 then return value * attackPressure(ai, target) end
  return 0
end

function M.equipmentLoss(ai, target, id)
  local equips = target:getCardIds("e")
  if not table.contains(equips, id) then return 0 end
  local after = table.filter(equips, function(candidate) return candidate ~= id end)
  local hand = target:getHandcardNum()
  local value = handProtection(ai, target, hand, equips) - handProtection(ai, target, hand, after)
  if value ~= 0 then return value * attackPressure(ai, target) end
  return 0
end

return M
