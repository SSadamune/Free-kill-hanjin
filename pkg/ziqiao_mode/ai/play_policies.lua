local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Request = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Minsi = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.minsi"
local Heg = require "packages.hegemony.util"
local KingdomSize = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.kingdom_size"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Opportunity = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_opportunity"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local AttackSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.attack_skills"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Slash = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_supply"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"

local M = {}
local play = {}

local function spareWeapon(ai, id)
  return ai.room:getCardArea(id) == Card.PlayerHand and Fk:getCardById(id).sub_type == Card.SubtypeWeapon
    and not ai.player:prohibitDiscard(id) and Cost.value(ai, id) <= 2
end

function play.ziqiao__sihai_liuqian_skill(ai)
  if ai.player:isHandAreaSealed() then return end
  local treasure = Fk:cloneCard("ziqiao__sihai_liuqian")
  return Request.targets(ai, function(target)
    if not Diplomacy.canAttack(ai, target) then return end
    local _, _, outcome = Removal.lootPair(ai, target, "he")
    if not outcome then return end
    -- The target gains the treasure while the actor loses it; keep those
    -- opposite-side changes out of the target's card loss.
    local enemyLoss = outcome.loss - Cost.gainValue(ai, target, treasure)
    local ownGain = outcome.gain - Cost.gainValue(ai, ai.player, treasure)
    return ai:hostileScore(target, enemyLoss + ownGain)
  end)
end

function play.ziqiao__wooden_ox_skill(ai)
  local player = ai.player
  local overflow = player:getHandcardNum() > player:getMaxCards()
    and not table.find(player:getCardIds("j"), function(id) return Fk:getCardById(id).trueName == "supply_shortage" end)
  local id, cost = Cost.cheapest(ai)
  if id and (overflow or (player:getHandcardNum() >= 2 and cost <= 2)) then
    ai:selectCard(id, true)
    local reply = Request.reply(ai)
    if reply ~= "" then return reply end
  end
end

function M.minsi(ai)
  local drawPerMaterial = 2 * Income.unknown(ai, ai.player)
  local points = { [0] = { benefit = 0, cards = {} } }
  local enabled = ai:getEnabledCards()
  table.sort(enabled)
  for _, id in ipairs(enabled) do
    local value, point = Cost.replacementValue(ai, id), Minsi.pointOf(id)
    if point > 0 and point <= Minsi.TARGET then
      for sum = Minsi.TARGET, point, -1 do
        local previous = points[sum - point]
        if previous then
          local benefit = previous.benefit + drawPerMaterial - value
          if not points[sum] or benefit > points[sum].benefit then
            local cards = table.simpleClone(previous.cards)
            table.insert(cards, id)
            points[sum] = { benefit = benefit, cards = cards }
          end
        end
      end
    end
  end
  local best = points[Minsi.TARGET]
  if not best or best.benefit <= 0 then return "" end
  for _, id in ipairs(best.cards) do
    if not table.contains(ai:getEnabledCards(), id) then return "" end
    ai:selectCard(id, true)
  end
  return Request.reply(ai)
end

play.ziqiao__skill_han007_1 = M.minsi

function play.ziqiao__skill_wu004_1(ai)
  -- Losing HP is worthwhile here because the real HpLost event also triggers
  -- Zhaxiang. Recheck the skill on this player, even for granted copies.
  if Cost.zhaxiangTrade(ai.player) and 3 * Income.unknown(ai, ai.player) > Health.harm(ai, ai.player, 0, 1) then
    return Request.reply(ai)
  end
end

function play.ziqiao__skill_wei012_1(ai, stage, plan)
  local player = ai.player
  local weapon = table.find(player:getCardIds("h"), function(id) return spareWeapon(ai, id) end)
  local combo = Cost.zhaxiangTrade(player)
  if not weapon and player.hp < 3 then return end
  ai.handler:updateInteraction((weapon and not combo) and "#ziqiao__skill_wei012_1-discard" or "#ziqiao__skill_wei012_1-hp")
  local cost = weapon and not combo and Cost.value(ai, weapon)
    or Health.selfLoss(ai, 1) - (combo and 3 * Income.unknown(ai, player) or 0)
  return Request.targets(ai, function(target)
    if plan then return plan.strike(target, cost, weapon and not combo and weapon) end
    local value = Damage.enemyValue(ai, target, 1, fk.NormalDamage, { source = player })
    if value and value > cost then return value - cost end
  end)
end

