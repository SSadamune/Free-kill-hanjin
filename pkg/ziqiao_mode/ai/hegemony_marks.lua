local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local MarkerValue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.marker_value"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local ActiveSkillLimits = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.active_skill_limits"
local Array = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.array_summon"
local ReqUseCard = require "ltk.core.request_type.use_card"

local M = {}
local vanguard, fish, companion, wild = "vanguard_skill&", "yinyangfish_skill&", "companion_skill&", "wild_skill&"
local ServerUseCard = ReqUseCard:subclass(ReqUseCard.name)

function ServerUseCard:skillButtonValidity(name)
  if name ~= companion and name ~= wild then return ReqUseCard.skillButtonValidity(self, name) end
  local mark = name == companion and "@!!companion" or "@!!wild"
  -- The native marker check expects a client handler. On the server, the
  -- current request already has the pattern, prohibitions and fixed targets.
  return not self.sub_selection_flag and self.player:getMark(mark) > 0
    and Fk.skills[name]:isEffectable(self.player)
    and not table.contains(self.disabledSkillNames or {}, name)
    and self:cardFeasible(Fk:cloneCard("peach", Card.NoSuit, 0, name))
end

function M.install(room)
  room:addRequestHandler("AskForUseCard", ServerUseCard)
end

local function reply(ai)
  local result = Requests.reply(ai)
  if result ~= "" then return result end
end

local function playMark(ai, name, option, inspect)
  if not table.contains(ai:getEnabledSkills(), name) then return end
  ai:selectSkill(name, true)
  if inspect then
    local target = Cards.bestTarget(ai, function(to)
      return to.kingdom == "unknown" and 2 or 1
    end)
    if target then ai:selectTarget(target, true) end
  end
  if option then
    -- OptionBox sends directly. These view-as skills produce no card in PlayCard,
    -- so the normal confirmation button is disabled even for a legal option.
    local item = ai.handler.scene:getAllItems("Interaction")["1"]
    if item and table.contains(item.refresh_data or item.spec.options, option) then
      local result = {
        card = { skill = name, subcards = {} },
        targets = table.map(ai:getSelectedTargets(), Util.IdMapper),
        interaction_data = option,
      }
      if ActiveSkillLimits.validReply(ai.room, ai.player, result) then return result end
    end
  else
    local result = reply(ai)
    if result then return result end
  end
  ai:unSelectAll()
end

function M.play(ai, stage)
  local player = ai.player
  local recovery = Health.recovery(ai, player, 1)
  if stage == "setup" then
    if recovery > MarkerValue.companion then
      local result = playMark(ai, companion, "companion_peach")
      if result then return result end
    end
    if recovery > MarkerValue.wild then return playMark(ai, wild, "companion_peach") end
    return
  end
  if stage ~= "draw" and stage ~= "last" then return end
  -- Reevaluate after summoning, when the public candidates can have changed.
  if table.contains(ai:getEnabledSkills(), Array.skill) then return end

  local hand = player:getHandcardNum()
  local refill = Income.drawValue(ai, player, math.max(0, 4 - hand))
  local draw, drawTwo = 0, 0
  if hand < player:getMaxCards() then
    draw, drawTwo = Income.drawValue(ai, player, 1), Income.drawValue(ai, player, 2)
  end
  local companionReserve = math.max(MarkerValue.companion, recovery)
  local wildReserve = math.max(MarkerValue.wild, recovery)
  local choices = {
    { skill = vanguard, inspect = true, value = refill - MarkerValue.vanguard },
    { skill = wild, option = "wild_vanguard", inspect = true, value = refill - wildReserve },
    { skill = companion, option = "draw2", value = drawTwo - companionReserve },
    { skill = fish, value = draw - MarkerValue.yinyangfish },
    { skill = wild, option = "draw2", value = drawTwo - wildReserve },
  }
  while #choices > 0 do
    local best = Requests.bestOutcome(choices, function(choice) return choice.value end, 0)
    if not best then return end
    local result = playMark(ai, best.skill, best.option, best.inspect)
    if result then return result end
    table.removeOne(choices, best)
  end
end

function M.rescue(ai, target, benefit)
  for _, entry in ipairs({ { companion, MarkerValue.companion }, { wild, MarkerValue.wild } }) do
    local name, cost = table.unpack(entry)
    if (target == ai.player or benefit > cost) and table.contains(ai:getEnabledSkills(), name) then
      ai:selectSkill(name, true)
      if table.contains(ai:getEnabledTargets(), target) then ai:selectTarget(target, true) end
      local result = reply(ai)
      if result then return result end
      ai:unSelectAll()
    end
  end
end

function M.invoke(ai, key)
  if key ~= "#yinyangfish_max-ask" and key ~= "#wild_max-ask" then return end
  local player, values = ai.player, {}
  local limit = math.max(0, player:getMaxCards())
  for _, id in ipairs(player:getCardIds("h")) do
    local card = Fk:getCardById(id)
    if table.every(ai.room.status_skills[MaxCardsSkill] or Util.DummyTable, function(skill)
      return not skill:excludeFrom(player, card)
    end) then
      -- A prohibited hand card still counts toward the limit; keep it first.
      values[#values + 1] = player:prohibitDiscard(id) and math.huge or Cost.value(ai, id)
    end
  end
  if #values <= limit then return false end
  table.sort(values, function(a, b) return a > b end)
  local saved = 0
  for i = limit + 1, math.min(limit + 2, #values) do
    if values[i] ~= math.huge then saved = saved + values[i] end
  end
  local reserve = key == "#wild_max-ask" and MarkerValue.wild or MarkerValue.yinyangfish
  return saved > reserve
end

return M
