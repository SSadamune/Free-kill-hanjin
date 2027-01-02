-- 以普通牌为单位，只计早于下一次主动明置的增量。本人能等到发动的部分不重复计。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Placement = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mount_placement"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local M = {}

local function equipped(p, kind)
  return #p:getEquipments(kind) > 0
end

local function anguo(b)
  local value = 0
  for _, kind in ipairs({Card.SubtypeWeapon, Card.SubtypeArmor}) do
    local share = equipped(b.p, kind)
    if share then value = value + 0.85 end
    for _, ally in ipairs(b.allies) do
      if equipped(ally, kind) then value = value + 0.9
      elseif share then value = value + 0.75 end
    end
  end
  -- 队友下一次装备入栏就会生效。即使朱治本人空装备，也要让队友知道可以配合。
  return value + b.team * 0.8
end

local function bajia(b)
  local best = 0
  for _, to in ipairs(b.others) do
    if table.find(to:getCardIds("e"), function(id) return Placement.canPut(b.p, id) end) then
      local gain = b.friend[to] and -0.8 or (b.enemy[to] and 1 or 0)
      best = math.max(best, gain + #b.allies * 0.65 - (b.p.hp <= 1 and 0.9 or 0.3))
    end
  end
  return best
end

-- 不推断队友手牌的具体牌名、颜色或应变条目。
local function partners(b, predicate)
  return #table.filter(b.allies, predicate)
end

local gains = {
  wu037_1 = anguo,
  han043_1 = bajia,
  shu042_1 = function(b) -- 掠阵
    return 0.55 * b.team + (b.blackSlash and 0.8 or 0)
  end,
  shu042_2 = function(b) -- 翊善，留有手牌才有助战机会
    return not b.p:isKongcheng() and 0.15 * b.team or 0
  end,
  jin044_1 = function(b) -- 图国
    local n = 0
    for _, to in ipairs(b.others) do
      if b.enemy[to] and b.p:distanceTo(to) == 1 then
        n = n + partners(b, function(ally) return ally:distanceTo(to) > 1 end)
      end
    end
    return 0.6 * n + 0.45 * b.team
  end,
  wu022_1 = function(b) return 0.7 * b.team end, -- 调度
  han047_1 = function(b) -- 锋引
    for _, to in ipairs({b.p:getNextAlive(), b.p:getLastAlive()}) do
      if b.enemy[to] then
        return 0.55 * b.team + (b.slash and 0.55 or 0)
      end
    end
    return 0
  end,
  jin004_1 = function(b) return 0.65 * b.team end, -- 通法
  jin005_1 = function(b) return 0.65 * b.team end, -- 柔克
  wu027_2 = function(b) -- 醇义
    local n = partners(b, function(ally) return SP.totalHegMarks(ally) > 0 end)
    return n * 0.65 + (SP.totalHegMarks(b.p) > 0 and 0.45 or 0)
  end,
  han016b_2 = function(b) -- 皆兵
    return 0.65 * partners(b, function(ally) return ally:getHandcardNum() >= 2 end)
  end,
  shuhan058_1 = function(b) return 0.75 * b.team end, -- 赀累
  wei021a_2 = function(b) -- 代行
    for _, ally in ipairs(b.allies) do
      if Exchange.isLordGeneral(ally.general) then return 1 end
    end
    return 0.5
  end,
  jin016_1 = function(b) return 0.65 * b.team end, -- 复礼
  wei059_1 = function(b) return 0.55 * b.team end, -- 推演
  jin020_1 = function(b) return 0.55 * b.team end, -- 应政
  wei032_3 = function(b) return b.jink and 0.9 * b.team or 0 end, -- 屏御
  han029_1 = function(b) -- 卫宫
    return 0.6 * partners(b, function(ally) return not ally:isNude() end)
  end,
  han011_2 = function(b) -- 诀别
    return 0.18 * #b.allies + 0.85 * partners(b, function(ally) return ally.hp <= 2 end)
  end,
  jin040_2 = function(b) -- 凌夺，还要承担纯质对伤害牌的限制
    local n = partners(b, function(ally)
      return Exchange.isRevealed(ally, false) or Exchange.isRevealed(ally, true)
    end)
    return 0.55 * n - (b.p:isWounded() and b.slash and 0.65 or 0)
  end,
  weihan088_1 = function(b) -- 归信
    return table.find(b.others, function(to) return b.p:distanceTo(to) <= 1 end) and 0.45 * b.team or 0
  end,
  qun073_2 = function(b) -- 点化
    local colors = {}
    for _, id in ipairs(b.p:getPile("$ziqiao_falu")) do colors[Fk:getCardById(id, true).color] = true end
    if not next(colors) then return 0 end
    for _, to in ipairs(b.present) do
      for _, id in ipairs(to:getCardIds("e")) do
        if colors[(to:getVirtualEquip(id) or Fk:getCardById(id)).color] then return b.team end
      end
    end
    return 0
  end,
  han088_1 = function(b) return 0.25 * b.team end, -- 待旦
  han088_2 = function(b) return math.min(2, #b.p:getPile(SP.GE_PILE)) * 0.65 * b.team end, -- 夙兴
}

function M.covers(name)
  return gains[name:match("^ziqiao__skill_(.+)$")] ~= nil
end

function M.value(b, name)
  local gain = gains[name:match("^ziqiao__skill_(.+)$")]
  if gain then return gain(b) end
end

return M
