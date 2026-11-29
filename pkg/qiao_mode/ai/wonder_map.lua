local SkillEffects = require "packages.qiao.pkg.qiao_mode.ai.skill_effects"

local M = {}

function M.matches(card)
  return card and card.name == "qiao__wonder_map"
end

local function unknownCardValue(player)
  return player:isHandAreaSealed() and 0 or 3
end

local function refillValue(player, handCount)
  local unknown = unknownCardValue(player)
  return math.max(0, 5 - (handCount or player:getHandcardNum())) * unknown
end

function M.equippedValue(player, handCount)
  if not SkillEffects.effectable(player, "qiao__wonder_map_skill") then return 6 end
  return 6 - refillValue(player, handCount)
end

function M.acquisitionValue(player)
  return 4 + 0.5 * refillValue(player)
end

function M.placementValue(player)
  return M.acquisitionValue(player) - (player:isNude() and 0 or 2)
end

return M