local function attackPindian(ai, name)
  local cards = ai.player:getCardIds("h")
  return Request.targets(ai, function(target)
    local _, value = AttackSkills.pindianCard(ai, name, target, cards)
    if value and value > 0 then return ai:hostileScore(target, value) end
  end)
end

function play.ziqiao__skill_wei013_1(ai) return attackPindian(ai, AttackSkills.driveTiger) end
function play.ziqiao__skill_han013_1(ai) return attackPindian(ai, AttackSkills.fenyue) end

function play.ziqiao__skill_qun013_2(ai)
  local player = ai.player
  local gain, hidden = 0, 0
  for _, target in ipairs(ai.room:getPresentPlayers()) do
    if ai:isFriend(target) then
      gain = gain + 3 * Income.unknown(ai, target)
    elseif target.kingdom == "unknown" then
      hidden = hidden + 1
    end
  end
  local heal = KingdomSize.isLeastPopulous(ai.room, player) and Health.recovery(ai, player, 1) or 0
  gain = gain + heal
  local windows = {}
  if hidden > 0 and not (player.hp <= 1 and heal > 0) then
    local additional = 3 * Income.unknown(ai, player)
    windows[1] = {
      value = gain + additional,
      chance = Opportunity.nextTurnChance(ai, 1 - 0.75 ^ hidden),
    }
  end
  if Opportunity.worth(ai, gain, windows) then return Request.reply(ai) end
end

function play.ziqiao__skill_jin013_2(ai)
  local previous
  for _, id in ipairs(ai.player:getTableMark("ziqiao_jin013_2_targets")) do
    local old = ai.room:getPlayerById(id)
    if ai:isEnemy(old) and old.chained then
      previous = old
      break
    end
  end
  local oldScore = previous and ai:hostileScore(previous, previous:getHandcardNum())
  return Request.targets(ai, function(target)
    local score = ai:hostileScore(target, target:getHandcardNum())
    if score and (not oldScore or score > oldScore) then
      return score
    end
  end)
end

function play.ziqiao__skill_qun018_1(ai)
  if Cost.select(ai, 1, 2) then
    return Request.targets(ai, function(target)
      if not target:isNude() then return ai:hostileScore(target, 20 - target.hp) end
    end)
  end
end

local function tryCardAndTarget(ai, qualifies, score)
  local enabled = ai:getEnabledCards()
  table.sort(enabled)
  for _, id in ipairs(enabled) do
    if qualifies(id) then
      ai:selectCard(id, true)
      local reply = Request.targets(ai, score)
      if reply ~= "" then return reply end
      ai:unSelectAllTargets()
      ai:selectCard(id, false)
    end
  end
end

function M.huyuan(ai)
  return tryCardAndTarget(ai, function(id)
    return ai.room:getCardArea(id) == Card.PlayerHand and Fk:getCardById(id).type == Card.TypeEquip
  end, function(target)
    if ai:isFriend(target) then return 20 - target.hp end
  end) or ""
end

function play.ziqiao__skill_wu015a_1(ai)
  local player = ai.player
  return tryCardAndTarget(ai, function(id)
    if ai.room:getCardArea(id) == Card.PlayerHand then return true end
    local card = Fk:getCardById(id)
    -- Preserve our slot coverage while letting Xiaoji pay back the move.
    return Cost.effectable(player, "ziqiao__skill_wu008_2")
      and card.sub_type == Card.SubtypeWeapon and #player:getEquipments(Card.SubtypeWeapon) > 1
  end, function(target)
    if ai:isFriend(target) then return 20 - target.hp end
  end)
end

function play.ziqiao__skill_wu008_1(ai)
  local player = ai.player
  local function benefit(target)
    if ai:isFriend(target) and target.hp ~= player.hp then
      local lower = player.hp < target.hp and player or target
      local value = Health.recovery(ai, lower, 1)
      if value > 0 then return value + 0.25 * math.max(0, 5 - lower.hp) end
    end
  end
  ai.handler:updateInteraction("#ziqiao__skill_wu008_1-place")
  local reply = tryCardAndTarget(ai, function(id) return ai.room:getCardArea(id) == Card.PlayerHand end, benefit)
  if reply then return reply end
  ai.handler:updateInteraction("#ziqiao__skill_wu008_1-discard")
  if Cost.discard(ai, 1, 2) then return Request.targets(ai, benefit) end
end

