local Sunce = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Defense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Protection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_protection"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Targets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local Zongheng = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"

local M = {}
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"

local side = Diplomacy.sideValue
local resourceScore = Diplomacy.resourceScore
local skills = {}

local function draw(ai, player, count)
  return resourceScore(ai, player, Income.drawValue(ai, player, count))
end

local function recover(ai, player)
  return resourceScore(ai, player, Health.recovery(ai, player, 1))
end

local function handAfter(player)
  return math.max(0, player:getHandcardNum() - 1)
end

local function deal(ai, from, to)
  return Damage.positionValue(ai, Damage.assess(ai, to, 1, fk.NormalDamage, { source = from }))
end

local function slash(ai, from, to, options)
  options = options or Util.DummyTable
  local card = Fk:cloneCard(options.name or "ziqiao__slash")
  local policy = Targets.explicit({ other_roles = true }, { names = { card.name } })
  if not table.contains(Targets.effectCandidates(ai.room, from, card, policy), to)
    or Protection.cardImmune(ai, to, card) then return 0 end
  if not options.ignoreArmor and Defense.armorBlocks(from, card, to) then return 0 end
  local result = Damage.assess(ai, to, Damage.cardAmount(card, nil, from), Damage.cardNature(card), {
    source = from, card = card, ignoreTargetArmor = options.ignoreArmor,
  })
  local value = Damage.positionValue(ai, result)
  return options.unanswered and value or Defense.expectedDamage(ai, value, from, card, to)
end

local function transfer(ai, from, to, count, area)
  local hand = handAfter(from)
  local boards = area and #from:getCardIds(area) or 0
  local amount = math.min(count, hand + boards)
  local loss = math.min(hand, amount) * Income.unknown(ai, from) + math.max(0, amount - hand) * 3.5
  return Diplomacy.actionScore(ai, { [from] = -loss, [to] = Income.drawValue(ai, to, amount) }, 0)
end

local function parent(ai, eventType)
  local current = ai.room.logic:getCurrentEvent()
  local event = current and current:findParent(eventType, true)
  return event and event.data
end

local function attackPlan(ai, player)
  if ai.room.current ~= player or player.phase > Player.Play then return 0 end
  local count = 0
  if player == ai.player then
    for _, id in ipairs(player:getCardIds("h")) do
      if Fk:getCardById(id).trueName == "slash" then count = count + 1 end
    end
  else
    count = 0.3 * handAfter(player)
  end
  return math.min(count, 2) * Health.baseUnit(ai) * 0.5
end

skills.ziqiao__skill_han001_2 = function(ai, from, to) -- 密诏
  return slash(ai, from, to), slash(ai, to, from), 0
end

skills.ziqiao__skill_han008_1 = function(ai, from, to) -- 惴恐
  local attack = slash(ai, to, from)
  if side(ai, to) == side(ai, from) then attack = 0 end
  local restraint = resourceScore(ai, to, -(Health.baseUnit(ai) * 0.4 + attackPlan(ai, to)))
  return restraint, attack, attack
end

skills.ziqiao__skill_han010_1 = function(ai, from, to) -- 承诏
  return slash(ai, from, to, { ignoreArmor = true }), 0, 0
end

skills.ziqiao__skill_han013_1 = function(ai, from, to, fromRank) -- 奋钺
  local gain = slash(ai, from, to, { name = "ziqiao__fire__slash", unanswered = true })
  if fromRank >= 9 then
    gain = (slash(ai, from, to, { unanswered = true }) - slash(ai, from, to))
      * math.min(1, attackPlan(ai, from) / 3)
  end
  local hpCost = Health.harm(ai, from, 0, 1)
  local failure = resourceScore(ai, from, -math.min(hpCost, attackPlan(ai, from)))
  return gain, failure, failure
end

