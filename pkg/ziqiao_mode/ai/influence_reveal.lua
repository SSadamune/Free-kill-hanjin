-- 干扰与协作信号。已经能在触发时明置的技能，只计队友提前知道后能改变行动的部分。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local M = {}

local function hidden(q)
  return (q.general == "anjiang" and not q:prohibitReveal(false))
    or (q.deputyGeneral == "anjiang" and not q:prohibitReveal(true))
end

local function weak(q) return q.hp + q.shield <= 2 end
local function wounded(q) return Health.canRecover(q) end
local function armed(q) return #q:getCardIds("e") > 0 end
local function cards(q) return not q:isKongcheng() end
local function handLow(q) return q:getHandcardNum() == 1 end
local function many(q) return q:getHandcardNum() >= 3 end
local function dying(q) return q.hp + q.shield <= 1 end
local function ready(q) return q.faceup and not q:hasDelayedTrick("ziqiao__indulgence") end

local function scan(b)
  if b.signal then return b.signal end
  local s = { suits = {}, high = 0, attacks = {} }
  for _, id in ipairs(b.p:getCardIds("he")) do
    local c = Fk:getCardById(id)
    if not b.p:prohibitDiscard(id) then
      s.suits[c.suit] = true
      s.payment = true
    end
    if b.ai.room:getCardArea(id) == Card.PlayerHand then
      s.high = math.max(s.high, c.number)
      if c.is_damage_card then table.insert(s.attacks, c) end
      if c.trueName == "duel" then s.duel = true end
    end
  end
  function s.ally(test) return table.find(b.allies, test) ~= nil end
  function s.foe(test) return table.find(b.enemies, test) ~= nil end
  -- 确定有一名可配合的队友即有预告价值。不能据手牌数认定队友持有特定牌。
  function s.support(test, value)
    if not s.ally(test) then return 0 end
    return (value or 0.55) * math.min(1.5, 1 + (#b.allies - 1) * 0.25)
  end
  b.signal = s
  return s
end

local function huoshui(b, s)
  -- 同时会封住队友的暗将。不能用其他席位的暗将信息辨认可能被封的技能。
  local net = 0
  for _, q in ipairs(b.others) do
    if hidden(q) then
      if b.enemy[q] then net = net + 0.85
      elseif b.friend[q] then net = net - 0.65
      else net = net + 0.12 end
    end
  end
  if #s.attacks > 0 and net > 0 then net = net + 0.45 end
  -- 双亮敌人可在出牌阶段通过主动段暗置，届时再发动即可。
  return net
end

local function wansha(b, s)
  if #s.attacks == 0 or not ready(b.p) then return 0 end
  if not s.foe(function(q)
    return dying(q) and table.find(s.attacks, function(card)
      return b.p:canUseTo(card, q)
    end)
  end) then return 0 end
  -- 敌方仍有其他救援者才值得提前封桃。孤立目标可以等濒死再判断。
  return #b.enemies > 1 and 0.9 or 0
end

local function hongxun(b)
  local n = 0
  for _, q in ipairs(b.side) do
    if q:isWounded() then n = n + 0.65 end
    if q.chained then n = n + 0.8 end
  end
  return n
end

local function gongfen(b)
  local lost = 0
  for _, q in ipairs(b.side) do lost = lost + q:getLostHp() end
  return lost > #b.side and 0.8 * #b.allies or 0
end

local function shouxi(b, s)
  return s.support(function(q)
    return table.find(q:getCardIds("e"), function(id)
      return s.suits[(q:getVirtualEquip(id) or Fk:getCardById(id)).suit]
    end)
  end)
end

local function beikou(b, s)
  local used = b.p:getTableMark("ziqiao__skill_han015_2-used")
  local function one(q)
    return not table.contains(used, q.id) and (q.general == "anjiang") ~= (q.deputyGeneral == "anjiang") and hidden(q)
  end
  return (s.ally(one) and 0.7 or 0) + (s.foe(function(q)
    return one(q) and q:getHandcardNum() + #q:getCardIds("e") >= 2
  end) and 0.65 or 0)
end

local function zhengyi(b)
  local value = 0
  for _, q in ipairs(b.others) do
    if ready(q) and q:getHandcardNum() + 2 > q.maxHp then
      if b.friend[q] then value = value + 0.5
      elseif b.enemy[q] then value = value + 0.35 end
    end
  end
  return value
end

local function byHand(b, s)
  if s.high >= 11 then return s.support(cards, 0.6) end
  return 0
end

local function dyingAlly(b, s)
  return s.support(dying, 0.95) + s.support(weak, 0.2)
end

local function damageAid(b, s)
  return s.support(weak, 0.65) + 0.15 * #b.allies
end

local gains = {
  qun018_1 = huoshui, qun007_1 = wansha, han015_2 = beikou, han061_1 = zhengyi,
  wu081_1 = function(b) -- 冲虚再次明置时没有四张补牌
    local first = not SP.firstReveal.seen(b.ai.room, "ziqiao_heg__wu081")
    local need = math.max(0, b.p.hp + 1 - b.p:getHandcardNum())
    if need > 0 and (not first or need > 4 or b.p:isHandAreaSealed()) then return -1 end
    return first and 0.65 + math.min(4 - need, #b.allies) * 0.5 or 0
  end,
  wu081_2 = function(b, s) return s.support(cards, 0.45) end, -- 汇灵
  wu015a_2 = function(b, s) return s.support(function(q)
    return q:getHandcardNum() >= q:getMaxCards() + 2
  end, 0.7) end, -- 固政
  jinqun078_1 = function(b, s) -- 空吟，已有两件装备时须承担替换成本
    return #b.p:getCardIds("e") < 2 and (s.ally(armed) or s.foe(armed)) and 0.6 or 0
  end,
  han011_1 = function(b, s) return s.payment and wounded(b.p) and s.support(wounded) or 0 end,
  shuhan077_1 = function(b, s) return b.p.hp > 1 and s.support(dying, 0.85) or 0 end,
  qun012_1 = function(b, s) return s.payment and s.support(weak, 0.5) or 0 end,
  wu122_1 = function(b, s) -- 专行，避免向脆弱队友预告需要其承受的代价
    return cards(b.p) and #b.enemies > 0 and s.support(function(q) return not weak(q) end, 0.5) or 0
  end,
  -- 伪帝、避乱、浪迹改变公开的势力或距离判断。
  qun021_2 = function(b)
    if Quan.hasPhysicalJadeSeal(b.ai.room) then return 0 end
    return b.team > 0 and 0.75 or 0
  end,
  qunwu051_1 = function(b, s)
    return armed(b.p) and s.foe(function(q) return q:inMyAttackRange(b.p) end) and 0.75 or 0
  end,
  shu086_2 = function(b, s)
    return not b.slash and s.foe(function(q) return q:distanceTo(b.p) == 1 end) and 0.6 or 0
  end,
  qunwu254_2 = function(b, s) -- 恃力
    if s.high < 10 then return 0 end
    return s.support(cards, 0.55) - (s.foe(many) and s.high < 12 and 0.35 or 0)
  end,
  jin037_2 = function(b, s) -- 畜鸣
    return s.support(cards, 0.65) - (weak(b.p) and s.foe(ready) and 0.75 or 0)
  end,
  weiwu080_1 = function(b, s) -- 犷骜
    return b.p:getHandcardNum() % 2 == 0 and s.support(function(q)
      return q:inMyAttackRange(b.p)
    end) or 0
  end,
  jin012_2 = hongxun, shu039_2 = gongfen, han021_1 = shouxi,
  jin012_1 = function(b, s) return s.payment and s.foe(many) and 0.22 or 0 end, -- 慈威
  han050_2 = dyingAlly, wu024_1 = dyingAlly, wei044_2 = dyingAlly, shu017_2 = dyingAlly,
  wujin080_1 = function(b, s) return s.payment and damageAid(b, s) or 0 end, -- 屏江
  han022_2 = function(b, s) return damageAid(b, s) + 0.25 * #b.allies end, -- 安境
  wu020_1 = damageAid, -- 疑城
  jin043_3 = function(b, s) return #b.p:getPile(SP.TIAN_PILE) > 0 and damageAid(b, s) or 0 end,
  wei022_1 = function(b, s) return s.payment and s.support(armed) or 0 end, -- 挽危
  wei022_2 = function(b, s) return s.support(wounded, 0.55) end, -- 约俭
  wu018_1 = function(b, s) -- 弘缓
    return not b.p:isNude() and s.support(function(q) return #q:getCardIds("j") > 0 end, 0.9) or 0
  end,
  shu018b_2 = function(b, s) return s.support(handLow, 0.85) end, -- 守成
  han027_2 = function(b, s) return b.p.maxHp > 2 and s.support(handLow) or 0 end, -- 穷竭
  han064_1 = byHand, hanwu071_2 = function(b, s) return s.high >= 11 and dyingAlly(b, s) or 0 end,
  han028_2 = function(b, s) return s.payment and #b.side > 1 and s.foe(cards) and 0.5 or 0 end,
  qunwei066_2 = function(b, s) return s.support(ready, 0.55) end, -- 成略
  jin008_1 = function(b, s) return s.support(many, 0.6) end, -- 宜室
  shu037_1 = function(b, s) return s.support(many, 0.5) end, -- 寝情
  jin015_1 = function(b, s) return b.slash and #b.enemies > 0 and s.support(ready, 0.75) or 0 end,
  wu086_1 = function(b, s) return (b.slash or s.duel) and s.support(ready, 0.55) or 0 end,
  qun078_2 = function(b, s) -- 暗涌，优先有机会击杀且不会直接失去技能的局面
    return not weak(b.p) and s.foe(function(q) return weak(q) and hidden(q) end) and s.support(ready, 0.8) or 0
  end,
  wei077_1 = function(b, s) return #b.enemies > 0 and s.support(ready, 0.5) or 0 end,
  wei061_1 = function(b, s) return #b.enemies > 0 and s.support(many, 0.45) or 0 end,
  wei037_2 = function(b, s) return s.support(wounded, 0.44) end,
  jin019_2 = function(b, s) return wounded(b.p) and s.support(weak, 0.45) or 0 end,
  shu068_1 = function(b, s)
    return s.support(function(q) return math.min(5, q:getHandcardNum()) - b.p:getHandcardNum() >= 2 end, 0.45)
  end,
  hanjin058_1 = function(b, s) return s.support(ready, 0.55) - (s.foe(many) and 0.3 or 0) end,
  han055_1 = function(b, s) -- 厉治有强制失去体力的风险
    if weak(b.p) or s.ally(weak) then return -1 end
    return s.support(many, 0.45)
  end,
  wei084_1 = function(b) -- 望归，另一张仍暗置时保留原有失去体力选项
    return b.full and #b.allies >= 2 and 1.1 or 0
  end,
}

function M.covers(name)
  return gains[name:match("^ziqiao__skill_(.+)$")] ~= nil
end

function M.value(b, name)
  local gain = gains[name:match("^ziqiao__skill_(.+)$")]
  if gain then return gain(b, scan(b)) end
end

return M
