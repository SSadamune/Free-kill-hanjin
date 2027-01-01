-- 翼从选择估值：统领移将前预测与真实选翼从请求共用。
--
-- 只读取公开局面、己方手牌/装备/技能、公开翼从实例摘要和公开限定技状态。
-- 收益单位复用现有估值：伤害用 health_value，牌差用 card_income，回复用
-- health_value。取得一份翼从后，按这笔收益还能兑现多少次折算：
--   * 每回合/每轮可重复的，按未来约两个回合/轮次计；友方回合按存活盟友递减；
--   * 限定技只按一次结算，不乘未来回合；
--   * 限一只是本局的取得资格，不是限定技；已取得的持续效果仍按可重复计；
--   * 由【杀】/【闪】/弃牌等资源触发的，按当前可见资源与付费能力折减。
-- 即时收益和未来可兑现收益用同一分值尺度。通常一个持续主要技约 2.4 张
-- 未知牌（7 分上下），强翼从可以更高；低收益或当前没有机会时自然趋近 0，
-- 不另加保底。同名多份按 effective 次线性累计，避免无限叠加；不再用统一
-- 的 9.5 分硬截断，较高收益之间仍能区分。

local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Sources = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Standard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.standard_retinue"
local Jin = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_resources"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local Limited = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.limited_skill_uses"
local Bian = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.bian_common"

local M = {}

-- 一次可选时机的兑现率；高价值即时效果另用 IMMEDIATE。
local CHANCE = 0.5
local IMMEDIATE = 0.85
local SELF_TURN = 1.8
local ROUND = 1.5
local DEFAULT_AGAIN = 0.85

