local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Banner = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.dongzhuo"

local M = {}
local fencheng, luanwu = "ziqiao__mojun_fencheng", "ziqiao__mojun_luanwu"

local function fire(ai, to, from)
  return Damage.assess(ai, to, 2, fk.FireDamage, { source = from })
end

local function fenchengValue(ai)
  local targets = ai.room:getOtherPlayers(ai.player)
  ai.room:sortByAction(targets)
  local minimum, total = 1, 0
  for _, to in ipairs(targets) do
    if not to:isRemoved() then
      local hit = fire(ai, to, ai.player)
      local loss = Damage.value(hit)
      local n = to:getHandcardNum() + #to:getCardIds("e") + #Banner.assets(to)
      local discard = n >= minimum and Removal.discardLoss(ai, to, minimum)
      local avoid = discard and (hit.unsafe or discard < Health.harm(ai, to, hit.direct))
      if avoid then
        if ai:isEnemy(to) then total = total + discard else total = total - discard end
        minimum = minimum + 1
      else
        if hit.unsafe then return -math.huge end
        total = total + loss
        minimum = 1
      end
    end
  end
  return total
end

local function bannerOption(ai, choices)
  local player = ai.player
  if not Banner.canSacrifice(player) then return end
  local deputy = Fk.generals[Exchange.actualGeneral(player, true)]
  local replacement = Health.damage(ai, 1) + (deputy and #deputy:getSkillNameList() or 0) * Income.unknown(ai, player)
  local option, value = nil, replacement
  if table.contains(choices, fencheng) then
    local score = fenchengValue(ai)
    if score > value then option, value = fencheng, score end
  end
  if table.contains(choices, luanwu) then
    local result = Damage.luanwu(ai)
    if Damage.worth(result) and Damage.value(result) > value then option = luanwu end
  end
  return option
end

function M.play(ai, name, stage)
  if name ~= Banner.entry or stage ~= "damage" then return end
  local lord = Banner.owner(ai.player)
  if not lord or not bannerOption(ai, Banner.options(lord)) then return end
  ai:selectSkill(name, true)
  local reply = Requests.reply(ai)
  if reply ~= "" then return reply end
  ai:unSelectAll()
end

function M.choice(ai, name, choices)
  if name == Banner.entry then return bannerOption(ai, choices) or "Cancel" end
end

local function burnBudget(ai)
  local from = ai.room.current
  local hit = fire(ai, ai.player, from)
  return hit.unsafe and math.huge or math.max(0, -Damage.value(hit))
end

function M.active(ai, key, extra)
  if key == "#ziqiao_mojun-burn" then
    local budget = burnBudget(ai)
    return budget > 0 and Cost.discard(ai, extra.min_num, budget) and Requests.reply(ai) or ""
  end
end

function M.poxi(ai, data)
  local extra = data.extra_data
  local key = (extra.prompt or ""):split(":")[1]
  if key == "#ziqiao_haojie-loot" then
    local to = ai.room:getPlayerById(extra.to)
    if not ai:isEnemy(to) then return {} end
    local card = Removal.loot(ai, to, { card_data = data.data, visible_data = extra.visible_data })
    return card and { card } or {}
  elseif key == "#ziqiao_mojun-burn" and extra.to == ai.player.id then
    return Requests.discardPoxi(ai, data, burnBudget(ai))
  end
end

return M