function play.ziqiao__skill_qun001_2(ai)
  if not Cost.discard(ai, 1, 2.5) then return end
  return Request.targets(ai, function(target)
    local _, payoff = Removal.pick(ai, target, "he", false, true)
    if payoff and payoff >= 3 then return ai:hostileScore(target, payoff) end
  end, 3)
end

function play.ziqiao__skill_wu006_1(ai, stage)
  local removes = stage == "disrupt"
  ai.handler:updateInteraction(removes and "ziqiao__skill_wu006_1-discard" or "ziqiao__skill_wu006_1-use")
  local id, cost = Cost.cheapest(ai)
  if not id or cost > (removes and 7 or 3) then return end
  ai:selectCard(id, true)
  return Request.targets(ai, function(target)
    if removes then
      local _, payoff = Removal.pick(ai, target, "j", false)
      if payoff and payoff + 2 > cost then return payoff end
    else
      return ai:hostileScore(target, target:getHandcardNum())
    end
  end)
end

function play.ziqiao__skill_qun007_2(ai)
  local outcome = Damage.luanwu(ai)
  if Damage.worth(outcome) and (outcome.enemyDying > 0 or outcome.enemies >= outcome.friends + outcome.unknown + 2) then
    return Request.reply(ai)
  end
end

function play.ziqiao__retinue_skill_qingzhou_jingrui(ai)
  return Request.targets(ai, function(target)
    local value = Damage.attackPayoff(ai, target, 1, fk.NormalDamage, { source = ai.player })
    if not value then return end
    if not target:isKongcheng() then value = math.min(value, Removal.handLoss(ai, target)) end
    return ai:hostileScore(target, value)
  end)
end

function play.ziqiao__skill_shu001_1(ai)
  local player = ai.player
  if player:getMark("ziqiao__skill_shu001_1-given-phase") >= 2 then return end
  local peach, slash = Fk:cloneCard("ziqiao__peach"), Fk:cloneCard("ziqiao__slash")
  local heal = player:canUseTo(peach, player) and Health.recovery(ai, player, 1) or 0
  if heal == 0 and not table.find(slash:getAvailableTargets(player, { bypass_times = true }), function(target)
    return Cards.safeDamage(ai, slash, target)
  end) then return end
  if not Cost.select(ai, 2, math.max(heal, Health.damage(ai, 2 / 3))) then return end
  return Request.targets(ai, function(target)
    if ai:isFriend(target) and not target:isHandAreaSealed() then return 4 / (1 + target:getHandcardNum()) end
  end)
end

function play.ziqiao__skill_shu012_1(ai)
  return Request.targets(ai, function(target)
    if not target:isKongcheng() or #target:getHandlyIds(false) > 0
      or Cost.effectable(target, "ziqiao__skill_shu002_1") or Cost.effectable(target, "ziqiao__skill_jin006_3") then return end
    local _, value = Removal.pick(ai, target, "e", false)
    if value and value >= 4 then return ai:hostileScore(target, value) end
  end, 2)
end

function play.ziqiao__skill_qun003_1(ai, stage, plan)
  if plan then
    if not Cost.select(ai, 1, 3, plan.material) then return end
  elseif not Cost.discard(ai, 1, 3) then return end
  local remaining = table.simpleClone(ai:getEnabledTargets())
  while #remaining > 0 do
    local target = Cards.bestCandidate(ai, remaining, function(other)
      if plan and not plan.victims[other] then return end
      return ai:hostileScore(other, 8 - other.hp)
    end)
    if not target then return end
    ai:selectTarget(target, true)
    local user = Cards.bestTarget(ai, function(other)
      if plan and not plan.duel(target, other) then return end
      return ai:hostileScore(other, 4 / (1 + other:getHandcardNum()))
    end)
    if user then
      ai:selectTarget(user, true)
      local reply = Request.reply(ai)
      if reply ~= "" then return reply end
      ai:selectTarget(user, false)
    end
    ai:selectTarget(target, false)
    table.removeOne(remaining, target)
  end
end

function play.ziqiao__skill_jin006_1(ai)
  return Request.targets(ai, function(target)
    if ai:isFriend(target) then
      local draw = Income.unknown(ai, target)
      if draw > 0 then return draw * 3 + math.min(0.4, target:getHandcardNum() * 0.1) end
    end
  end)
end

