-- 统领能力看明置来源和移将资格，翼从效果看本势力已经登记过的兵种。
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Retinue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.retinue_value"
local M = {}

-- 未取得的兵种只估计公开选择权，不能替队友读取手牌运行选兵策略。
local early = {
  niujin = 0.8, zhoucang = 0.75, baima_yicong = 0.65, jinfanjun = 0.65, bazhenbing = 0.8,
  jiefanwei = 0.7, qingzhou_jingrui = 0.7, xiyuanjun = 0.75, hubaoqi = 0.65, wudang_feijun = 0.65,
  mushun = 0.25, bingzhou_langqi = 0.2, huweijun = 0.25, lujiang_shangjia = 0.25, danyang_qingjin = 0.2,
}
local defense = { ziqiao__jink = 0.6, ziqiao__nullification = 0.7,
  ziqiao__guozhan__nullification = 0.85, ziqiao__analeptic = 0.5 }

local function canPay(b, who, spec)
  if C.hasSoldier(who) then return false end
  if who == b.p then
    return #C.costCandidates(who, { general = spec.general, holder_id = who.id }) > 0
  end
  for _, deputy in ipairs({false, true}) do
    local name = Exchange.publicGeneral(who, deputy)
    if name == "anjiang" or (name ~= "" and not Exchange.isRemovalProtected(who, deputy)) then return true end
  end
  return false
end

local function ability(b, spec, offered)
  local room = b.ai.room
  if (spec.limited and C.limitedAbilityUsed(room, spec.general)) or C.abilityReserved(room, spec.general) then return 0 end
  for _, unit in ipairs(spec.retinues) do
    if not C.retinueAllowed(room, unit) then return 0 end
  end
  local payers, endangered = 0, false
  for _, who in ipairs(b.side) do
    if canPay(b, who, spec) then
      payers = payers + 1
      if who.hp <= 2 then endangered = true end
    end
  end
  if payers == 0 then return 0 end
  local best = 0
  for _, card in ipairs(C.sourceCards(spec)) do
    local safe = defense[card]
    local gain = safe and safe * (endangered and 1.5 or 1)
      or (not b.waitForTrigger and #b.enemies > 0 and (spec.bypass_distances and 0.35 or 0.2) or 0)
    -- 陈到的两种牌只能在同一次移将中选一种。同名牌的额外来源只计备用价值。
    best = math.max(best, gain * (offered[card] and 0.2 or 1))
    offered[card] = true
  end
  return best * (payers > 1 and 1 or 0.65)
end

function M.value(b, specs)
  if #specs == 0 then return 0 end
  local room, offered, new = b.ai.room, {}, {}
  for _, source in pairs(C.getSources(room)) do
    local holder = room:getPlayerById(source.holder_id or 0)
    if holder and (holder == b.p or b.friend[holder]) and C.abilityAvailable(room, source) then
      for _, name in ipairs(C.sourceCards(source)) do offered[name] = true end
    end
  end
  local known = C.availableRetinues(room, b.faction)
  local score = 0
  for _, spec in ipairs(specs) do
    score = score + ability(b, spec, offered)
    for _, unit in ipairs(spec.retinues) do
      if not table.contains(known, unit) and C.retinueAllowed(room, unit)
        and not C.limitedRetinueTaken(room, unit) then table.insertIfNeed(new, unit) end
    end
  end
  if #new == 0 then return score end

  local blanks, recipients = 0, 0
  for _, who in ipairs(b.side) do
    if not C.hasSoldier(who) then recipients = recipients + 1 end
    if C.isBlankSoldier(who.general) then blanks = blanks + 1 end
    if C.isBlankSoldier(who.deputyGeneral) then blanks = blanks + 1 end
  end
  -- 例如〖突袭〗可以留到摸牌时明置。现有白板能立即转化，未来选兵则可以等。
  if b.waitForTrigger and blanks == 0 then return score end
  local best, extra = 0, 0
  for _, unit in ipairs(new) do
    local weight = early[unit:match("__retinue_(.+)$")] or 0.45
    local count = C.isLimitedRetinue(unit) and math.min(blanks, 1) or blanks
    local value = weight * (count > 0 and 1.5 * count or math.min(1, recipients * 0.5) / (1 + #known))
    if count > 0 then value = value + 0.65 * count end
    if value > best then best, extra = value, best else extra = math.max(extra, value) end
  end
  if C.isBlankSoldier(b.p.general) or C.isBlankSoldier(b.p.deputyGeneral) then
    local _, gain = Retinue.best(b.ai, new)
    best = math.max(best, gain / b.card)
  end
  -- 一处白板只能转一次，同时明置两张统领也不能把两种兵的收益都算满。
  return score + best + (blanks == 1 and 0 or extra * 0.35)
end

return M
