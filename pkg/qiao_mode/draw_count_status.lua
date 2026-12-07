local H = require "packages.hegemony.util"
local PublicSkills = require "packages.qiao.pkg.qiao_mode.rules.public_skills"
local Quan = require "packages.qiao.pkg.qiao_generals.util.quan_common"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local M = { BASE = 2, ACTUAL = "qiao_draw_count_status-phase" }

local ongoing = {
  { "qiao_zhoujun_draw", "qiao_zhoujun_status" },
  { Quan.JUEYAN_DRAW_MARK, "qiao__skill_wu019_1" },
  { "qiao_wei024_extra_draw", "qiao__skill_wei024_1" },
}

local compulsory = {
  { "qiao__skill_wu005_1", 1 },
  { "qiao__xuwang_zhimian_skill", 2 },
  { "qiao__skill_jinwei030_1", 3 },
  { "qiao__skill_wu061_1", function(player) return math.ceil(SP.equipSubtypeCount(player) / 2) end },
  { "qiao__jade_seal_skill", function(player) return H.isBigKingdomPlayer(player) and 1 or 0 end },
  { "qiao__skill_qun021_2", function(player)
    return Quan.virtualJadeSealActive(player, Fk:currentRoom()) and H.isBigKingdomPlayer(player) and 1 or 0
  end },
}

function M.watches(mark)
  if mark == M.ACTUAL then return true end
  return table.find(ongoing, function(entry) return entry[1] == mark end) ~= nil
end

function M.watchesSkill(name)
  return table.find(compulsory, function(entry) return entry[1] == name end) ~= nil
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
  local effects = data.qiaoPortraitDrawEffects or {}
  change(effects, source, difference)
  data.qiaoPortraitDrawEffects = effects
  M.finish(player, data)
end

function M.finish(player, data)
  if player.phase ~= Player.Draw then return end
  local effects = table.simpleClone(data.qiaoPortraitDrawEffects or {})
  local counted = M.BASE
  for _, effect in ipairs(effects) do counted = counted + effect.delta end
  local amount = math.max(0, data.n)
  change(effects, "qiao_portrait_other_stat", amount - counted)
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
    if PublicSkills.isShown(player, skill) then
      amount = amount + change(effects, skill, type(bonus) == "function" and bonus(player) or bonus)
    end
  end
  return math.max(0, amount), effects
end

return M