function play.ziqiao__skill_jin016_2(ai)
  return Request.targets(ai, function(target)
    if not ai:isFriend(target) or target:isKongcheng() then return end
    if target ~= ai.player then return target:getHandcardNum() end
    if table.find(target:getCardIds("h"), function(id)
      local card = Fk:getCardById(id)
      return card.trueName == "slash" and table.find(card:getAvailableTargets(target, { bypass_times = true }), function(to)
        return Cards.safeDamage(ai, card, to)
      end) ~= nil
    end) then return 1 end
  end, 3)
end

function play.ziqiao__skill_shu010_1_recast(ai)
  if Cost.select(ai, 1, 2, nil, "iron_chain", Cost.replacementValue) then return Request.reply(ai) end
end

function play.ziqiao__skill_jin011_1(ai)
  if not Cost.discard(ai, 1, 2) then return end
  return Request.targets(ai, function(target)
    if not Diplomacy.canAttack(ai, target) then return end
    -- The target chooses hand (the actor obtains it) or equipment (pure
    -- discard). Compare the two branches with only the hand branch carrying
    -- the actor's own gain.
    local hand = Removal.optionScore(ai, target, "h", true)
    local equip = Removal.optionScore(ai, target, "e", false)
    local value = hand and equip and math.min(hand, equip) or hand or equip
    if value and value > 0 then return value end
  end)
end

function play.ziqiao__skill_em_qun010_3(ai)
  if not ai.player:hasEmptyEquipSlot(Card.SubtypeArmor) then return end
  local peace = table.find(ai.room.discard_pile, function(id) return Fk:getCardById(id).name == "ziqiao__peace_spell" end)
  local change = 0
  if not peace then
    local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
    for _, owner in ipairs(ai.room:getPresentPlayers()) do
      peace = table.find(owner:getCardIds("ej"), function(id) return Fk:getCardById(id).name == "ziqiao__peace_spell" end)
      if peace then
        change = Board.moveScore(ai, owner, nil, peace) or 0
        if ai.room:getCardArea(peace) == Card.PlayerEquip then
          if not Diplomacy.canAttack(ai, owner) then return end
          local refund = Income.drawValue(ai, owner, 2) - (owner.hp > 1 and Health.damage(ai, 1) or 0)
          change = change + Diplomacy.resourceScore(ai, owner, refund)
        end
        break
      end
    end
  end
  if not peace or ai.player:isHandAreaSealed() then return end
  local budget = Cost.gainValue(ai, ai.player, Fk:getCardById(peace)) + change
  if table.find(ai.player:getCardIds("he"), function(id)
    return id ~= peace and Fk:getCardById(id).color == Card.Red and not ai.player:prohibitDiscard(id)
      and Cost.value(ai, id) < budget
  end) then return Request.reply(ai) end
end

function play.ziqiao__skill_qun021_1(ai)
  return Request.targets(ai, function(target)
    if not ai.player:isHandAreaSealed() and target:getHandcardNum() > 0 then
      return ai:hostileScore(target, math.min(4, target:getHandcardNum()))
    end
  end)
end

function M.alliance(ai, cooperation)
  local name = "ziqiao__alliance"
  if not ai.player:isFakeSkill(name) and not ai.player:hasSkill(name) then return end
  local handler = ai.handler
  if not handler:skillButtonValidity(name) then return end

  -- The mode grants the public rule action as a fake skill. The upstream AI
  -- dashboard omits fake buttons, but its native handler can select it directly.
  handler:selectSkill(name, { selected = true })
  local material, cost = Cost.cheapest(ai, function(id) return ai.room:getCardArea(id) == Card.PlayerHand end,
    nil, Cost.replacementValue)
  if material then
    ai:selectCard(material, true)
    local reply = Request.targets(ai, function(target)
      if not ai:isEnemy(target) or target:isHandAreaSealed()
        or not Heg.compareKingdomWith(target, ai.player, true) then return end
      local gift = Fk:getCardById(material)
      local gained = Income.received(ai, target, Cost.gainValue(ai, target, gift), 1)
      local support = Diplomacy.actionScore(ai, { [target] = gained }, 0)
      if cooperation and support <= 0 then return end
      local net = Diplomacy.actionScore(ai, { [target] = gained },
        Income.drawValue(ai, ai.player, 1) - cost)
      if net > 0 then return net end
    end)
    if reply ~= "" then return reply end
    ai:unSelectAllTargets()
    ai:selectCard(material, false)
  end
  if not cooperation then
    local player = ai.player
    local weapon = table.find(ai:getEnabledCards(), function(id)
      return ai.room:getCardArea(id) == Card.PlayerEquip and Fk:getCardById(id, true).name == "ziqiao__shenshou_sizhao"
    end)
    if weapon and (#player:getEquipments(Card.SubtypeWeapon) > 1 or table.find(player:getHandlyIds(), function(id)
      local card = Fk:getCardById(id)
      return card.sub_type == Card.SubtypeWeapon and card:getAttackRange(player) >= 2 and player:canUse(card)
    end)) then
      ai:selectCard(weapon, true)
      local reply = Request.targets(ai, function(target)
        if not ai:isEnemy(target) or not Heg.compareKingdomWith(target, player, true) then return end
        local gift = Income.received(ai, target, Cost.gainValue(ai, target, Fk:getCardById(weapon, true)), 1)
        local gain = Diplomacy.actionScore(ai, { [target] = gift }, Income.drawValue(ai, player, 1) - 0.5)
        if gain > 0 then return gain end
      end)
      if reply ~= "" then return reply end
    end
  end
  handler:selectSkill(name, { selected = false })
