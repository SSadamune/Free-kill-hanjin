-- 翼从选择估值：统领移将前预测与真实选翼从请求共用。
--
-- 只读取公开局面、己方手牌/装备/技能、公开翼从实例摘要和公开限定技状态。
-- 收益单位复用现有估值：伤害用 health_value，牌差用 card_income，回复用
-- health_value；每个可选时机再乘一个机会折减，避免把“每回合都能发动”
-- 直接当成必然兑现。普通翼从约 2–4 分，显著高收益约 6–9 分。

local R = require "packages.qiao.pkg.qiao_generals.util.retinue_instances"
local C = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
local Sources = require "packages.qiao.pkg.qiao_generals.util.retinue_instance_sources"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Board = require "packages.qiao.pkg.qiao_mode.ai.board"
local Removal = require "packages.qiao.pkg.qiao_mode.ai.removal"
local Cards = require "packages.qiao.pkg.qiao_mode.ai.cards"
local Jin = require "packages.qiao.pkg.qiao_generals.util.jin_resources"
local Adaptation = require "packages.qiao.pkg.qiao_generals.util.jin_adaptation"
local Limited = require "packages.qiao.pkg.qiao_mode.rules.limited_skill_uses"
local Bian = require "packages.qiao.pkg.qiao_generals.util.bian_common"

local M = {}

local MAX_SCORE = 9.5
-- 一次可选时机的兑现率；高价值即时效果另用 IMMEDIATE。
local CHANCE = 0.5
local IMMEDIATE = 0.8
local DEFAULT_AGAIN = 0.9

local function wholeZone(player, zone)
  local ids = player:getCardIds(zone)
  if #ids == 0 then return false end
  for _, id in ipairs(ids) do
    if player:prohibitDiscard(id) then return false end
  end
  return true
end

local function adjacentFriends(ai, present)
  local seats = table.filter(ai.room.players, function(p) return table.contains(present, p) end)
  if #seats <= 1 then return 0 end
  local seat = table.indexOf(seats, ai.player)
  local left, right = seats[(seat - 2) % #seats + 1], seats[seat % #seats + 1]
  return (ai:isFriend(left) and 1 or 0) + (right ~= left and ai:isFriend(right) and 1 or 0)
end

local function infoFor(board, skill)
  local info = board.infos[skill]
  if not info then
    info = { self = 0, friendCopies = 0, enemyCopies = 0, friendHolders = 0, enemyHolders = 0,
      holderCount = 0, friendSupport = 0, friendSlashes = 0 }
    board.infos[skill] = info
  end
  return info
end

--- 本回合实际使用过的牌数（宿卫中军的 X，按真实 UseCard 历史）。
local function usedThisTurn(room, player)
  local logic = room and room.logic
  if logic == nil then return 0 end
  return #logic:getEventsOfScope(GameEvent.UseCard, math.huge, function(event)
    return event.data ~= nil and event.data.from == player
  end, Player.HistoryTurn)
end