skills.ziqiao__skill_han017_1 = function(ai, from, to) -- 戡难
  local boost = math.min(Health.baseUnit(ai), attackPlan(ai, from))
  local win = resourceScore(ai, from, Income.drawValue(ai, from, 1) + boost)
  local lose = Diplomacy.actionScore(ai, { [from] = boost, [to] = Income.drawValue(ai, to, 1) }, 0)
  local function optional(winner, value)
    if ai:isFriend(winner) then return math.max(0, value) end
    if ai:isEnemy(winner) then return math.min(0, value) end
    return 0
  end
  return optional(from, win), optional(to, lose), 0
end

skills.ziqiao__skill_jin008_2 = function(ai, from, to) -- 识度
  local fromHand, toHand = handAfter(from), handAfter(to)
  local amount = toHand - math.floor((fromHand + toHand) / 2)
  return Diplomacy.actionScore(ai, { [from] = amount * Income.unknown(ai, from), [to] = -amount * Income.unknown(ai, to) }, 0), 0, 0
end

skills.ziqiao__skill_qun015_1 = function(ai, from, to) -- 双刃
  local extra = 0
  for _, target in ipairs(ai.room:getOtherPlayers(from)) do
    if target ~= to then
      local value = slash(ai, from, target) * side(ai, from)
      extra = math.max(extra, value)
    end
  end
  local failure = resourceScore(ai, from, -attackPlan(ai, from) * 0.75)
  return slash(ai, from, to) + side(ai, from) * extra, failure, failure
end

skills.ziqiao__skill_shu015_2 = function(ai, from, to) -- 烈刃
  return transfer(ai, to, from, 1, "e"), 0, 0
end

skills.ziqiao__skill_wei013_1 = function(ai, from, to) -- 驱虎
  local best, sign = 0, side(ai, from)
  for _, target in ipairs(ai.room:getOtherPlayers(to)) do
    if to:inMyAttackRange(target) then best = math.max(best, sign * deal(ai, to, target)) end
  end
  local retaliation = slash(ai, to, from)
  return sign * best, retaliation, retaliation
end

skills.ziqiao__skill_wu012_1 = function(ai, from) -- 天义
  local plan = attackPlan(ai, from)
  local failure = resourceScore(ai, from, -plan)
  return resourceScore(ai, from, plan * 1.5), failure, failure
end

skills.ziqiao__skill_han042_2 = function(ai, from, to) -- 义叱
  return transfer(ai, to, from, 1, "e"), transfer(ai, from, to, 1, "e"), 0
end

skills.ziqiao__skill_qunwu254_2 = function(ai, _, to) -- 恃力
  local concealed = resourceScore(ai, to, -math.max(1, Income.unknown(ai, to) * 0.65))
  return concealed, draw(ai, to, 1), concealed
end

skills.ziqiao__skill_hanwu071_2 = function(ai, from, to) -- 诫言
  local aim = parent(ai, GameEvent.UseCard)
  local victim = aim and aim.tos and aim.tos[1] or from
  local prevention = aim and Nullification.prevent(ai, aim, { victim }) or -deal(ai, to, victim)
  local failure = resourceScore(ai, from, -Income.unknown(ai, from) * 0.35)
  return prevention, failure, failure
end

skills.ziqiao__skill_jinwu055_1 = function(ai, from, to) -- 赂遗
  local context = parent(ai, GameEvent.SkillEffect)
  local giver = context and context.who
  local ids = context and context.skill_data and context.skill_data.cards
  local id = ids and ids[1]
  local card = id and (giver == ai.player or ai.player:cardVisible(id, nil, true)) and Fk:getCardById(id)
  local function prize(winner)
    if winner == giver then return 0 end
    local gain = card and Cost.gainValue(ai, winner, card) or Income.unknown(ai, winner)
    local changes = { [winner] = gain }
    if giver then changes[giver] = -Income.unknown(ai, giver) end
    return Diplomacy.actionScore(ai, changes, 0)
  end
  return prize(from), prize(to), 0
end

