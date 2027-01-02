-- 升变的代价是放弃当前主将。只比较正式询问已给出的升变、效忠选项。
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.ascension"
local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
local WildLord = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wild_lord"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Value = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_value"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local M = {}

function M.offered(choices)
  return table.find(choices, function(c)
    return c == A.ASCEND_ACCEPT or c:startsWith(A.ASCEND_KINGDOM .. ":::") or c:startsWith(A.WILD_ASCEND .. "::")
  end)
end

local function change(ai, nextMain)
  local p = ai.player
  local main, deputy = A.actual_main(p), A.actual_deputy(p)
  local delta = Value.value(ai, nextMain, p, false) - Value.value(ai, main, p, false)
  local extra = A.pair_max_hp(nextMain, deputy, ai.room) > A.pair_max_hp(main, deputy, ai.room)
  return delta / (2 * Diplomacy.pointsPerCard) + (extra and 0.9 or 0)
end

local function lordValue(ai, lord, kingdom, counts, hidden)
  local allies = counts[kingdom] or 0
  local risk = Personality.axis(ai, "risk")
  local coop = Personality.axis(ai, "cooperation")
  local gain = change(ai, lord)
  if lord == WildLord.general then
    -- 嘉平另立势力，原魏晋队友不能继续按同势力计算。不能预读攒势的底牌。
    return gain + 0.65 + risk * 0.2 - (allies + hidden * 0.5) * (0.95 + coop * 0.2)
  end
  -- 君主大旗的覆盖与现有同势力角色、潜在成员有关。攻防压力高时保留隐蔽价值。
  local team = math.min(3, allies + hidden)
  local exposed = ai.player.hp <= 2 and 0.75 or 0.35
  return gain + team * (0.7 + coop * 0.15) - exposed * (1 - risk * 0.25)
end

function M.best(ai, choices, deputyGain)
  local counts, hidden = Diplomacy.allegianceSupport(ai)
  local best, score, also = "Cancel", 0, false
  local function compare(option, kingdom, value, wild)
    if value <= 0 then return end
    -- 升变与跟亮在两次询问后一起执行。按新势力估值，不能沿用旧组合的待领标记。
    local extra = not wild and deputyGain(kingdom) or 0
    if value + extra > score then
      best, score, also = option, value + extra, extra > 0
    end
  end
  for _, option in ipairs(choices) do
    local kingdom, name = option:match("^ziqiao_wild_ascend::([^:]+)::(.+)$")
    if kingdom then
      local support = (counts[kingdom] or 0) + hidden
      if support > 0 then
        local value = support * (1 + Personality.axis(ai, "cooperation") * 0.15)
        compare(option, kingdom, value + change(ai, name) * 0.35)
      end
    elseif option == A.ASCEND_ACCEPT or option:startsWith(A.ASCEND_KINGDOM .. ":::") then
      local lord, allowed = A.turnAscensionCandidates(ai.room, ai.player)
      if lord and allowed then
        local side = option == A.ASCEND_ACCEPT and allowed[1] or option:match(":::(.+)$")
        if table.contains(allowed, side) then
          compare(option, side, lordValue(ai, lord, side, counts, hidden), lord == WildLord.general)
        end
      end
    end
  end
  return best, score, also
end

function M.succession(ai, choices)
  if not table.contains(choices, A.ASCEND_ACCEPT) then return "Cancel" end
  local main = A.actual_main(ai.player)
  local lord = Versions.lord_version(main)
  if not lord then return "Cancel" end
  local counts, hidden = Diplomacy.allegianceSupport(ai)
  local side = lord == WildLord.general and WildLord.originKingdom(ai.room, ai.player, main)
    or Versions.lord_kingdoms(lord)[1]
  if side and lordValue(ai, lord, side, counts, hidden) > 0 then return A.ASCEND_ACCEPT end
  return "Cancel"
end

return M
