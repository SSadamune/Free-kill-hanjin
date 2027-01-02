local H = require "packages.hegemony.util"
local SameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local M = { BASE = 2, ACTUAL = "ziqiao_draw_count_status-phase" }

local ongoing = {
  { "ziqiao_zhoujun_draw", "ziqiao_zhoujun_status" },
  { Quan.JUEYAN_DRAW_MARK, "ziqiao__skill_wu019_1" },
  { "ziqiao_wei024_extra_draw", "ziqiao__skill_wei024_1" },
}

local compulsory = {
  { "ziqiao__skill_wu005_1", 1 },
  { "ziqiao__xuwang_zhimian_skill", 2 },
  { "ziqiao__skill_jinwei030_1", 3 },
  { "ziqiao__skill_wu061_1", function(player) return math.ceil(SP.equipSubtypeCount(player) / 2) end },
  { "ziqiao__jade_seal_skill", function(player) return H.isBigKingdomPlayer(player) and 1 or 0 end },
  { "ziqiao__skill_qun021_2", function(player)
    return Quan.virtualJadeSealActive(player, Fk:currentRoom()) and H.isBigKingdomPlayer(player) and 1 or 0
  end },
}

function M.watches(mark)
  if mark == M.ACTUAL then return true end
  return table.find(ongoing, function(entry) return entry[1] == mark end) ~= nil
end

function M.watchesSkill(name)
  local root = SameName.canonicalHistoryKey(name)
  return table.find(compulsory, function(entry) return entry[1] == root end) ~= nil
end

local function change(effects, source, delta)
  if delta ~= 0 then table.insert(effects, { source = source, delta = delta }) end
  return delta
end

-- Called by the actual DrawNCards effects, after any optional choice is made.
function M.set(player, data, source, amount)
  local difference = amount - data.n
  data.n = amount
  if player.phase ~= Player.Draw or difference == 0 then return end
  local effects = data.ziqiaoPortraitDrawEffects or {}
  change(effects, source, difference)
  data.ziqiaoPortraitDrawEffects = effects
  M.finish(player, data)
end

function M.finish(player, data)
  if player.phase ~= Player.Draw then return end
  local effects = table.simpleClone(data.ziqiaoPortraitDrawEffects or {})
  local counted = M.BASE
  for _, effect in ipairs(effects) do counted = counted + effect.delta end
  local amount = math.max(0, data.n)
  change(effects, "ziqiao_portrait_other_stat", amount - counted)
  Fk:currentRoom():setPlayerMark(player, M.ACTUAL, { amount = amount, effects = effects })
end

function M.forPlayer(player)
  local actual = player:getTableMark(M.ACTUAL)
  if player.phase == Player.Draw and actual.amount then return actual.amount, actual.effects end
  local amount, effects = M.BASE, {}
  for _, entry in ipairs(ongoing) do
    local mark, source = table.unpack(entry)
    amount = amount + change(effects, source, player:getMark(mark))
  end
  for _, entry in ipairs(compulsory) do
    local skill, bonus = table.unpack(entry)
    local count = SameName.shownCount(player, skill)
    if count > 0 then
      amount = amount + change(effects, skill, count * (type(bonus) == "function" and bonus(player) or bonus))
    end
  end
  return math.max(0, amount), effects
end

return M