skills.ziqiao__skill_han064_2 = function(ai, _, to) -- 伤怜
  local count = handAfter(to) + #to:getCardIds("e")
  return count > 0 and resourceScore(ai, to, -(Removal.maxLoss(ai, to, false) or 0)) or 0, 0, 0
end

local function boardMove(ai, winner, loser)
  local value, sign = 0, side(ai, winner)
  if sign == 0 then return 0 end
  local allowed = Sunce.zhengjingMove(winner, loser)
  for _, id in ipairs(loser:getCardIds("ej")) do
    local delayed = ai.room:getCardArea(id) == Card.PlayerJudge
    for _, to in ipairs(ai.room:getOtherPlayers(loser)) do
      if allowed(loser, to, id) then
        local unit = delayed and -2.25 or 2
        local move = Diplomacy.actionScore(ai, { [to] = unit, [loser] = -unit }, 0)
        value = math.max(value, sign * move)
      end
    end
  end
  return sign * value
end

skills.ziqiao__skill_em_wu010_3 = function(ai, from, to) -- 争竞
  return boardMove(ai, from, to), boardMove(ai, to, from), 0
end

local function highCardLoss(ai, player, rank, id, ownHandCard)
  if player == ai.player then
    local value = 0
    for _, card in ipairs(player:getCardIds("h")) do
      if card ~= id and Fk:getCardById(card).number > rank and not player:prohibitDiscard(card) then
        value = value + Cost.value(ai, card)
      end
    end
    return -value
  end
  local count = ownHandCard and handAfter(player) or player:getHandcardNum()
  return -draw(ai, player, count * (13 - rank) / 13)
end

skills.ziqiao__skill_qun139_2 = function(ai, from, to, fromRank, toRank, id) -- 诱阙
  local fromLoss = highCardLoss(ai, from, fromRank, id, false)
  local toLoss = highCardLoss(ai, to, toRank, id, true)
  local thunder = { name = "ziqiao__thunder__slash" }
  local onFrom, onTo = slash(ai, to, from, thunder), slash(ai, from, to, thunder)
  local extraDraw = draw(ai, from, 1) * 0.75
  return toLoss + onFrom + (onFrom ~= 0 and extraDraw or 0),
    fromLoss + onTo + (onTo ~= 0 and extraDraw or 0), fromLoss + toLoss
end

skills.ziqiao__skill_wu015b_1 = function(ai, from, to) -- 说善
  local function consolation(loser, winner)
    local count = math.min(5, handAfter(winner)) - handAfter(loser)
    if count > 0 then return draw(ai, loser, count) end
    return recover(ai, loser)
  end
  return consolation(to, from), consolation(from, to), recover(ai, from) + recover(ai, to)
end

skills.ziqiao__skill_wei021a_1 = function(ai, from) -- 雅俊
  local hidden = 0
  for _, player in ipairs(ai.room:getPresentPlayers()) do
    if player.general == "anjiang" then hidden = hidden + 1 end
    if player.deputyGeneral == "anjiang" then hidden = hidden + 1 end
  end
  local excess = from:getHandcardNum() - from:getMaxCards()
  local unit = Income.unknown(ai, from)
  local gain = resourceScore(ai, from, math.min(math.max(0, excess), math.max(1, hidden)) * unit)
  local failure = excess >= 0 and resourceScore(ai, from, -unit) or 0
  return gain, failure, failure
end

skills.ziqiao__skill_shu050_1 = function(ai, from, to) -- 说盟
  return Diplomacy.actionScore(ai, Income.befriendChanges(ai, from, { to }), 0),
    Diplomacy.actionScore(ai, Income.befriendChanges(ai, to, { from }), 0), 0
end

skills.ziqiao__skill_han028_1 = function(ai, _, to) -- 月评
  local value = Income.unknown(ai, to) * 0.65
  return resourceScore(ai, to, -value), resourceScore(ai, to, value), 0
end

