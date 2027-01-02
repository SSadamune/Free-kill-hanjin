local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.array_summon"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"

local H = require "packages.hegemony.util"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local Size = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.kingdom_size"
local M = {}

function M.covers(name)
  return A.watchesSkill(name) or name == "ziqiao__skill_shuhan077_2" or name == "ziqiao__skill_han070_2"
end

local function relations(b)
  if b.array then return b.array end
  local p = b.p
  local left, right = p:getLastAlive(), p:getNextAlive()
  local rel = { queue = {}, siege = false, victim = false }
  if p.kingdom ~= "unknown" then
    rel.queue = H.getFormationRelation(p)
    for _, other in ipairs({left, right}) do
      rel.siege = rel.siege or H.inSiegeRelation(p, p, other)
      rel.victim = rel.victim or H.inSiegeRelation(other, other, p)
    end
  else
    for _, step in ipairs({function(q) return q:getLastAlive() end, function(q) return q:getNextAlive() end}) do
      local q = step(p)
      if b.enemy[q] and b.friend[step(q)] then rel.siege = true end
      while q ~= p and b.friend[q] do
        table.insertIfNeed(rel.queue, q)
        q = step(q)
      end
    end
    rel.victim = left ~= right and b.enemy[left] and H.compareKingdomWith(left, right)
  end
  b.array = rel
  return rel
end

-- 阵法成立和有机会召唤是两笔收益。两张阵法牌共享一次召唤。
function M.revealValue(b, name)
  local kind = A.kind(name)
  if not M.covers(name) then return end
  local rel, p = relations(b), b.p
  local members = #rel.queue
  if name == "ziqiao__skill_shuhan077_2" then -- 应绶
    return (members > 0 or rel.siege or rel.victim) and 0.8 or -0.4
  elseif name == "ziqiao__skill_han070_2" then -- 连屯也会帮助敌方小势力
    local big, small = Size.groups(b.ai.room)
    if not small[p] then return 0 end
    if not b.public and #b.allies > 0 then
      local counts = H.getKingdomPlayersNum(b.ai.room)
      -- 当前人数已经追平大势力时，不把明置前的“小势力”身份当作确定收益。
      if not table.find(b.others, function(q)
        return big[q] and (counts[H.getKingdom(q)] or 0) > #b.side
      end) then return 0 end
    end
    local benefit = 1
    for _, q in ipairs(b.others) do
      if small[q] then
        benefit = benefit + (b.friend[q] and 1 or (b.enemy[q] and -1 or 0))
      end
    end
    return benefit * 0.55
  end
  local summon = 0
  if not b.summon and p.kingdom ~= "wild" and A.hasCandidate(b.ai.room, p, kind, b.faction,
    function(_, other, diff)
      if diff then return b.enemy[other] end
      return b.friend[other]
    end) then
    b.summon, summon = true, 0.75
  end
  if kind == "siege" then
    if name == "ziqiao__skill_jin023_2" then return summon + ((rel.siege or rel.victim) and 0.8 or 0) end
    return summon + (rel.siege and 1.2 or 0)
  end
  if members == 0 then return summon end
  local value = 1
  if name == "ziqiao__skill_qun024_2" then -- 龙飞
    value = math.min(2, R.publicCount(p))
  elseif name == "ziqiao__skill_wei067_2" then -- 冲轭
    local low, high = p:getHandcardNum(), p:getHandcardNum()
    for _, q in ipairs(rel.queue) do
      low, high = math.min(low, q:getHandcardNum()), math.max(high, q:getHandcardNum())
    end
    value = high - low < 3 and 1.35 or 0.15
  elseif name == "ziqiao__skill_wu086_2" then -- 风扬
    value = (#p:getCardIds("e") > 0 or table.find(rel.queue, function(q) return #q:getCardIds("e") > 0 end))
      and 1 or 0.35
  elseif name == "ziqiao__skill_shu012_2" then -- 天覆同时影响对手
    value = 0.55
  elseif name == "ziqiao__skill_qun063_2" then -- 率然只看之后的队列变化
    value = 0.45
  end
  return summon + value * math.min(1.6, 1 + 0.3 * (members - 1))
end

local function revealChoice(choices, prefix)
  return table.find(choices, function(choice) return choice:startsWith(prefix) end)
end

-- 两种阵法同时可用时各占一个方向，按明置的阵法技顺序发动。
function M.play(ai, name, stage)
  if name ~= A.skill or stage ~= "support" then return end
  local choices = A.choices(ai.room, ai.player)
  if #choices == 0 then return end
  ai:selectSkill(A.skill, true)
  ai.handler:updateInteraction(A.labels[choices[1]])
  local reply = Requests.reply(ai)
  if reply ~= "" then return reply end
  ai:unSelectAll()
end

-- 没有正收益的支援位置时，沿用优先单亮副将的响应策略。
function M.reveal(choices)
  return revealChoice(choices, "revealDeputy:::")
    or revealChoice(choices, "revealMain:::")
    or revealChoice(choices, "revealAll")
    or (table.contains(choices, "Cancel") and "Cancel" or nil)
end

function M.choice(ai, skillName, choices, fields, respond)
  if skillName ~= A.skill then return end
  local id = tonumber(fields[2])
  local owner = id and ai.room:getPlayerById(id)
  return owner and respond(ai, choices, owner.kingdom) or M.reveal(choices)
end

return M
