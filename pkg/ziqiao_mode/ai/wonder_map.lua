local SkillEffects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"

local M = {}

function M.matches(card)
  return card and card.name == "ziqiao__wonder_map"
end

-- The incoming treasure cannot pay its own mandatory discard. Use the same
-- eligible zones and shared resources as the real AfterCardsMove request.
function M.entryDiscards(player, card)
  if not M.matches(card) or not Fk.skills.ziqiao__wonder_map_skill:isEffectable(player) then return end
  return Discard.discardableCards(player, {
    include_equip = true, skill_name = "ziqiao__wonder_map_skill", exclude_ids = { card.id },
  })
end

local function refillValue(ai, player, handCount)
  local unknown = Income.unknown(ai, player)
  return math.max(0, 5 - (handCount or player:getHandcardNum())) * unknown
end

function M.equippedValue(ai, player, handCount)
  if not SkillEffects.effectable(player, "ziqiao__wonder_map_skill") then return 6 end
  return 6 - refillValue(ai, player, handCount)
end

function M.acquisitionValue(ai, player)
  return 4 + 0.5 * refillValue(ai, player)
end

function M.placementValue(ai, player)
  return M.acquisitionValue(ai, player) - (player:isNude() and 0 or 2)
end

return M
