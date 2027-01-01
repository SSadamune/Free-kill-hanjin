local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"

local M = {}
local aocai = "ziqiao__skill_wu042_1"
local inspectPrompt = "#ziqiao__aocai-choose"

function M.aocai(ai)
  if ai.data[3] == inspectPrompt or not table.contains(ai:getEnabledSkills(), aocai) then return end
  if ai.command == "AskForUseCard" and ai.data[2] == "slash" then
    local slash = Fk:cloneCard("ziqiao__slash")
    if not table.find(slash:getAvailableTargets(ai.player, ai.handler.extra_data), function(to) return ai:isEnemy(to) end) then
      return
    end
  end
  ai:selectSkill(aocai, true)
  local reply = Requests.reply(ai)
  if reply ~= "" then return reply end
  ai:unSelectAll()
end

function M.cardsAndChoice(ai, data)
  if data.prompt ~= inspectPrompt then return end
  local byCard = (data.extra_data or {}).choicesByCard or {}
  local id, value, choice
  for _, cardId in ipairs(data.cards) do
    if not table.contains(data.disabled, cardId) then
      local card = Fk:getCardById(cardId)
      for _, option in ipairs(byCard[tostring(cardId)] or {}) do
        if table.contains(data.choices, option) then
          local score = card.trueName == "peach" and Health.recovery(ai, ai.player, 1) or 0
          if not value or score > value then id, value, choice = cardId, score, option end
        end
      end
    end
  end
  if id then return { cards = { id }, choice = choice } end
end

function M.active(ai, skill, key, extra)
  if skill ~= "userealcard_skill" or key ~= inspectPrompt then return end
  local id = ai:getEnabledCards()[1]
  if not id then return "" end
  ai:selectCard(id, true)
  local fixed = Requests.reply(ai)
  if fixed ~= "" then return fixed end
  local card = Fk:getCardById(id)
  local default = card:getDefaultTarget(ai.player, extra) or {}
  return Requests.targets(ai, function(to)
    if card.trueName == "peach" and ai:isFriend(to) then return Health.recovery(ai, to, 1) end
    if card.trueName == "slash" then return Cards.scoreTarget(ai, card, to) end
    if table.contains(default, to) then return 1 end
  end)
end

-- Only the sole target can collect the original physical card or hit
-- the current player after using the converted response.
function M.pofuValue(ai)
  local effect = Damage.effect(ai, ai.player)
  local use = effect and (effect.use or effect)
  if not use or not use.tos or #use.tos ~= 1 or use.tos[1] ~= ai.player then return 0 end
  local gain = 0
  for _, id in ipairs(Materials.current(ai.room, use.card)) do
    gain = gain + Cost.gainValue(ai, ai.player, Fk:getCardById(id))
  end
  local current = ai.room.current
  local damage = current and Damage.enemyBenefit(ai, current, 1, fk.NormalDamage, {source = ai.player}) or 0
  return math.max(gain, damage)
end

function M.choice(ai, name, choices)
  if name ~= "ziqiao__skill_jinwu055_2" or not table.contains(choices, "prey")
    or not table.contains(choices, "damage1") then return end
  local event = Requests.context(ai, name)
  local responseTo = event and event.data.responseToEvent
  local gain = 0
  if responseTo and responseTo.card then
    for _, id in ipairs(Materials.current(ai.room, responseTo.card)) do
      gain = gain + Cost.gainValue(ai, ai.player, Fk:getCardById(id))
    end
  end
  local damage = Damage.enemyBenefit(ai, ai.room.current, 1, fk.NormalDamage, { source = ai.player }) or 0
  return damage > gain and "damage1" or "prey"
end

return M
