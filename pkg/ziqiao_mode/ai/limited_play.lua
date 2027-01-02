-- 挟征、骤霆、遄征和骁逆的出牌时机及发动后的原生请求。
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.commander"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Heg = require "packages.hegemony.util"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Opportunity = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_opportunity"

local M = {}

local XIEZHENG = "ziqiao__skill_jin003_2"
local ZHOUTING = "ziqiao__skill_jin009_2"
local CHUANZHENG = "ziqiao__skill_jin017_2"
local XIAONI = "ziqiao__skill_qun027_2"
local SLASH = "ziqiao__slash"

local function worthNextPlay(ai, now, later, chance)
  return Opportunity.worth(ai, now, {
    { value = later, chance = Opportunity.nextTurnChance(ai, chance) },
  })
end

local stages = {
  [XIEZHENG] = "damage",
  [ZHOUTING] = "last",
  [CHUANZHENG] = "attack_prep",
  [XIAONI] = "damage",
}

function M.playsAt(name, stage)
  return stages[name] == stage
end

local function presentPlayers(ai)
  return ai.room:getPresentPlayers()
end

local function cheapestBasic(ai)
  local best, price
  for _, id in ipairs(ai.player:getCardIds("h")) do
    local card = Fk:getCardById(id)
    if card.type == Card.TypeBasic then
      local value = Cost.value(ai, id)
      if not price or value < price or (value == price and id < best) then
        best, price = id, value
      end
    end
  end
  return best, price
end

