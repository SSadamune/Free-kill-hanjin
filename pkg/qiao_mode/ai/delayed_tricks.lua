local SkillEffects = require "packages.qiao.pkg.qiao_mode.ai.skill_effects"

local M = {}
local juxian = "qiao__skill_qunhan068_2"

function M.hasJuxian(ai, player)
  return (player == ai.player or player:hasShownSkill(juxian)) and SkillEffects.effectable(player, juxian)
end

function M.phaseWeight(ai, player)
  return M.hasJuxian(ai, player) and 0.2 or 1
end

function M.lightningWeight(ai, player)
  return M.hasJuxian(ai, player) and 7 or 1
end

function M.playReadiness(ai, player)
  if player:hasDelayedTrick("qiao__indulgence") or player:hasDelayedTrick("indulgence") then
    return 1 - 0.75 * M.phaseWeight(ai, player)
  end
  return 1
end

return M
