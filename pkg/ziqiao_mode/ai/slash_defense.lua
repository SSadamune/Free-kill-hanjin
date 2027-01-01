local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local SkillEffects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Vine = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.skills.vine"
local Zouyu = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.skills.zouyu_fan"
local Qianxi = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.shu019_qianxi"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local Heg = require "packages.hegemony.util"

local M = {}

function M.ignoresArmor(source, card, use)
  return card.trueName == "slash" and ((use and use.extra_data and use.extra_data.ziqiao_skill_han010_1_ignore_armor)
    or table.find(SkillEffects.ignoreSlashArmor, function(name) return Cost.effectable(source, name) end) ~= nil)
end

function M.armorBlocks(source, card, target, use)
  if card.trueName ~= "slash" or (source and M.ignoresArmor(source, card, use)) then return false end
  return (Vine.nullifiesCard(card) and Cost.effectable(target, Vine.name))
    or (card.color == Card.Black and Cost.effectable(target, "#nioh_shield_skill"))
end

local function forcedOrMoreResponses(source, target, use, ignoredSkill)
  if use and (use.disresponsive or use.unoffsetable
    or table.contains(use.disresponsiveList or {}, target) or table.contains(use.unoffsetableList or {}, target)) then
    return true, 1
  end
  if not use and table.contains(source:getTableMark("ziqiao_skill_han013_1_next_card-turn"), target.id) then
    return true, 1
  end
  local needed = 1
  for name, applies in pairs(SkillEffects.forceSlashHit) do
    if name ~= ignoredSkill and Cost.effectable(source, name) and applies(source, target) then
      if not SkillEffects.extraJink[name] then return true, 1 end
      needed = needed + 1
    end
  end
  return false, needed
end

local function extraBasic(use)
  return use and use.extra_data and use.extra_data.ziqiao_luezhen_discard_basic == true
end

function M.jinkArmor(source, card, target, use)
  if card.trueName ~= "slash" or M.ignoresArmor(source, card, use) then return end
  if Zouyu.isAvailable(target) and not target:prohibitUse(Fk:cloneCard("jink")) then return "zouyu" end
  if Cost.effectable(target, "ziqiao__eight_diagram_skill") and not target:prohibitUse(Fk:cloneCard("ziqiao__jink")) then
    return "eight_diagram"
  end
end

function M.hitFactor(source, card, target, use, ignoredSkill)
  local armor = M.jinkArmor(source, card, target, use)
  if not armor then return 1 end
  local forced, needed = forcedOrMoreResponses(source, target, use, ignoredSkill)
  if forced or needed > 1 then return 1 end
  local factor = armor == "zouyu" and 0.25 or 0.5
  if armor == "eight_diagram" then
    for name in pairs(SkillEffects.retrial) do
      if Cost.effectable(source, name) then return 1 end
    end
  end
  if extraBasic(use) then
    return 1 - (1 - factor) * (1 - 0.48 ^ target:getHandcardNum())
  end
  return factor
end

-- Use only public hand size and enabled conversion skills. Printed HanJin
-- Jink is red. These per-card estimates express uncertainty about unseen hands.
function M.handHitChance(source, card, target, use, extraColor, ignoredSkill)
  local hand = target:getHandcardNum()
  if card.trueName ~= "slash" or hand == 0 or target:getMark("@@command4_effect-turn") > 0 then return 1 end
  local forced, needed = forcedOrMoreResponses(source, target, use, ignoredSkill)
  if forced or hand < needed + (extraBasic(use) and 1 or 0) then return 1 end

  local red, black = 0.15, 0
  if BattleRoyal.inBattleRoyal(target.room, target) then red = red + 0.08 end
  if Cost.effectable(target, "ziqiao__skill_shu005_1") then red, black = red + 0.06, 0.12 end
  if Cost.effectable(target, "ziqiao__skill_wei007_1") then black = 0.4 end
  local blocked = Qianxi.colorsFor(target)
  if extraColor == Card.Red or table.contains(blocked, Card.Red) then red = 0 end
  if extraColor == Card.Black or table.contains(blocked, Card.Black) then black = 0 end
  local responds = red + black
  local term = (1 - responds) ^ hand
  local chance = term
  for count = 1, needed - 1 do
    term = term * (hand - count + 1) / count * responds / (1 - responds)
    chance = chance + term
  end
  if extraBasic(use) then chance = 1 - (1 - chance) * (1 - 0.48 ^ (hand - needed)) end
  return math.min(1, chance)
end

function M.hitChance(source, card, target, use, ignoredSkill)
  local chance = M.hitFactor(source, card, target, use, ignoredSkill)
    * M.handHitChance(source, card, target, use, nil, ignoredSkill)
  if card.trueName == "slash" and use and use.extra_data and use.extra_data.ziqiao_jiwu_active
    and not forcedOrMoreResponses(source, target, use, ignoredSkill) then
    local helpers = 0
    for _, other in ipairs(use.tos or {}) do
      if other ~= target and not other.dead and not other:isRemoved() and Heg.compareKingdomWith(other, target) then
        helpers = helpers + other:getHandcardNum()
      end
    end
    chance = chance * 0.9 ^ helpers
  end
  return chance
end

function M.expectedDamage(ai, value, source, card, target, use, ignoredSkill, onJink)
  local chance = M.hitChance(source, card, target, use, ignoredSkill)
  -- 积弩 only changes offsetting a use, never a pure response. Until
  -- judgement, black is an even prior and no draw-pile information is used.
  if source == ai.player and not card:isVirtual() and source:hasShownSkill("ziqiao__skill_jin076_1")
    and table.contains(source:getPile("$ziqiao_nu_jinu"), card.id) then
    chance = 0.5 + 0.5 * chance
  end
  if chance == 1 then return value end
  return Personality.binaryValue(ai, chance, value, onJink)
end

return M