--- 次线性累计：前三个实例按原值，之后按对数增长。既保留同名多份的差异，
--- 又避免把“可以无限发牌”直接当成线性收益。
local function effective(count)
  count = math.max(0, count)
  if count <= 3 then return count end
  return 3 + math.log(count - 2)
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
    info = { self = 0, friendHolders = 0, enemyHolders = 0,
      holderCount = 0, friendSupport = 0, friendSlashes = 0, holders = {} }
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
    current = room.current,
    present = room:getPresentPlayers(),
    ai = ai,
    infos = {},
    limited = {},
    friends = {},
    enemies = {},
    damage = Health.damage(ai, 1),
    card = Income.unknown(ai, player),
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
      info.holders[p] = count
      info.holderCount = info.holderCount + 1
      if p == player then
        info.self = count
      elseif friend then
        info.friendHolders = info.friendHolders + 1
        local hand = p:getHandcardNum()
        info.friendSupport = info.friendSupport + math.min(count, (hand + #p:getCardIds("e")) // 2)
        info.friendSlashes = info.friendSlashes + math.min(count, hand * 0.25)
      elseif enemy then
        info.enemyHolders = info.enemyHolders + 1
      end
    end

    local record = { unused = 0, usedThisTurn = 0 }
    for _, name in ipairs(p:getSkillNameList()) do
      local skill = Fk.skills[name]
      if skill ~= nil and skill:hasTag(Skill.Limited, false)
        and (p == player or p:hasShownSkill(name)) then
        local total = counts[name] or 0
        local unused
        if Bian.isLimitedRetinueSkill(name) and total > 0 then
          local uses = p:getTableMark(Bian.LIMITED_RETINUE_MARK)[name] or {}
          local spent = #table.filter(uses, function(n) return n > 0 end)
          unused = math.max(0, total - spent)
        else
          local spent = Limited.hasUsed(p, name)
          unused = spent and 0 or 1
        end
        record.unused = record.unused + unused
      end
    end
    record.usedThisTurn = #Jin.limitedUsedThisTurn(p)
    b.limited[p.id] = record
  end

  local hand = player:getCardIds("h")
  b.slash, b.jink, b.damageCards, b.discardable = 0, 0, 0, 0
  b.xianzhenPay = false
  local activeTypes = {}
  for _, id in ipairs(hand) do
    local card = Fk:getCardById(id)
    if card ~= nil then
      local usable = not player:prohibitUse(card)
      if usable and not card.is_passive and (card.trueName ~= "peach" or player:isWounded()) then
        table.insertIfNeed(activeTypes, card.type)
      end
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
  b.activeTypes = #activeTypes
  b.adjacentFriends = adjacentFriends(ai, b.present)
  b.usedThisTurn = usedThisTurn(room, player)
  return b
end

local function fuxinValue(b)
  local draws, slashes = 0, 0
  local function add(record)
    if record == nil then return end
    if record.unused > 0 then draws = draws + 1 end
    if record.usedThisTurn > 0 then slashes = slashes + 1 end
  end
  add(b.limited[b.player.id])
  for _, p in ipairs(b.friends) do add(b.limited[p.id]) end
  return b.card * 0.55 * effective(math.min(3, draws))
    + b.damage * 0.6 * effective(math.min(3, slashes))
end

local function feixiongValue(b)
  local slash, snatch = Fk:cloneCard("ziqiao__slash"), Fk:cloneCard("ziqiao__snatch")
  local function targetValue(p)
    local value = 0
    if not b.player:prohibitUse(snatch) and not b.player:isProhibited(p, snatch) then
      local _, gain = Removal.pick(b.ai, p, "hej", true)
      value = value + (gain or 0)
    end
    if not b.player:prohibitUse(slash) and not b.player:isProhibited(p, slash) then
      value = value + (Cards.attackValue(b.ai, slash, p) or 0)
    end
    return value
  end
  local best = 0
  for _, p in ipairs(b.enemies) do
    if p.hp == b.player.hp then best = math.max(best, targetValue(p)) end
  end
  return IMMEDIATE * best
end

local function lujiangValue(b, info)
  local function adjustment(p)
    local hand, equip = p:getHandcardNum(), #p:getCardIds("e")
    if equip >= hand then return (equip - hand) * Income.unknown(b.ai, p) end
    local slash = p == b.player and b.slash or hand * 0.25
    local extraAttack = math.min(1, slash, equip) * b.damage * 0.6
    return math.max(0, extraAttack - (hand - equip) * b.card * 0.45)
  end
  -- 再次使用前须先改变手牌或装备。新持有者也让其他每个实例多一次额度。
  local newHolder = info.self == 0
  local holders = info.holderCount + (newHolder and 1 or 0)
  local repeats = 0.35
  local value = adjustment(b.player) * ((newHolder and 1 or repeats) + repeats * effective(holders - 1))
  if newHolder then
    for p, copies in pairs(info.holders) do
      local sign = b.ai:isFriend(p) and 1 or (b.ai:isEnemy(p) and -1 or 0)
      value = value + sign * repeats * effective(copies) * adjustment(p)
    end
  end
  return value
end

local function danyangValue(b, info)
  -- 新实例按不同目标摸牌（含自己）。自己首次取得时，场上已有实例才
  -- 多一个目标；每张牌按实际摸牌者的过牌能力、手牌区和行动次序计价。
  local targets = info.holderCount + (info.self == 0 and 1 or 0)
  local value = effective(targets) * b.card
  if info.self == 0 then
    for p, copies in pairs(info.holders) do
      local sign = b.ai:isFriend(p) and 1 or (b.ai:isEnemy(p) and -1 or 0)
      value = value + sign * effective(copies) * Income.unknown(b.ai, p)
    end
  end
  return value * 0.55 * SELF_TURN
end

local function hubaoqiValue(b, info)
  -- All holders can follow the same opening Slash. A new holder can
  -- also provide an opening for allies who have a Slash to spare.
  local friendlyOpeners = 1 + info.friendHolders
  local opener = friendlyOpeners / (friendlyOpeners + info.enemyHolders)
  local ready = math.min(1, (b.slash + 0.5) / (1 + info.self))
  local follow = ready * opener
  if info.self == 0 then
    follow = follow + math.min(1, b.slash / 2) * math.min(2, info.friendSlashes)
  end
  return (b.damage + b.card) * 0.7 * follow
end

local function wunanValue(b, info)
  -- 自己新增一次支援也可以用于队友已有的伤害牌。只有新持有者才会为
  -- 队友现有的支援次数另添一个可用伤害牌的人。
  local selfPay = b.spendable >= 2 and 1 or 0
  local chances = selfPay * math.min(1, b.damageCards + info.friendSlashes)
  if info.self == 0 then
    chances = chances + math.min(info.friendSupport, b.damageCards, 2)
  end
  return math.max(0, b.damage * 0.85 - b.card * 0.8) * chances * SELF_TURN
end

local function jiefanweiValue(b)
  if b.spendable < 2 then return 0 end
  local skill = Fk.skill_skels["ziqiao__retinue_skill_jiefanwei"]
  local best = 0
  for _, p in ipairs(b.present) do
    if p:isWounded() and b.ai:isFriend(p) then
      local scope = p == b.player and Player.HistoryPhase or Player.HistoryGame
      local refresh = table.find(skill.ziqiaoRefreshOptions(p, scope), function(name)
        return p == b.player or p:hasShownSkill(name)
      end)
      local gain = Health.recovery(b.ai, p, 1) + (refresh and 3 or 0)
      if refresh or p.hp <= 2 then best = math.max(best, gain) end
    end
  end
  if best <= 0 then return 0 end
  local prices = {}
  for _, id in ipairs(b.player:getCardIds("he")) do
    if not b.player:prohibitDiscard(id) then table.insert(prices, Cost.value(b.ai, id)) end
  end
  table.sort(prices)
  return IMMEDIATE * math.max(0, best - prices[1] - prices[2])
end

local SPECS = {
  -- 穆顺（限一）：弃牌后取得其中一张，下一次弃牌失去体力。限一只限制取得，
  -- 取得后的每回合机会仍按可重复计。
  ["ziqiao_heg__retinue_mushun"] = {
    value = function(b)
      local outlet = math.min(2, b.discardable / 2)
      local gain = b.card * (0.4 + 0.35 * outlet) * SELF_TURN
      local risk = b.damage * (b.player.hp <= 2 and 0.25 or 0.08)
      return math.max(0, gain - risk)
    end,
  },
  -- 西园军：同势力出牌阶段开始，公开并封锁一张手牌。每个友方回合各一次，
  -- 按存活友方回合数计；多份实例各自提供一次机会。
  ["ziqiao_heg__retinue_xiyuanjun"] = {
    value = function(b)
      local turns = math.min(4, 1 + effective(#b.friends))
      local target = table.find(b.enemies, function(p) return not p:isKongcheng() end)
      return b.card * 0.55 * turns * (target and 1 or 0.3)
    end,
  },
  -- 并州狼骑：出牌阶段限一次，令一名其他角色视为对自己使用【决斗】。
  ["ziqiao_heg__retinue_bingzhou_langqi"] = {
    value = function(b)
      if #b.enemies == 0 then return 0 end
      local best = 0
      for _, p in ipairs(b.enemies) do best = math.max(best, Standard.duelValue(b.ai, p, true) or 0) end
      -- 以后摸到【杀】仍有价值；反向决斗要由自己先出【杀】。
      return 0.65 * best + (SELF_TURN - 1) * math.max(best * 0.5, b.damage * 0.25)
    end,
  },
  -- 虎卫军：每回合结束，造成和受到的伤害和大于 1 时移动场上一张牌。
  ["ziqiao_heg__retinue_huweijun"] = {
    value = function(b)
      local move = Board.worthMoving(b.ai) and 1 or 0.25
      local value = b.card * 0.8 * move * SELF_TURN
      value = value + b.damage * 0.15 * math.min(2, b.damageCards)
      return value
    end,
  },
  -- 牛金（限一）：同势力回合结束，每类别至多使用一张牌。限一不折成一次；
  -- 每个同势力回合结束都是新机会，按存活友方回合数计。
  ["ziqiao_heg__retinue_niujin"] = {
    value = function(b)
      local turns = math.min(4, 1 + effective(#b.friends))
      local ready = math.min(1, b.activeTypes / 2)
      local kill = b.slash > 0 and table.find(b.enemies, function(p) return p.hp + p.shield <= 2 end)
      return b.card * 0.8 * turns * (0.3 + 0.7 * ready) + (kill and b.damage * 0.35 or 0)
    end,
  },
  -- 周仓（限一）：使用【杀】后转交此【杀】或【闪】，红牌可再出【杀】。
  ["ziqiao_heg__retinue_zhoucang"] = {
    value = function(b)
      local slash = math.min(2, b.slash + 0.5)
      local value = b.card * 0.5 * SELF_TURN * (0.5 + slash)
      value = value + b.damage * 0.35 * slash
      if b.slash == 0 then value = value * 0.5 end
      return value
    end,
  },
  -- 白马义从：使用或打出【闪】时获得对方一张牌。
  ["ziqiao_heg__retinue_baima_yicong"] = {
    value = function(b)
      local jink = math.min(2, b.jink)
      return b.card * 0.55 * (0.6 + jink)
    end,
  },
  -- 西凉精骑：结束阶段使用【杀】；目标攻击范围内没有自己时弃一张牌。
  ["ziqiao_heg__retinue_xiliang_jingqi"] = {
    value = function(b)
      local slash = math.min(2, b.slash + 0.5)
      local value = b.damage * 0.35 * slash * SELF_TURN
      value = value + b.card * 0.3 * math.min(2, #b.enemies)
      if b.slash == 0 then value = value * 0.4 end
      return value
    end,
  },
  -- 象兵：使用【杀】后对受伤目标视为【南蛮】；受火伤后对相邻角色视为【杀】。
  ["ziqiao_heg__retinue_xiangbing"] = {
    value = function(b)
      local slash = math.min(2, b.slash + 0.5)
      local value = b.damage * 0.7 * (0.6 + 0.4 * slash)
      value = value - b.damage * 0.45 * b.adjacentFriends
      return math.max(0, value)
    end,
  },
  -- 锦帆军：弃牌后弃同色牌摸两张；每回合每颜色限一次。净收益按一张牌计，
  -- 再按可支付的同色牌与未来回合折减。
  ["ziqiao_heg__retinue_jinfanjun"] = {
    value = function(b)
      local pay = math.min(1, b.spendable / 3)
      return b.card * 1.5 * (0.6 + 0.4 * pay)
    end,
  },
  -- 曲阿小将（限一）：每回合一次，对前后两张牌的重合目标各造成 1 点伤害。
  ["ziqiao_heg__retinue_quaxiaojiang"] = {
    value = function(b)
      local cards = math.min(2, b.damageCards + 0.5)
      local value = b.damage * 0.55 * SELF_TURN * (0.5 + 0.25 * cards)
      return value
    end,
  },
  -- 黄巾雷使：每回合首次非手牌伤害，弃手牌判定；黑加伤、红给来源判定牌。
  -- 每回合只有一个全桌时机；多份实例各自可支付，但共用同一伤害事件。
  ["ziqiao_heg__retinue_huangjin_leishi"] = {
    value = function(b)
      local payable = math.min(1, b.discardable / 2)
      local per = b.damage * 0.6 - b.card * 0.45
      if per <= 0 or payable <= 0 then return 0 end
      return per * SELF_TURN * payable
    end,
  },
  -- 腹心死士：同势力回合结束，按公开限定技的未用/本回合已用分支结算。
  ["ziqiao_heg__retinue_fuxin_sishi"] = {
    value = fuxinValue,
  },
  -- 文虎（限一）：出牌阶段限一次，弃完整区域换目标上限为区域数的【决斗】。
  ["ziqiao_heg__retinue_wenhu"] = {
    value = function(b)
      local _, net = Standard.wenhuOption(b.ai)
      return (net or 0) * SELF_TURN
    end,
  },
  -- 青州精锐：令手牌数最小角色弃一张手牌或受 1 点伤害。只有该角色是敌人
  -- 时才是收益；没有可影响的敌人时自然为 0。
  ["ziqiao_heg__retinue_qingzhou_jingrui"] = {
    value = function(b)
      local least = math.huge
      for _, p in ipairs(b.present) do least = math.min(least, p:getHandcardNum()) end
      local target = table.find(b.enemies, function(p) return p:getHandcardNum() == least end)
      if target == nil then return 0 end
      local value = (least == 0 and b.damage * 0.7 or b.card * 0.8) * SELF_TURN * IMMEDIATE
      return value
    end,
  },
  -- 庐江上甲：补牌到装备数，或弃牌到装备数并令本阶段【杀】次数 +1。
  ["ziqiao_heg__retinue_lujiang_shangjia"] = {
    value = lujiangValue,
  },
  -- 八阵兵：轮次技，出牌阶段开始视为使用【调虎离山】。每实例每轮一次。
  ["ziqiao_heg__retinue_bazhenbing"] = {
    value = function(b)
      local danger = table.find(b.friends, function(p) return p.hp + p.shield <= 2 end)
      local area = table.find(b.player:getHandlyIds(), function(id)
        local name = Fk:getCardById(id).trueName
        return name == "savage_assault" or name == "archery_attack"
      end)
      local value = 0
      if danger and #b.enemies > 0 then value = value + b.damage * 0.9 end
      if area and #b.friends > 0 then value = value + b.damage * 0.5 end
      return value * ROUND
    end,
  },
  -- 无当飞军：使用【杀】造成伤害时防止下一次回复，未触发则回合末弃牌。
  ["ziqiao_heg__retinue_wudang_feijun"] = {
    value = function(b)
      local slash = math.min(2, b.slash + 0.5)
      local rich = 0
      for _, p in ipairs(b.enemies) do
        if p:getHandcardNum() + #p:getCardIds("e") + #p:getCardIds("j") > 0 then
          rich = rich + 1
        end
      end
      local value = b.damage * 0.4 * slash + b.card * 0.15 * math.min(2, rich)
      if b.slash == 0 then value = value - b.card * 0.3 end
      return math.max(0, value)
    end,
  },
  -- 胡车儿（限一）：轮次技，取得相互攻击范围内角色的装备且可使用。
  ["ziqiao_heg__retinue_hucheer"] = {
    value = function(b)
      local armed = 0
      for _, p in ipairs(b.enemies) do
        if #p:getCardIds("e") > 0 and b.player:inMyAttackRange(p) and p:inMyAttackRange(b.player) then
          armed = armed + 1
        end
      end
      if armed == 0 then return 0 end
      local value = b.card * 1.1 * (0.6 + 0.2 * math.min(2, armed)) * ROUND
      return value
    end,
  },
  -- 飞熊军：每份限定技选一名等体力目标，对其依次使用【顺手牵羊】和【杀】。
  ["ziqiao_heg__retinue_feixiongjun"] = {
    again = 0.7,
    value = feixiongValue,
  },
  -- 丹阳青巾：使用牌指定持有者为目标后摸一张；每回合每角色每实例一次。
  ["ziqiao_heg__retinue_danyang_qingjin"] = {
    value = danyangValue,
  },
  -- 宿卫中军：其他势力回合结束，判定 X 次，每颜色视为对其使用【杀】。
  -- X 是持有者在该敌方回合实际使用的牌数。以后回合看手里可用的响应牌。
  ["ziqiao_heg__retinue_suwei_zhongjun"] = {
    value = function(b)
      if #b.enemies == 0 then return 0 end
      local used = b.ai:isEnemy(b.current) and b.usedThisTurn or 0
      local future = b.jink + math.min(1, b.slash) * 0.5
      -- X 张判定牌的不同颜色数最多为二；每色各半时的期望为 2(1-2^-X)。
      return b.damage * 2 * (IMMEDIATE * (1 - 0.5 ^ used) + CHANCE * (1 - 0.5 ^ future))
    end,
  },
  -- 陷阵营：使用【杀】造成伤害时弃桃/酒/装备牌令伤害 +1。
  ["ziqiao_heg__retinue_xianzhenying"] = {
    value = function(b)
      local slash = math.min(2, b.slash + 0.5)
      local pay = b.xianzhenPay and 1 or 0.25
      local value = (b.damage * 0.8 - b.card * 0.5) * slash * pay
      return math.max(0, value)
    end,
  },
  -- 虎豹骑：每回合首个持有者使用的单体【杀】结算后，可追一刀并摸一张。
  ["ziqiao_heg__retinue_hubaoqi"] = {
    value = hubaoqiValue,
  },
  -- 解烦卫：限定技，弃两张牌令一名角色回复 1 点并复原限定技/出牌阶段限一次技能。
  -- 限定技按一次结算；能复原已用限定技时才另计重置收益。
  ["ziqiao_heg__retinue_jiefanwei"] = {
    again = 0.7,
    value = jiefanweiValue,
  },
  -- 无难军：每回合限一次，持有者使用伤害牌时可弃 X 张牌使其不可响应。
  ["ziqiao_heg__retinue_wunan_jun"] = {
    value = wunanValue,
  },
  -- 白毦兵：可将一张普通锦囊牌当【杀】使用，命中后视为再使用该锦囊且目标 +X（X 为白毦兵数量）。
  ["ziqiao_heg__retinue_baierbing"] = {
    value = function(b, info)
      if #b.enemies == 0 then return 0 end
      local tricks = 0
      for _, id in ipairs(b.player:getCardIds("h")) do
        local c = Fk:getCardById(id)
        if c and c:isCommonTrick() then tricks = tricks + 1 end
      end
      local copies = effective(info.self + 1)
      return (b.damage * 0.7 + b.card * 0.4 * copies) * math.min(1.5, 0.5 + tricks * 0.5) * SELF_TURN
    end,
  },
}

local function scoreOne(b, spec, info, skill)
  local value = spec.value(b, info)
  if info.self > 0 and (not spec.again or #Bian.availableLimitedRetinues(b.player, skill) > 0) then
    value = value * (spec.again or DEFAULT_AGAIN)
  end
  return value
end

--- 从真实请求的候选翼从 ID 中选出边际价值最高者。
--- @param ai table 机器人实例，需提供 player、room、isFriend、isEnemy
--- @param candidates string[] 请求给出的翼从兵种武将 ID（只应含当前合法候选）
--- @return string? general 最优兵种 ID；空列表时 nil
--- @return number score 新增这一份对己方的净收益；空列表时为 0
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
        local score = scoreOne(b, spec, infoFor(b, skill), skill)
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
