local SkillEffects = require "packages.qiao.pkg.qiao_mode.ai.skill_effects"
local Quan = require "packages.qiao.pkg.qiao_generals.util.quan_common"
local Heg = require "packages.hegemony.util"

local M = {}

local function visibleSkill(ai, player, name)
  return (player == ai.player or player:hasShownSkill(name)) and SkillEffects.effectable(player, name)
end

function M.unknown(ai, player)
  if player:isHandAreaSealed() then return 0 end
  local value = 3
  if (ai.personality == "draw" and player == ai.player)
    or (ai.personality == "supportive" and player ~= ai.player and ai:isFriend(player)) then
    value = value + 1
  end
  for name, bonus in pairs(SkillEffects.incomeAffinity) do
    if visibleSkill(ai, player, name) then value = value + bonus end
  end
  if player:hasDelayedTrick("qiao__indulgence") or player:hasDelayedTrick("indulgence") then value = value * 0.25 end
  return value
end

function M.drawPhaseCount(ai, player)
  if player:isHandAreaSealed() then return 0 end
  local count = 2 + player:getMark("qiao_zhoujun_draw") + player:getMark("qiao_wei024_extra_draw")
  if visibleSkill(ai, player, "qiao__skill_wu005_1") then count = count + 1 end
  if visibleSkill(ai, player, "qiao__xuwang_zhimian_skill") then count = count + 2 end
  if Heg.isBigKingdomPlayer(player) and (visibleSkill(ai, player, "qiao__jade_seal_skill")
    or visibleSkill(ai, player, "qiao__skill_qun021_2") and Quan.virtualJadeSealActive(player, ai.room)) then
    count = count + 1
  end
  return math.max(0, count)
end

function M.blockDraw(ai, player)
  return 0.75 * M.drawPhaseCount(ai, player) * M.unknown(ai, player)
end

return M
