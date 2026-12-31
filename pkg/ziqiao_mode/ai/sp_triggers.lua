local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local PindianValues = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.pindian_values"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local Heg = require "packages.hegemony.util"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local SlashDefense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local V = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_values"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local M = {}
local invokes = {}

local function present(ai)
  return ai.room:getPresentPlayers()
end

local function useOf(ai, name)
  local data = V.trigger(ai, name)
  return data and (data.use or (data.card and data.tos and data)) or V.event(ai, GameEvent.UseCard)
end

M.use = useOf

local function sumTargets(ai, use, card)
  if (card or use.card).trueName == "befriend_attacking" then
    return -Nullification.prevent(ai, use, use.tos)
  end
  local score = 0
  for _, to in ipairs(use.tos or {}) do
    if not table.contains(use.nullifiedTargets or {}, to) then
      score = score + V.card(ai, card or use.card, to, card and { from = use.from, card = card } or use)
    end
  end
  return score
end

local function maxHandCost(ai, ids, count)
  local values = table.map(ids, function(id) return Cost.value(ai, id) end)
  table.sort(values, function(a, b) return a > b end)
  local sum = 0
  for i = 1, math.min(count, #values) do sum = sum + values[i] end
  return sum
end

invokes.han040_2 = function(ai, fields) return V.draw(ai, ai.player, tonumber(fields[4]) or 1) > 0 end
invokes.han028_1 = function(ai) return V.draw(ai, ai.player) > 0 end
invokes.han028_2 = function(ai, fields)
  local from, to = V.player(ai, fields, 2), V.player(ai, fields, 3)
  if not from or not to then return false end
  local pd = V.event(ai, GameEvent.Pindian) or V.trigger(ai, "ziqiao__skill_han028_2")
  local result = pd and pd.results and pd.results[to]
  if not result or not result.toCard or not pd.fromCard then return false end
  local fromBonus, toBonus, changes = 0, 0, {}
  for _, p in ipairs(present(ai)) do
    if p ~= from and p ~= to and not p:isNude() then
      if Heg.compareKingdomWith(p, from) then
        fromBonus = fromBonus + 7
        changes[p] = -Removal.discardLoss(ai, p, 1)
      elseif Heg.compareKingdomWith(p, to) then
        toBonus = toBonus + 7
        changes[p] = -Removal.discardLoss(ai, p, 1)
      end
    end
  end
  local function payoff(fromRank, toRank)
    local win, lose, tie = PindianValues.outcomes(ai, from, to, pd.reason or "", fromRank, toRank)
    return fromRank > toRank and win or fromRank < toRank and lose or tie
  end
  local fromRank, toRank = pd.fromCard.number, result.toCard.number
  local delta = payoff(fromRank + fromBonus, toRank + toBonus) - payoff(fromRank, toRank)
  return Diplomacy.actionScore(ai, changes, delta) > 0
end

invokes.han029_2 = function(ai, _, name)
  local use = useOf(ai, name)
  if not use then return false end
  return sumTargets(ai, { from = ai.player, tos = use.tos }, Fk:cloneCard("ziqiao__fire__slash")) > 0
end

invokes.han035_1 = function(ai, fields, name)
  local damage = V.trigger(ai, name) or V.event(ai, GameEvent.Damage)
  if not damage then return false end
  if fields[1]:endsWith("-reduce") then return damage.damage > 0 end
  local source = damage.from
  if not source then return false end
  local prices = table.map(ai.player:getCardIds("he"), function(id) return Cost.value(ai, id) end)
  table.sort(prices)
  local receive = ai.player:getHandcardNum() < source:getHandcardNum() and V.draw(ai, ai.player)
    or (source:getHandcardNum() < ai.player:getHandcardNum() and V.draw(ai, source) or 0)
  return (prices[1] or math.huge) < V.remove(ai, source, "he", false) + receive
end

invokes.han070_1 = function(ai)
  local support, risk = 0, 0
  for _, p in ipairs(present(ai)) do
    if p.kingdom == "unknown" and p ~= ai.player then
      if p:getHandcardNum() == 0 then support = support + 1 else risk = risk + 1 end
    end
  end
  return support > risk
end

invokes.jin022a_1 = function(ai, _, name)
  local use = useOf(ai, name)
  if not use then return false end
  local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
  return table.find(ExtraTargets.candidates(ai.room, use), function(to) return V.extraTarget(ai, use, to) > 0 end) ~= nil
end

invokes.jin033_1 = function(ai, _, name)
  local use = useOf(ai, name)
  if not use then return false end
  local avoid = Nullification.prevent(ai, use, { ai.player })
  local miss = 1
  for _, p in ipairs(use.tos or {}) do
    if p ~= ai.player and not table.contains(use.disresponsiveList or {}, p) then
      miss = miss * (0.84 ^ p:getHandcardNum())
    end
  end
  local risk = Health.harm(ai, ai.player, 0, 1)
  if ai.player.hp <= 1 and miss > 0.25 and avoid < risk then return false end
  return avoid + Personality.binaryValue(ai, 1 - miss, V.draw(ai, ai.player, 2) + risk) > risk
end

invokes.jin035_1 = function(ai, fields)
  local p = V.player(ai, fields, 3)
  return ai:isFriend(p) and p:getHandcardNum() > p:getMaxCards()
end
invokes.jin043_1 = function(ai) return ai.player:getHandcardNum() < 8 or ai.player:getPile(SP.TIAN_PILE)[1] == nil end
invokes.jin044_2 = function(ai, fields)
  local to = V.player(ai, fields, 3)
  if not to then return false end
  if ai:isEnemy(to) then return V.draw(ai, ai.player) + 0.75 > Income.unknown(ai, to) * 0.6 end
  return ai:isFriend(to) and to:getHandcardNum() > 0
end

invokes.jin046_1 = function(ai, _, name)
  local use = useOf(ai, name)
  if not use then return false end
  return sumTargets(ai, use) > 0 or not Cards.isHarmful(use.card)
end

invokes.jin058_1 = function(ai)
  local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
  local deputy = Exchange.actualGeneral(ai.player, true)
  return ai.player.deputyGeneral == "anjiang" or Exchange.isSoldier(deputy)
end

invokes.qun089_1 = function(ai)
  local effect = Damage.effect(ai, ai.player)
  return effect ~= nil and Damage.incoming(ai, effect, ai.player).balance < 0
end

function M.piananTargets(ai, candidates)
  local card = Fk:cloneCard("ziqiao__amazing_grace")
  local changes, selected = {}, {}
  for _, target in ipairs(present(ai)) do
    if target ~= ai.player then changes[target] = -1 end
  end
  local remaining = table.simpleClone(candidates)
  local score = Diplomacy.actionScore(ai, changes, 0)
  while #remaining > 0 do
    local function gain(target)
      if Protection.cardImmune(ai, target, card) or target:isHandAreaSealed() then return changes[target] or 0 end
      return Income.drawValue(ai, target, 1)
    end
    local target, value = Requests.bestOutcome(remaining, function(candidate)
      local after = table.simpleClone(changes)
      after[candidate] = gain(candidate)
      return Diplomacy.actionScore(ai, after, 0)
    end, #selected > 0 and score or nil)
    if not target then break end
    changes[target], score = gain(target), value
    table.insert(selected, target)
    table.removeOne(remaining, target)
  end
  return selected, score
end

invokes.qun094_1 = function(ai)
  local skill = Fk.skill_skels.ziqiao__skill_qun094_1
  local targets, value = M.piananTargets(ai, skill.piananCandidates(ai.room, ai.player))
  return #targets > 0 and value > 0
end

invokes.qun209_1 = function(ai, _, name)
  local use = useOf(ai, name)
  if not use or not use.card then return false end
  return sumTargets(ai, use, Fk:cloneCard("ziqiao__savage_assault")) > math.max(0, sumTargets(ai, use))
end

invokes.qun209_2 = function(ai)
  local hasAssault = table.find(ai.player:getHandlyIds(), function(id)
    return Fk:getCardById(id).trueName == "savage_assault"
  end)
  return hasAssault ~= nil and ai.player.hp > 1
    and sumTargets(ai, { from = ai.player, tos = ai.room:getOtherPlayers(ai.player, false) },
      Fk:cloneCard("ziqiao__savage_assault")) > 0
end

invokes.qun234_1 = function(ai, fields)
  local to = V.player(ai, fields, 2)
  return ai:isEnemy(to)
end
invokes.qun234_2 = function(ai)
  return ai.player.hp <= 0
end

invokes.shu042_1 = function(ai, _, name)
  local use = useOf(ai, name)
  return use ~= nil and ai:isFriend(use.from) and sumTargets(ai, use) > 0
end
invokes.shu042_2 = function(ai, fields)
  local other = V.player(ai, fields, 2)
  return other ~= nil and V.draw(ai, ai.player) + V.draw(ai, other) > 0
end
invokes.shu050_2 = function(ai, _, name)
  local use = useOf(ai, name)
  if not use then return false end
  local avoid = Nullification.prevent(ai, use, { ai.player })
  return avoid >= (ai.player.hp + ai.player.shield <= 2 and Health.baseUnit(ai) * 0.45 or Health.baseUnit(ai))
end
invokes.shu060_1 = function(ai)
  local slash = table.find(ai.player:getHandlyIds(), function(id) return Fk:getCardById(id).trueName == "slash" end)
  return #ai.player:getPile("ziqiao_sp_liang") == 0 and (not slash or ai.player:getHandcardNum() < 3)
end
invokes.shu067_1 = function(ai, _, name)
  local use = useOf(ai, name)
  if not use or not use.card then return false end
  local value = sumTargets(ai, use)
  if value <= 0 then return false end
  local hand = table.filter(ai.player:getCardIds("h"), function(id)
    return not table.contains(Card:getIdList(use.card), id)
  end)
  local cost = 0
  for _, id in ipairs(hand) do
    local card = Fk:getCardById(id)
    if not card.is_passive and ai.player:canUse(card) then cost = cost + V.draw(ai, ai.player, 0.55) end
  end
  if use.card.trueName == "slash" then
    local extra = 0
    for _, to in ipairs(use.tos or {}) do
      if ai:isEnemy(to) then
        extra = extra + V.card(ai, use.card, to, use) * (1 - SlashDefense.hitChance(ai.player, use.card, to, use))
      end
    end
    return extra > cost
  end
  return 0.45 * value > cost
end
invokes.shu068_1 = function(ai, fields)
  return V.draw(ai, ai.player, tonumber(fields[4]) or 0) > 0
end
invokes.shu068_2 = function(ai)
  return ai.player:getHandcardNum() <= 1 or maxHandCost(ai, ai.player:getCardIds("he"), 3) <= 2 * V.draw(ai, ai.player)
end
invokes.shuxxx_1 = function(ai)
  return table.find(present(ai), function(to) return ai:isEnemy(to) end) ~= nil
end
invokes.wei021a_1 = function(ai)
  return ai.player:getHandcardNum() < ai.player:getMaxCards() or maxHandCost(ai, ai.player:getCardIds("h"), 1) < 4
end
invokes.wei068_2 = function(ai, fields, name)
  if fields[1]:endsWith("-remove") then
    local to = V.player(ai, fields, 2)
    return ai:isEnemy(to) and to ~= ai.room.current and to.hp > 0
  end
  local use = useOf(ai, name)
  if not use then return false end
  local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
  return table.find(ExtraTargets.candidates(ai.room, use, { bypass_distances = true }), function(to)
    return ai:isEnemy(to) and V.extraTarget(ai, use, to) > Health.baseUnit(ai) * 0.65
  end) ~= nil
end
invokes.wei075_2 = function(ai)
  return ai.player:usedSkillTimes("ziqiao__skill_wei075_1", Player.HistoryRound) > 0
end
invokes.wu015b_2 = function(ai, fields)
  local from = V.player(ai, fields, 3)
  if not from then return false end
  return V.draw(ai, from) + (tonumber(fields[4]) or 1) * (V.draw(ai, ai.player) - 0.5 * V.draw(ai, from)) > 0
end
invokes.wu041_1 = function(ai, fields)
  local loss = tonumber(fields[4]) or 0
  if loss <= 0 then return false end
  return ai.player:getHandcardNum() >= 2 or (loss == 1 and ai.player.shield > 0)
end
invokes.wu088_1 = function(ai, fields) return V.draw(ai, ai.player, tonumber(fields[4]) or 1) > 0 end
invokes.wu088_2 = function(ai)
  local hand = ai.player:getCardIds("h")
  return maxHandCost(ai, hand, #hand) < V.draw(ai, ai.player, ai.player.maxHp)
end

function M.invoke(ai, original, key, fields)
  if key == "#ziqiao__runwei_mark-discard" then
    return ai.player:getHandcardNum() > ai.player:getMaxCards()
  end
  local code = key:match("^#ziqiao__skill_([a-z]+[%d%w]*_%d)[%-]")
    or (key == "" and type(original) == "string" and original:match("^ziqiao__skill_(.+)$"))
  local policy = invokes[code]
  if policy then return policy(ai, fields, "ziqiao__skill_" .. code) end
end

return M