-- Value of handing away `count` cards from the legal pool after the forced
-- user's hand has been obtained. The just-acquired cards join our own hand, so
-- they must be priced here too; otherwise a more valuable own hand would look
-- like a reason to give it away. Unknown cards use our own unknown-card value.
local function cheapestSum(ai, count, extraValue, extraCount)
  local values = {}
  for _, id in ipairs(ai.player:getCardIds("he")) do
    table.insert(values, Cost.value(ai, id))
  end
  for _ = 1, extraCount or 0 do table.insert(values, extraValue) end
  table.sort(values)
  local total = 0
  for index = 1, math.min(count, #values) do total = total + values[index] end
  return total
end

local function cloneSlash()
  local slash = Fk:cloneCard(SLASH)
  slash.skillName = XIEZHENG
  return slash
end

-- Expected hit value of a Slash that this user is forced to use on the victim.
-- Uses the same armor, response and chain valuation as ordinary attack cards.
local function forcedHit(ai, user, victim)
  if ai:isFriend(victim) then return -Health.harm(ai, victim, 1, 0) end
  return Cards.attackValue(ai, cloneSlash(), victim, nil, user)
end

-- 挟征的发动对价：
--   * 自己作为被要求者时，实际相当于把一张基本牌当【杀】对指定角色使用；
--   * 其他角色作为被要求者时，要么照做（按对方与目标的关系估计），要么拒绝
--     并让我们获得其全部手牌、再交回等同其体力值的牌。
local function xiezhengPair(ai, user, victim)
  if user.dead or victim.dead or user == victim then return end
  local hit = forcedHit(ai, user, victim)
  if not hit or hit <= 0 then return end

  if user == ai.player then
    local _, price = cheapestBasic(ai)
    if not price then return end
    return hit - price
  end

  local hand = user:getHandcardNum()
  if hand <= 0 then return end
  -- Cards change hands, so price the acquired hand by what it is worth to this
  -- seat. The return pool is our own `he` plus those acquired cards; a more
  -- valuable own hand must not make handing it away look attractive.
  local unknown = Income.unknown(ai, ai.player)
  local handGain = hand * unknown
  local giveCount = math.min(user.hp, #ai.player:getCardIds("he") + hand)
  local give = cheapestSum(ai, giveCount, unknown, hand)
  local net = handGain - give
  -- An enemy's hand belongs to the other side. A friend's cards stay on our
  -- side, so refusing a friend is close to a wash rather than a gain.
  local refuse
  if ai:isEnemy(user) then refuse = net
  elseif ai:isFriend(user) then refuse = 0
  else refuse = 0.5 * net end

  -- The forced user follows the public relation to the victim. Unknown relations
  -- are treated as a coin flip so a hidden seat cannot be assumed cooperative.
  local chance = 0.5
  if Heg.compareKingdomWith(user, victim, true) then chance = 0.85
  elseif Heg.compareKingdomWith(user, victim) then chance = 0.15 end

  -- A friendly user spends a team card; an enemy user spends their own. Count
  -- half a card so the same damage is slightly better from an enemy.
  local cardCost = 0
  if ai:isFriend(user) then cardCost = 0.5 * Income.unknown(ai, user)
  elseif ai:isEnemy(user) then cardCost = -0.5 * Income.unknown(ai, user) end
  return chance * (hit - cardCost) + (1 - chance) * refuse
end

local function xiezheng(ai)
  local users = table.simpleClone(ai:getEnabledTargets())
  local best, bestScore = nil, 0
  for _, user in ipairs(users) do
    ai:selectTarget(user, true)
    for _, victim in ipairs(table.simpleClone(ai:getEnabledTargets())) do
      local score = xiezhengPair(ai, user, victim)
      if score and score > bestScore then best, bestScore = { user = user, victim = victim }, score end
    end
    ai:unSelectAllTargets()
  end
  -- A later hit with cheap material or a favorable hand exchange.
  local replacement = Income.unknown(ai, ai.player)
  local future = math.max(0, Health.damage(ai, 1) - replacement)
  if not best or not worthNextPlay(ai, bestScore, future, 0.40) then return end
  ai:selectTarget(best.user, true)
  if table.contains(ai:getEnabledTargets(), best.victim) then
    ai:selectTarget(best.victim, true)
    return Requests.reply(ai)
  end
  ai:unSelectAllTargets()
end

local function xiezhengRequire(ai, fields)
  local activator = ai.room:getPlayerById(tonumber(fields[2]) or -1)
  local victim = ai.room:getPlayerById(tonumber(fields[3]) or -1)
  local id, price = Cost.cheapest(ai)
  if not id or not activator or not victim or victim.dead then return "" end
  local hit = forcedHit(ai, ai.player, victim)
  local refuse = 0
  if activator ~= ai.player then
    local hand = ai.player:getCardIds("h")
    local pool = #hand + activator:getHandcardNum() + #activator:getCardIds("e")
    refuse = math.min(pool, ai.player.hp) * Income.unknown(ai, ai.player)
    for _, held in ipairs(hand) do refuse = refuse - Cost.value(ai, held) end
    -- A transfer within our faction preserves most of its value for the team.
    if ai:isFriend(activator) then refuse = 0.25 * refuse end
  end
  if hit and hit - price > refuse then
    ai:selectCard(id, true)
    return Requests.reply(ai)
  end
  return ""
end

local function xiezhengGive(ai, extra)
  local count = (extra and (extra.min_num or extra.num)) or 1
  if #ai:getEnabledCards() < count then return "" end
  if Cost.select(ai, count) then return Requests.reply(ai) end
  return ""
end

-- 骤霆：免费连续用牌。不能读取或假设牌堆顺序；空牌堆也可能由弃牌堆回洗，
-- 因此不把“当前牌堆为空”当作不能发动，直接交给原生请求。
local function zhouting(ai)
  -- Estimate the chance of a usable first card from public payoffs. The
  -- actual top card is only inspected by the native follow-up request.
  local heal = Health.recovery(ai, ai.player, 1)
  local slash = Fk:cloneCard(SLASH)
  local target = Cards.bestCandidate(ai, presentPlayers(ai), function(to)
    return Cards.attackValue(ai, slash, to)
  end)
  local attack = target and Cards.attackBenefit(ai, slash, target) or 0
  local now = 0.45 * attack + 0.15 * heal
  local future = 0.45 * math.max(attack, Health.damage(ai, 1)) + 0.15 * Health.recoveryUnit(ai)
  if worthNextPlay(ai, now, future, 0.55) then return Requests.reply(ai) end
end

local function zhoutingUse(ai, extra)
  local id = extra and extra.cardIds and extra.cardIds[1]
  if not id or not table.contains(ai:getEnabledCards(), id) then return "" end
  local card = Fk:getCardById(id)
  -- 非攻击牌也按本次亮出的实体牌选择，避免上游模拟摸牌后再模拟弃牌。
  if not Cards.isHarmful(card) then
    local View = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_view_as"
    return View.nativeCard(ai, "userealcard_skill", extra)
  end
  ai:selectCard(id, true)
  if card.name == "ziqiao__collateral" then
    if Cards.selectCollateral(ai, card) then return Requests.reply(ai) end
    return ""
  end
  if card.trueName == "archery_attack" or card.trueName == "savage_assault" then
    return Requests.reply(ai)
  end
  local reply = Requests.targets(ai, function(target)
    local value = Cards.scoreTarget(ai, card, target)
    if value and value > 0 then return value end
  end)
  if reply ~= "" then return reply end
  return Requests.reply(ai)
end

-- 遄征：永久移除副将，换取“献捷”和本回合击杀后的增量奖惩。只把本回合
-- 实际够得到且当前伤害已足以击杀的敌人计入；增量是 3 张减去该目标原本的
-- 奖惩摸牌（同势力人数 + 1），原本已不少于 3 张时不额外计分。
local function killIncrement(ai)
  local player = ai.player
  local extra = ai.handler and ai.handler.extra_data
  local best = 0
  for _, enemy in ipairs(presentPlayers(ai)) do
    if ai:isEnemy(enemy) then
      local effective = enemy.hp + enemy.shield
      local reachable = 0
      if effective > 0 then
        for _, id in ipairs(player:getCardIds("h")) do
          local card = Fk:getCardById(id)
          if card.is_damage_card and player:canUse(card)
            and table.contains(card:getAvailableTargets(player, extra), enemy) then
            reachable = math.max(reachable, Damage.cardAmount(card, nil, player))
          end
        end
      end
      if reachable >= effective then
        local times = 1 + (ai.room:getBanner("additional_reward") or 0)
        local normal = times * (Heg.getSameKingdomPlayersNum(ai.room, enemy) + 1)
        best = math.max(best, math.max(0, 3 - normal))
      end
    end
  end
  return best
end

local function chuanzheng(ai)
  local player = ai.player
  if player.phase ~= Player.Play then return end
  local draw = Income.unknown(ai, player)
  local benefit = 2 * draw + killIncrement(ai) * draw
  local price = Commander.positionPrice(ai, true)
  local future = math.max(0, 3 * draw - price)
  if worthNextPlay(ai, benefit - price, future, 0.50) then return Requests.reply(ai) end
end

-- 骁逆：视为对任意名其他势力角色使用一张【杀】。只选确定敌人；没有确定
-- 敌人时交给隐藏目标概率估值决定是否试探。少于保留分时继续持有。
local function xiaoni(ai)
  local slash = Fk:cloneCard(SLASH)
  slash.skillName = XIAONI
  local candidates = table.simpleClone(ai:getEnabledTargets())
  table.sort(candidates, function(first, second) return first.seat < second.seat end)
  local chosen = {}
  for _, target in ipairs(candidates) do
    local value = Cards.scoreTarget(ai, slash, target)
    if value and value > 0 then
      ai:selectTarget(target, true)
      table.insert(chosen, target)
    end
  end
  if #chosen == 0 then
    ai:unSelectAllTargets()
    return
  end
  local outcome = Damage.group(ai, slash, chosen)
  local enemies = #table.filter(candidates, function(target) return ai:isEnemy(target) end)
  local future = Health.damage(ai, 1) * math.min(3, enemies)
  if not Damage.worth(outcome) or not worthNextPlay(ai, outcome.balance, future, 0.50) then
    ai:unSelectAllTargets()
    return
  end
  return Requests.reply(ai)
end

local actions = {
  [XIEZHENG] = xiezheng,
  [ZHOUTING] = zhouting,
  [CHUANZHENG] = chuanzheng,
  [XIAONI] = xiaoni,
}

function M.play(ai, name, stage, button)
  local action = actions[name]
  if not action then return end
  ai:selectSkill(button or name, true)
  local reply = action(ai)
  if reply and reply ~= "" then return reply end
  ai:unSelectAll()
end

-- 骁逆后续：从本次未受伤原目标中挑可拆价值最高者。
local function xiaoniDiscardTarget(ai)
  return Requests.targets(ai, function(target)
    local first, value = Removal.pick(ai, target, "he", false)
    if not first then
      -- 势力未明但可被骁逆指定的目标不在 pick 的敌友分支内，仍按弃两牌
      -- 的损失排序，避免后续选人交给随机。
      value = Removal.discardLoss(ai, target, 2)
      if value and value > 0 then return ai:hostileScore(target, value) end
      return
    end
    if #target:getCardIds("he") > 1 then
      local _, second = Removal.pick(ai, target, "he", false, false, first)
      value = value + (second or 0)
    end
    if value > 0 then return ai:hostileScore(target, value) end
  end)
end

-- 骁逆后续：按真实 poxi 请求逐张挑选。Removal.pick 已经处理公开牌与暗手牌
-- 的价值，返回的 -1 再用同一次 pick 给出的 hidden 列表解析，避免自行拼
-- visible_data 或重复追加 -1。势力未明目标交给原生默认选择。
local function xiaoniDiscard(ai, data)
  local extra = data.extra_data or {}
  local target = ai.room:getPlayerById(extra.to or -1)
  local count = extra.min or extra.num or 1
  if not target or not ai:isEnemy(target) then return end
  local areas = { card_data = data.data, visible_data = extra.visible_data }
  local first, _, hidden = Removal.pick(ai, target, areas, false)
  if not first then return end
  if first == -1 then first = hidden[1] end
  if not first then return end
  local chosen = { first }
  if count > 1 then
    local second, _, remaining = Removal.pick(ai, target, areas, false, false, first)
    if second == -1 then second = remaining[1] end
    if second then table.insert(chosen, second) end
  end
  return chosen
end

function M.active(ai, skill, key, fields, extra)
  if key == "#ziqiao__skill_jin003_2-require" then return xiezhengRequire(ai, fields) end
  if key == "#ziqiao__skill_jin003_2-give" then return xiezhengGive(ai, extra) end
  if key == "#ziqiao__skill_qun027_2-discard-target" then return xiaoniDiscardTarget(ai) end
  if skill == "userealcard_skill" and extra and extra.skillName == ZHOUTING then
    return zhoutingUse(ai, extra)
  end
end

function M.poxi(ai, data)
  if data.type ~= "AskForCardsChosen" or not data.extra_data then return end
  local prompt = data.extra_data.prompt or ""
  if prompt:startsWith("#ziqiao__skill_qun027_2-discard") then
    return xiaoniDiscard(ai, data)
  end
end

return M