--- 一次 best 内共用的局面。公开实例按角色汇总一次，候选只读 skill 摘要。
local function scan(ai)
  local player, room = ai.player, ai.room
  local b = {
    player = player,
    present = room:getPresentPlayers(),
    ai = ai,
    infos = {},
    limited = {},
    friends = {},
    enemies = {},
    damage = Health.damage(ai, 1),
    card = Income.unknown(ai, player),
    heal = Health.recoveryUnit(ai),
  }

  for _, p in ipairs(b.present) do
    local friend, enemy = ai:isFriend(p), ai:isEnemy(p)
    if p ~= player and friend then table.insert(b.friends, p) end
    if enemy then table.insert(b.enemies, p) end
    local counts = {}
    for _, entry in ipairs(R.publicInstances(p)) do
      local count = entry.count
      counts[entry.skill] = count
      local info = infoFor(b, entry.skill)
      info.holderCount = info.holderCount + 1
      if p == player then
        info.self = count
      elseif friend then
        info.friendCopies = info.friendCopies + count
        info.friendHolders = info.friendHolders + 1
        local hand = p:getHandcardNum()
        info.friendSupport = info.friendSupport + math.min(count, (hand + #p:getCardIds("e")) // 2)
        info.friendSlashes = info.friendSlashes + math.min(count, hand * 0.25)
      elseif enemy then
        info.enemyCopies = info.enemyCopies + count
        info.enemyHolders = info.enemyHolders + 1
      end
    end

    local record = { unused = 0, usedThisTurn = 0, usedGame = 0 }
    for _, name in ipairs(p:getSkillNameList()) do
      local skill = Fk.skills[name]
      if skill ~= nil and skill:hasTag(Skill.Limited, false)
        and (p == player or p:hasShownSkill(name)) then
        local total = counts[name] or 0
        local unused, used
        if Bian.isLimitedRetinueSkill(name) and total > 0 then
          local uses = p:getTableMark(Bian.LIMITED_RETINUE_MARK)[name] or {}
          local spent = #table.filter(uses, function(n) return n > 0 end)
          unused = math.max(0, total - spent)
          used = math.min(total, spent)
        else
          local spent = Limited.hasUsed(p, name)
          unused = spent and 0 or 1
          used = spent and 1 or 0
        end
        record.unused = record.unused + unused
        record.usedGame = record.usedGame + used
      end
    end
    record.usedThisTurn = #Jin.limitedUsedThisTurn(p)
    b.limited[p.id] = record
  end

  local hand = player:getCardIds("h")
  b.hand = #hand
  b.equip = #player:getCardIds("e")
  b.slash, b.jink, b.damageCards, b.discardable = 0, 0, 0, 0
  b.xianzhenPay, b.wholeZones = false, 0
  for _, id in ipairs(hand) do
    local card = Fk:getCardById(id)
    if card ~= nil then
      local usable = not player:prohibitUse(card)
      if usable and card.trueName == "slash" then b.slash = b.slash + 1 end
      if usable and card.trueName == "jink" then b.jink = b.jink + 1 end
      if usable and Adaptation.isDamageCard(card) then b.damageCards = b.damageCards + 1 end
      local discardable = not player:prohibitDiscard(id)
      if discardable then b.discardable = b.discardable + 1 end
      if discardable and (card.trueName == "peach" or card.trueName == "analeptic" or card.type == Card.TypeEquip) then b.xianzhenPay = true end
    end
  end
  local spendableEquip = 0
  for _, id in ipairs(player:getCardIds("e")) do
    if not player:prohibitDiscard(id) then
      spendableEquip = spendableEquip + 1
      b.xianzhenPay = true
    end
  end
  b.spendable = b.discardable + spendableEquip
  if wholeZone(player, "h") then b.wholeZones = b.wholeZones + 1 end
  if wholeZone(player, "e") then b.wholeZones = b.wholeZones + 1 end
  if wholeZone(player, "j") then b.wholeZones = b.wholeZones + 1 end

  b.woundedAllies = player.hp < player.maxHp and 1 or 0
  for _, p in ipairs(b.friends) do
    if p.hp < p.maxHp then b.woundedAllies = b.woundedAllies + 1 end
  end
  b.adjacentFriends = adjacentFriends(ai, b.present)
  b.usedThisTurn = usedThisTurn(room, player)
  return b
end

local function fuxinValue(b)
  local value = 0.4
  local function add(record)
    if record == nil then return end
    if record.unused > 0 then value = value + b.card * 0.35 end
    if record.usedThisTurn > 0 then value = value + b.damage * 0.25 end
  end
  add(b.limited[b.player.id])
  for _, p in ipairs(b.friends) do add(b.limited[p.id]) end
  return value
end

local function feixiongValue(b)
  local best = 0
  local slash, snatch = Fk:cloneCard("qiao__slash"), Fk:cloneCard("qiao__snatch")
  for _, p in ipairs(b.enemies) do
    if p.hp == b.player.hp then
      local value = 0
      if not b.player:prohibitUse(slash) and not b.player:isProhibited(p, slash) then
        value = Cards.attackValue(b.ai, slash, p) or 0
      end
      if not b.player:prohibitUse(snatch) and not b.player:isProhibited(p, snatch) then
        local _, gain = Removal.pick(b.ai, p, "hej", true)
        value = value + (gain or 0)
      end
      best = math.max(best, value)
    end
  end
  return 0.4 + IMMEDIATE * best
end

local function lujiangValue(b, info)
  -- 手牌少于装备时补牌，补牌张数直接按公开装备/手牌差计；只有手牌多于
  -- 装备时才需要弃牌，弃牌越多净收益越低。X 按 distinct holder 计；新持有
  -- 者使 X+1，已有持有者也各多一次调整机会，按 holder 数给小额增量。
  local holders = info.holderCount + (info.self == 0 and 1 or 0)
  local draw = math.max(0, b.equip - b.hand)
  local discard = math.max(0, b.hand - b.equip)
  local value = 0.4
  if draw > 0 then value = value + draw * b.card * 0.5 end
  if discard > 0 then
    value = value + b.damage * 0.15 - discard * b.card * 0.35
  end
  value = value + b.card * 0.1 * math.min(2, math.max(0, holders - 1))
  if info.self == 0 then value = value + b.card * 0.1 * (info.friendCopies - info.enemyCopies) end
  return value
end

local function danyangValue(b, info)
  -- 新持有者自己成为目标，使已有友方/敌方实例各多一次对“我”抽牌机会；
  -- 同时新实例可在自己使用牌时对已有 distinct holder 抽牌。友方为正，
  -- 敌方为负；抽牌按独立实例计。
  local value = 0.4
  value = value + b.card * 0.35 * math.min(2, info.holderCount)
  if info.self == 0 then value = value + b.card * 0.35 * (info.friendCopies - info.enemyCopies) end
  return value
end

local function hubaoqiValue(b, info)
  -- 每回合只有一个触发事件，所有持有者各按自己的实例响应同一目标。
  -- 新增持有者可带来第一次单体杀，已有持有者的额外实例只增加追击机会。
  local ready = math.min(1, (b.slash + 0.5) / (1 + info.self))
  local friendlyOpener = (1 + info.friendHolders) / (1 + info.friendHolders + info.enemyHolders)
  local follow = ready * friendlyOpener
  if info.self == 0 then
    follow = follow + math.min(1, b.slash / 2) * math.min(2, info.friendSlashes)
  end
  return (b.damage + b.card) * CHANCE * follow
end

local function wunanValue(b, info)
  -- 新持有者的伤害牌可由自己或已有友方实例弃牌支援；已有友方持有者的
  -- 伤害牌本来可由其自身实例支援，新持有者只在 distinct holder 层面提供
  -- 额外弃牌来源。敌方持有者已有机会让自己的伤害牌不可响应，不当作收益。
  local support = (b.spendable >= 2 and 1 or 0) + info.friendSupport
  local cards = math.min(2, b.damageCards)
  local value = b.damage * 0.3 * cards * (support > 0 and 1 or 0.25)
  if b.spendable >= 2 then
    value = value + b.damage * 0.1 * math.min(2, info.friendHolders)
  end
  value = value - b.damage * 0.05 * math.min(2, info.enemyHolders)
    - b.damage * 0.05 * math.min(2, info.enemyCopies)
  return value
end

local SPECS = {
  -- 穆顺（限一）：弃牌后取得其中一张，下一次弃牌失去体力。
  ["qiao_heg__retinue_mushun"] = {
    value = function(b)
      local outlet = math.min(2, b.discardable / 2)
      local risk = b.player.hp <= 2 and b.damage * 0.15 or b.damage * 0.05
      return math.max(0, b.card * (0.35 + 0.35 * outlet) - risk
        + b.card * 0.05 * math.min(2, #b.enemies))
    end,
  },
  -- 西园军：同势力出牌阶段开始，公开并封锁一张手牌。
  ["qiao_heg__retinue_xiyuanjun"] = {
    value = function(b) return b.card * 0.35 * (#b.friends + 1) end,
  },
  -- 并州狼骑：令一名其他角色视为对自己使用【决斗】。
  ["qiao_heg__retinue_bingzhou_langqi"] = {
    value = function(b)
      local value = 0.5 + b.damage * 0.15 * math.min(3, b.slash)
      if b.player.hp <= 1 then value = value - b.damage * 0.1 end
      return value
    end,
  },
  -- 虎卫军：每回合结束，造成和受到的伤害和大于 1 时移动场上一张牌。
  ["qiao_heg__retinue_huweijun"] = {
    value = function(b)
      return (Board.worthMoving(b.ai) and b.card or b.card * 0.15)
        + b.damage * 0.1 * math.min(2, b.damageCards)
    end,
  },
  -- 牛金（限一）：同势力回合结束，每类别至多使用一张牌。
  ["qiao_heg__retinue_niujin"] = {
    value = function(b)
      local value = b.card * 0.45 * math.min(3, #b.friends + 1)
      if b.hand == 0 then value = value * 0.5 end
      return value
    end,
  },
  -- 周仓（限一）：使用【杀】后转交此【杀】或【闪】，红牌可再出【杀】。
  ["qiao_heg__retinue_zhoucang"] = {
    value = function(b)
      return b.card * 0.25 + b.damage * 0.2 * math.min(2, b.slash)
    end,
  },
  -- 白马义从：使用或打出【闪】时获得对方一张牌。
  ["qiao_heg__retinue_baima_yicong"] = {
    value = function(b)
      return b.card * 0.5 + b.card * 0.3 * math.min(2, b.jink)
    end,
  },
  -- 西凉精骑：结束阶段使用【杀】；目标攻击范围内没有自己时弃一张牌。
  ["qiao_heg__retinue_xiliang_jingqi"] = {
    value = function(b)
      return b.damage * 0.25 * math.min(3, b.slash)
        + b.card * 0.15 * math.min(2, #b.enemies)
    end,
  },
  -- 象兵：使用【杀】后对受伤目标视为【南蛮】；受火伤后对相邻角色视为【杀】。
  ["qiao_heg__retinue_xiangbing"] = {
    value = function(b)
      return b.damage * 0.5 + b.damage * 0.15 * math.min(3, b.slash)
        - b.damage * 0.35 * b.adjacentFriends
    end,
  },
  -- 锦帆军：弃牌后弃同色牌摸两张；每回合每颜色限一次。
  ["qiao_heg__retinue_jinfanjun"] = {
    value = function(b)
      return b.card * 0.5 + b.card * 0.1 * math.min(2, math.floor(b.spendable / 3))
    end,
  },
  -- 曲阿小将（限一）：每回合一次，对前后两张牌的重合目标各造成 1 点伤害。
  ["qiao_heg__retinue_quaxiaojiang"] = {
    value = function(b)
      return b.damage * (0.15 * math.min(2, b.damageCards)
        + 0.1 * math.min(2, #b.enemies))
    end,
  },
  -- 黄巾雷使：每回合首次非手牌伤害，弃手牌判定；黑加伤、红给来源判定牌。
  ["qiao_heg__retinue_huangjin_leishi"] = {
    value = function(b)
      local payable = math.min(1, b.discardable / 2)
      local expected = math.max(0, b.damage * 0.3 - b.card * 0.2)
      return expected * payable + b.card * 0.05 * math.min(2, #b.enemies)
    end,
  },
  -- 腹心死士：同势力回合结束，按公开限定技的未用/本回合已用分支结算。
  ["qiao_heg__retinue_fuxin_sishi"] = {
    value = fuxinValue,
  },
  -- 文虎（限一）：出牌阶段限一次，弃完整区域换目标上限为区域数的【决斗】。
  ["qiao_heg__retinue_wenhu"] = {
    value = function(b)
      return b.damage * 0.4 + b.damage * 0.15 * math.min(2, math.max(0, b.wholeZones - 1))
        - b.card * 0.1 * math.min(2, b.hand)
    end,
  },
  -- 青州精锐：令手牌数最小角色弃一张手牌或受 1 点伤害。
  ["qiao_heg__retinue_qingzhou_jingrui"] = {
    value = function(b)
      local least = math.huge
      for _, p in ipairs(b.present) do least = math.min(least, p:getHandcardNum()) end
      local target = table.find(b.enemies, function(p) return p:getHandcardNum() == least end)
      return 0.5 + (target and (least == 0 and b.damage or b.card) * IMMEDIATE or 0)
    end,
  },
  -- 庐江上甲：补牌到装备数，或弃牌到装备数并令本阶段【杀】次数 +1。
  ["qiao_heg__retinue_lujiang_shangjia"] = {
    again = 0.5,
    value = lujiangValue,
  },
  -- 八阵兵：轮次技，出牌阶段开始视为使用【调虎离山】。
  ["qiao_heg__retinue_bazhenbing"] = {
    value = function(b)
      local danger = table.find(b.friends, function(p) return p.hp + p.shield <= 2 end)
      local area = table.find(b.player:getHandlyIds(), function(id)
        local name = Fk:getCardById(id).trueName
        return name == "savage_assault" or name == "archery_attack"
      end)
      return b.damage * (0.2 + (danger and #b.enemies > 0 and 0.4 or 0) + (area and #b.friends > 0 and 0.3 or 0))
    end,
  },
  -- 无当飞军：使用【杀】造成伤害时防止下一次回复，未触发则回合末弃牌。
  ["qiao_heg__retinue_wudang_feijun"] = {
    value = function(b)
      local rich = 0
      for _, p in ipairs(b.enemies) do
        if p:getHandcardNum() + #p:getCardIds("e") + #p:getCardIds("j") > 0 then
          rich = rich + 1
        end
      end
      return b.damage * 0.2 * math.min(2, b.slash)
        + b.card * 0.1 * math.min(2, rich)
    end,
  },
  -- 胡车儿（限一）：轮次技，取得相互攻击范围内角色的装备且可使用。
  ["qiao_heg__retinue_hucheer"] = {
    value = function(b)
      local armed = 0
      for _, p in ipairs(b.enemies) do
        if #p:getCardIds("e") > 0 and b.player:inMyAttackRange(p) and p:inMyAttackRange(b.player) then armed = armed + 1 end
      end
      return b.card * 0.4 + b.card * 0.1 * math.min(3, armed)
    end,
  },
  -- 飞熊军：限定技，体力相同的其他角色依次承受【顺手牵羊】和【杀】。
  ["qiao_heg__retinue_feixiongjun"] = {
    value = feixiongValue,
  },
  -- 丹阳青巾：使用牌指定持有者为目标后摸一张；每回合每角色每实例一次。
  ["qiao_heg__retinue_danyang_qingjin"] = {
    again = 0.8,
    value = danyangValue,
  },
  -- 宿卫中军：其他势力回合结束，判定 X 次，每颜色视为对其使用【杀】。
  ["qiao_heg__retinue_suwei_zhongjun"] = {
    value = function(b)
      -- X 张判定牌的不同颜色数最多为二；每色各半时的期望为 2(1-2^-X)。
      return b.damage * CHANCE * 2 * (1 - 0.5 ^ b.usedThisTurn)
        + b.card * 0.05 * math.min(2, #b.enemies)
    end,
  },
  -- 陷阵营：使用【杀】造成伤害时弃桃/酒/装备牌令伤害 +1。
  ["qiao_heg__retinue_xianzhenying"] = {
    value = function(b)
      local value = (b.damage - b.card * 0.5) * 0.4
      return b.xianzhenPay and value or value * 0.4
    end,
  },
  -- 虎豹骑：每回合首个持有者使用的单体【杀】结算后，可追一刀并摸一张。
  ["qiao_heg__retinue_hubaoqi"] = {
    again = 0.8,
    value = hubaoqiValue,
  },
  -- 解烦卫：限定技，弃两张牌回复 1 点并复原限定技/出牌阶段限一次技能。
  ["qiao_heg__retinue_jiefanwei"] = {
    value = function(b)
      local value = b.heal * 0.5 + b.card * 0.2
        + b.heal * 0.2 * math.min(2, b.woundedAllies)
      for _, p in ipairs(b.friends) do
        local record = b.limited[p.id]
        if record and (record.usedGame > 0 or record.usedThisTurn > 0) then
          value = value + b.card * 0.4
          break
        end
      end
      if b.spendable < 2 then value = value * 0.5 end
      return value
    end,
  },
  -- 无难军：每回合限一次，持有者使用伤害牌时可弃 X 张牌使其不可响应。
  ["qiao_heg__retinue_wunan_jun"] = {
    again = 0.8,
    value = wunanValue,
  },
}

local function scoreOne(b, spec, info)
  local value = spec.value(b, info)
  if info.self > 0 then value = value * (spec.again or DEFAULT_AGAIN) end
  return math.max(0, math.min(value, MAX_SCORE))
end

--- 从真实请求的候选翼从 ID 中选出边际价值最高者。
--- @param ai table 机器人实例，需提供 player、room、isFriend、isEnemy
--- @param candidates string[] 请求给出的翼从兵种武将 ID（只应含当前合法候选）
--- @return string? general 最优兵种 ID；空列表时 nil
--- @return number score 非负分；空列表时为 0
function M.best(ai, candidates)
  if ai == nil or ai.player == nil or ai.room == nil then return nil, 0 end
  if type(candidates) ~= "table" or #candidates == 0 then return nil, 0 end

  local b = scan(ai)
  local bestId, bestScore
  for _, general in ipairs(candidates) do
    if type(general) == "string" and C.isRetinue(general) then
      local spec = SPECS[general]
      local skill = Sources.skillFor(general)
      if spec ~= nil and skill ~= nil then
        local score = scoreOne(b, spec, infoFor(b, skill))
        if bestScore == nil or score > bestScore then
          bestId, bestScore = general, score
        end
      end
    end
  end
  if bestId == nil then return nil, 0 end
  return bestId, bestScore
end

return M
