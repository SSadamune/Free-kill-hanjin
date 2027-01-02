local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local Heg = require "packages.hegemony.util"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local MarkerValue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"

local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Fangzhu = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.fangzhu"

local M = {}

local function ally(ai, player, other)
  if player == other then return true end
  if player == ai.player then return ai:isFriend(other) end
  local faction = Diplomacy.publicFaction(player)
  return type(faction) == "string" and faction == Diplomacy.publicFaction(other)
    and Heg.compareKingdomWith(player, other)
end

local function enemy(ai, player, other)
  if player == ai.player then return ai:isEnemy(other) end
  if other == ai.player then return ai:isEnemy(player) end
  local own, theirs = Diplomacy.publicFaction(player), Diplomacy.publicFaction(other)
  return player ~= other and own ~= nil and theirs ~= nil and own ~= theirs
end

local function canDraw(player)
  return player and player:isAlive() and not player:isRemoved() and not player:isHandAreaSealed()
end

function M.jiemingMissing(player)
  return canDraw(player) and math.max(0, math.min(5, player.maxHp) - player:getHandcardNum()) or 0
end

function M.jiemingValue(ai, player)
  return M.jiemingMissing(player) * Income.unknown(ai, player)
end

local function jiemingBenefit(ai, player, amount)
  local missing = {}
  for _, other in ipairs(ai.room:getPresentPlayers()) do
    if ally(ai, player, other) then table.insert(missing, M.jiemingValue(ai, other)) end
  end
  table.sort(missing, function(a, b) return a > b end)
  local benefit = 0
  for i = 1, math.min(amount, #missing) do
    benefit = benefit + missing[i]
  end
  return benefit
end

function M.damageCardValue(ai, player, card, source)
  if not card or not canDraw(player) then return 0 end
  local area = ai.room:getCardArea(card)
  local ids = Card:getIdList(card)
  if area == Card.Processing then
    ids = Materials.current(ai.room, card)
  else
    if not source or (area ~= Card.PlayerHand and area ~= Card.PlayerEquip)
      or not table.every(ids, function(id) return ai.room:getCardOwner(id) == source end) then return 0 end
    -- Before a virtual card is used, only the robot knows its own materials.
    if card:isVirtual() and source ~= ai.player then return 0 end
  end
  local value = 0
  for _, id in ipairs(ids) do value = value + Cost.gainValue(ai, player, Fk:getCardById(id)) end
  return value
end

function M.wangxiScore(ai, player, other)
  if player == other or not canDraw(other) or not canDraw(player) then return 0 end
  return Diplomacy.actionScore(ai, {
    [player] = Income.drawValue(ai, player, 1),
    [other] = Income.drawValue(ai, other, 1),
  }, 0)
end

function M.wangxiValue(ai, player, other)
  if player == other or not canDraw(other) or not canDraw(player) then return 0 end
  local own, theirs = Income.unknown(ai, player), Income.unknown(ai, other)
  if ally(ai, player, other) then return own + theirs end
  if enemy(ai, player, other) then return math.max(0, own - theirs) end
  return 0
end

local function hengjiangBenefit(ai, player, amount)
  local current = ai.room.current
  if not current or not current:isAlive() or current:isRemoved() or current.phase > Player.Discard
    or not enemy(ai, player, current) then return 0 end
  if current.phase < Player.Discard and not current:canSkip(Player.Discard) then return 0 end

  local hand, limit = current:getHandcardNum(), current:getMaxCards()
  local penalty = amount * math.max(1, #current:getCardIds("e"))
  local extraDiscards = math.max(0, hand - math.max(0, limit - penalty)) - math.max(0, hand - limit)
  local draws = amount
  if hand <= limit - penalty then
    local pending = table.contains(current:getTableMark("ziqiao_hengjiang_follow-turn"), player.id)
    draws = pending and 0 or math.max(0, player.maxHp - player:getHandcardNum())
  end
  local value = draws * Income.unknown(ai, player) + extraDiscards * Income.unknown(ai, current)
  return current.phase == Player.Discard and value or 0.5 * value
end

-- Values are from the recipient's faction's perspective. Each reaction uses
-- the recipients, source, and materials that its actual trigger can affect.
function M.benefit(ai, player, source, amount, card, side)
  if amount <= 0 or not player:isAlive() then return 0 end
  local result = 0
  if player:hasShownSkill("ziqiao__skill_shu056_1") and Cost.effectable(player, "ziqiao__skill_shu056_1") then
    -- 只数“签”，不读取暗置内容。已满五张时收益为择优替换。
    result = result + (#player:getPile("$ziqiao_qian") < 5 and 1.8 or 0.8)
  end
  if canDraw(player) and Cost.effectable(player, "ziqiao__skill_wei001_1") then
    result = result + math.max(Income.unknown(ai, player), M.damageCardValue(ai, player, card, source))
  end
  if Cost.effectable(player, "ziqiao__skill_wei006_2") then
    local best = 0
    for _, other in ipairs(ai.room:getPresentPlayers()) do
      if ally(ai, player, other) and canDraw(other) then best = math.max(best, Income.unknown(ai, other)) end
    end
    result = result + 2 * best
  end
  if canDraw(player) and Cost.effectable(player, "ziqiao__skill_wei020_2") then
    if player:isKongcheng() and (not source or not ally(ai, player, source) or source:isKongcheng()) then
      result = result + Income.unknown(ai, player)
      if source and enemy(ai, player, source) and not source:isKongcheng() then
        result = result + Income.unknown(ai, source)
      end
    end
  end
  if Cost.effectable(player, "ziqiao__skill_wei013_2") then
    result = result + jiemingBenefit(ai, player, amount)
  end
  if Cost.effectable(player, "ziqiao__skill_wei023_1") then
    result = result + hengjiangBenefit(ai, player, amount)
  end
  if canDraw(player) and Cost.effectable(player, "ziqiao__skill_jin010_1") then
    local hand, lost = player:getHandcardNum(), player:getLostHp()
    local damageHp = math.max(0, amount - player.shield)
    local extraDraws = math.max(0, lost + damageHp - hand) - math.max(0, lost - hand)
    result = result + 0.5 * extraDraws * Income.unknown(ai, player)
  end
  -- 伏间 can trade an expendable card for a replacement and leave a 谍
  -- for a later attack. Only count public evidence of available materials.
  if canDraw(player) and (player == ai.player or player:hasShownSkill("ziqiao__skill_wei070_1"))
    and Cost.effectable(player, "ziqiao__skill_wei070_1") and not player:isNude() then
    result = result + 0.3 * Income.unknown(ai, player)
  end
  local anjing = "ziqiao__skill_han022_2"
  if Cost.effectable(player, anjing) and player:usedSkillTimes(anjing, Player.HistoryTurn) == 0 then
    for _, other in ipairs(ai.room:getPresentPlayers()) do
      if canDraw(other) and Heg.compareKingdomWith(player, other) then result = result + Income.unknown(ai, other) end
    end
  end
  if (player == ai.player or player:hasShownSkill("ziqiao__skill_wei014_2"))
    and Cost.effectable(player, "ziqiao__skill_wei014_2") then
    local best = 0
    for _, other in ipairs(ai.room:getPresentPlayers()) do
      if player == ai.player then
        best = math.max(best, Fangzhu.score(ai, other) or 0)
      elseif other ~= player then
        local sign = ally(ai, player, other) and 1 or (enemy(ai, player, other) and -1 or 0)
        if sign ~= 0 then best = math.max(best, sign * Fangzhu.netToTarget(ai, other)) end
      end
    end
    result = result + best
  end
  if source and source ~= player and source:isAlive() and not source:isRemoved() then
    if enemy(ai, player, source) then
      if not source:isNude() and canDraw(player) and Cost.effectable(player, "ziqiao__skill_wei002_1") then
        result = result + Income.unknown(ai, player) + Income.unknown(ai, source)
      end
      if Cost.effectable(player, "ziqiao__skill_wei003_1") then
        result = result + (source:isNude() and 1.5 or 3)
      end
    end
    if canDraw(player) and Cost.effectable(player, "ziqiao__skill_wei044_1") then
      local count = math.min(5, math.max(0, source:getHandcardNum() - player:getHandcardNum()))
      result = result + count * Income.unknown(ai, player)
    end
  end
  side = side or Diplomacy.sideValue(ai, player)
  return side == 0 and result or Personality.skillValue(ai, result, side < 0)
end

function M.responseCost(ai, reply, usedAs)
  if type(reply) ~= "table" then return end
  if type(reply.card) == "number" then return Cost.value(ai, reply.card) end
  if reply.card and reply.card.skill == "ziqiao__skill_em_am_wei002_jin009_2" then return 0 end
  if reply.card and reply.card.skill == Dianhou.skill then return MarkerValue.dianhou(ai.room, ai.player) end
  local value = 0
  for _, id in ipairs(reply.card and reply.card.subcards or {}) do
    value = value + Cost.value(ai, id, usedAs)
  end
  if reply.card and reply.card.skill == "ziqiao__skill_jinwu055_2" then
    value = value - require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.buchen_response").pofuValue(ai)
  end
  return value
end

function M.equipmentLoss(ai)
  local player = ai.player
  local equips = player:getCardIds("e")
  local loss = 0
  for _, id in ipairs(equips) do loss = loss + Cost.value(ai, id) end
  loss = loss - #equips * Income.equipmentLossDraw(ai, player)
  return math.max(0, loss)
end

function M.accept(ai, source, amount, defenseCost, hpLoss, card)
  local player = ai.player
  local lostHp = math.max(0, amount - player.shield) + (hpLoss or 0)
  local remaining = player.hp - lostHp
  if defenseCost == nil or remaining < 1 or lostHp > 1 then return false end

  local battle = BattleRoyal.inBattleRoyal(ai.room, player)
  local peaches = 0
  if not battle then
    for _, id in ipairs(player:getCardIds("h")) do
      local card = Fk:getCardById(id)
      if card.trueName == "peach" and not player:prohibitUse(card) then peaches = peaches + 1 end
    end
  end
  if remaining == 1 and peaches == 0 then return false end
  local benefit = M.benefit(ai, player, source, amount, card)
  local aftermath = M.wangxiScore(ai, player, source)
  if Cost.effectable(player, "ziqiao__skill_wei017_2") then benefit = benefit + math.max(0, aftermath) end
  if source and Cost.effectable(source, "ziqiao__skill_wei017_2") and M.wangxiValue(ai, source, player) > 0 then
    benefit = benefit + aftermath
  end
  if benefit <= 0 then return false end
  local harm = Health.harm(ai, player, amount, hpLoss)
  if remaining == 2 then harm = harm + 2 end
  if remaining == 1 then harm = harm + 4 end
  harm = harm - math.min(peaches, 2)
  return benefit + math.min(defenseCost * 0.75, Health.pointsPerHp) >= harm
end

return M