end

function M.tianyiCard(ai, ids, optional)
  local best, rank, price
  for _, id in ipairs(ids) do
    local card = Fk:getCardById(id)
    local value = Cost.value(ai, id)
    if (not optional or (card.trueName ~= "slash" and card.number >= 12 and value <= 5))
      and (not rank or card.number > rank or (card.number == rank
        and (value < price or (value == price and id < best)))) then
      best, rank, price = id, card.number, value
    end
  end
  return best
end

function play.ziqiao__skill_wu012_1(ai)
  if not M.tianyiCard(ai, ai.player:getCardIds("h"), true) then return end
  local near = Slash.plan(ai, { safe = Cards.safeDamage })
  local far = Slash.plan(ai, { far = true, safe = Cards.safeDamage })
  if far.normal + far.free < 2 or (far.normal == near.normal and far.free == near.free
    and near.limit >= near.normal) then return end
  return Request.targets(ai, function(target)
    local count = target:getHandcardNum()
    if count > 0 and count <= 2 then return ai:hostileScore(target, 5 - count) end
  end)
end

function play.ziqiao__retinue_skill_lujiang_shangjia(ai, stage)
  local hand, equips = ai.player:getCardIds("h"), #ai.player:getCardIds("e")
  if stage == "draw" then
    if #hand < equips then return Request.reply(ai) end
    return
  end
  local need = #hand - equips
  if need < 1 or need > 2 then return end
  local plan = Slash.plan(ai, { safe = Cards.safeDamage })
  if plan.normal <= plan.limit then return end
  local cheap = {}
  for _, id in ipairs(hand) do
    if Fk:getCardById(id).trueName ~= "slash" and not ai.player:prohibitDiscard(id) then
      local value = Cost.value(ai, id)
      if value <= 2 then table.insert(cheap, value) end
    end
  end
  if #cheap < need then return end
  table.sort(cheap)
  if cheap[1] + (need == 2 and cheap[2] or 0) <= 3 then return Request.reply(ai) end
end

function play.ziqiao__skill_wu001_1(ai)
  local budget = math.max(0, Income.unknown(ai, ai.player) - 1.5)
  for _ = 1, ai.player.maxHp do
    if not Cost.discard(ai, 1, budget, true) then break end
  end
  return Request.reply(ai)
end

play.ziqiao__luminous_pearl_skill = play.ziqiao__skill_wu001_1

function M.yinghun(ai)
  local count = ai.player:getLostHp()
  if count < 2 then return "" end
  ai.handler:updateInteraction("#ziqiao__skill_wu009_1-draw:::" .. count)
  local reply = Request.targets(ai, function(target)
    if ai:isFriend(target) then
      local draw = Income.unknown(ai, target)
      if draw > 0 then return count * draw - (target:getHandcardNum() >= target:getMaxCards() and draw or 1) end
    end
  end)
  if reply ~= "" then return reply end
  ai.handler:updateInteraction("#ziqiao__skill_wu009_1-discard:::" .. count)
  return Request.targets(ai, function(target)
    local cards = target:getHandcardNum() + #target:getCardIds("e")
    if cards >= count - 1 then return ai:hostileScore(target, 20 - cards) end
  end)
end

function M.selectedEquipment(ai, name)
  return play[name](ai)
end

function M.play(ai, name, stage, button, plan)
  local action = play[name]
  if not action then return end
  ai:selectSkill(button or name, true)
  local reply = action(ai, stage, plan)
  if reply and reply ~= "" then return reply end
  ai:unSelectAll()
end

return M
