local Cards = require "packages.qiao.pkg.qiao_mode.ai.cards"
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Damage = require "packages.qiao.pkg.qiao_mode.ai.damage"
local Diplomacy = require "packages.qiao.pkg.qiao_mode.ai.diplomacy"
local Protection = require "packages.qiao.pkg.qiao_mode.ai.damage_protection"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"
local SlashDefense = require "packages.qiao.pkg.qiao_mode.ai.slash_defense"
local Cuipo = require "packages.qiao.pkg.qiao_generals.util.cuipo"
local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local Heg = require "packages.hegemony.util"

local M = {}
local discardOne = { min_num = 1, max_num = 1, include_equip = true, discard_mode = "effect" }

local function slashValue(ai, card, target, use)
  if Protection.cardImmune(ai, target, card) or SlashDefense.armorBlocks(ai.player, card, target, use) then
    return 0
  end
  local value = Cards.attackValue(ai, card, target, use)
  if value then return value end
  local outcome = Damage.assess(ai, target, Damage.cardAmount(card, use), Damage.cardNature(card, use), {
    source = ai.player, card = card, use = use,
    ignoreTargetArmor = SlashDefense.ignoresArmor(ai.player, card, use),
  })
  local score = math.min(0, Damage.value(outcome))
  return SlashDefense.expectedDamage(ai, score, ai.player, card, target, use)
end

local function attackValue(ai, card, target, use, discardId)
  if card.trueName == "slash" then return slashValue(ai, card, target, use) end
  if Protection.cardImmune(ai, target, card) then return 0 end
  local value = Damage.duel(ai, target, card, { use = use, discardId = discardId })
  if value and ai:isEnemy(target) then return value + Diplomacy.humanPreference(ai, target, false) end
  return value
end

-- Requests sharing ordinary single-target Slash/Duel semantics can supply
-- public costs and use modifiers while reusing the same candidate scoring.
function M.reply(ai, data)
  local skill, _, cancelable, extra = table.unpack(data)
  local options = extra and extra.qiao_ai_virtual_attack
  if skill ~= "virtual_viewas" or not options or extra.fix_user or #extra.subcards > 0
    or extra.card_filter.n[1] > 0 or #(extra.must_targets or {}) > 1 then return end

  local player = ai.player
  local candidates = {}
  local cuipoIndex = Cost.effectable(player, "qiao__skill_han014_1")
    and Cuipo.useIndex(player, ai.room.logic:getCurrentEvent())
  local factionSource = options.discardForFactionOf and ai.room:getPlayerById(options.discardForFactionOf)
  local discardId, price
  if factionSource then
    discardId = Requests.bestCard(Discard.discardableCards(player, discardOne), function(id)
      return -Cost.value(ai, id)
    end)
    price = discardId and Cost.value(ai, discardId) or 0
  end
  for _, name in ipairs(extra.choices) do
    local card = Fk:cloneCard(name)
    card.skillName = extra.skillName
    if card.trueName ~= "slash" and card.trueName ~= "duel" then return end
    local bonus = cuipoIndex == Cuipo.cardNameLength(card) and 1 or 0
    if card.trueName == "slash" then bonus = bonus + (player.drank or 0) end
    local targets = card:getAvailableTargets(player, extra)
    table.sort(targets, function(a, b) return a.seat < b.seat end)
    for _, target in ipairs(targets) do
      local use = { from = player, tos = { target }, card = card, extra_data = extra, additionalDamage = bonus }
      local payment = factionSource and Heg.compareKingdomWith(factionSource, target) and discardId
      local value = attackValue(ai, card, target, use, payment)
      if value ~= nil then
        table.insert(candidates, { name = name, id = target.id, value = value - (payment and price or 0) })
      end
    end
  end
  local best = Requests.bestOutcome(candidates, function(candidate) return candidate.value end, cancelable and 0 or nil)
  if not best then return cancelable and "" or nil end
  return { card = { skill = skill, subcards = {} }, targets = { best.id }, interaction_data = best.name }
end

return M