skills.ziqiao__skill_qun063_1 = function(ai, from, to) -- 度策
  local arrow = Fk:cloneCard("ziqiao__archery_attack")
  local function volley(winner, loser)
    local value, protected, sign = 0, 0, side(ai, loser)
    for _, target in ipairs(arrow:getAvailableTargets(winner, { bypass_times = true })) do
      if not Protection.cardImmune(ai, target, arrow) and not Cost.effectable(target, "ziqiao__vine_skill") then
        local hit = deal(ai, winner, target) * (0.85 ^ handAfter(target))
        value = value + hit
        if target ~= loser then protected = math.max(protected, -sign * hit) end
      end
    end
    return value + sign * protected
  end
  return volley(from, to), volley(to, from), 0
end

skills.ziqiao__skill_wei058_1 = function(ai, from, to, _, _, _, variant) -- 鼓舌及纵横
  local grant = not variant and not to:hasShownSkill("ziqiao__skill_wei058_1_zongheng")
    and draw(ai, to, 0.35) or 0
  return transfer(ai, to, from, 1), grant, grant
end

skills.ziqiao__skill_qun078_1 = function(ai, from, to, _, _, _, variant) -- 锋略及纵横
  return transfer(ai, to, from, variant and 1 or 2, "ej"),
    transfer(ai, from, to, variant and 2 or 1, "e"), 0
end

skills.ziqiao__skill_jin042_1 = function(ai, from, to, _, _, _, variant) -- 雌黄及纵横
  local names = from:getTableMark(Zongheng.responses)
  local function useValue(winner, loser)
    local sign, best = side(ai, winner), 0
    for _, name in ipairs(names) do
      local card = Fk:cloneCard(name)
      for _, target in ipairs(card:getAvailableTargets(winner, { bypass_times = true })) do
        if not Protection.cardImmune(ai, target, card) then
          local value = card.is_damage_card and deal(ai, winner, target) or resourceScore(ai, target, -2)
          if card.trueName == "slash" then value = slash(ai, winner, target, { unanswered = variant and target == loser }) end
          best = math.max(best, sign * value)
        end
      end
    end
    return sign * best
  end
  return useValue(from, to), useValue(to, from), 0
end

local function consolation(ai, player, winner)
  local value = 0
  if Protection.visible(ai, player, "ziqiao__skill_han017_2") then
    value = draw(ai, player, 1)
    if ai.room.current == player and player.phase == Player.Play then value = value + resourceScore(ai, player, 1) end
  end
  if winner and Protection.visible(ai, player, "ziqiao__skill_wei058_2") then
    local harm = deal(ai, winner, player)
    value = value + harm
    if player.hp + player.shield > 1 then value = value + draw(ai, player, 3) end
  end
  return value
end

function M.outcomes(ai, from, to, reason, fromRank, toRank, id)
  local base, count = reason:gsub("_zongheng$", "")
  local rule = skills[base]
  local win, lose, tie = 0, 0, 0
  if rule then win, lose, tie = rule(ai, from, to, fromRank, toRank, id, count > 0) end
  return win + consolation(ai, to, from), lose + consolation(ai, from, to),
    tie + consolation(ai, from) + consolation(ai, to)
end

function M.supports(reason)
  return skills[(reason:gsub("_zongheng$", ""))] ~= nil
end

function M.cardBonus(ai, pd, card)
  if pd.reason ~= "ziqiao__skill_han042_2" then return 0 end
  local other = pd.from == ai.player and pd.tos[1] or pd.from
  local different, count = 0, 0
  for _, id in ipairs(other:getCardIds("h")) do
    count = count + 1
    if ai.player:cardVisible(id, nil, true) then
      if Fk:getCardById(id).color ~= card.color then different = different + 1 end
    else
      different = different + (card.color == Card.NoColor and 1 or 0.5)
    end
  end
  return count > 0 and draw(ai, pd.from, different / count) or 0
end

return M
