local Cards = require "packages.qiao.pkg.qiao_mode.ai.cards"
local Cost = require "packages.qiao.pkg.qiao_mode.ai.costs"
local Health = require "packages.qiao.pkg.qiao_mode.ai.health_value"
local Income = require "packages.qiao.pkg.qiao_mode.ai.card_income"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"
local ActiveSkillLimits = require "packages.qiao.pkg.qiao_mode.rules.active_skill_limits"
local Array = require "packages.qiao.pkg.qiao_mode.rules.array_summon"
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
  local hand, limit = player:getHandcardNum(), player:getMaxCards()
  if stage == "setup" and Health.canRecover(player) and player.hp + player.shield <= 2 then
    return playMark(ai, companion, "companion_peach") or playMark(ai, wild, "companion_peach")
  end
  if stage ~= "draw" and stage ~= "last" then return end
  -- Summoning can reveal an ally before the robot decides which dark general
  -- is worth inspecting and how much it needs to reserve for rescue.
  if table.contains(ai:getEnabledSkills(), Array.skill) then return end
  local draw = Income.unknown(ai, player)
  if draw <= 0 then return end
  if hand < 4 and (hand <= 2 or stage == "last") then
    local result = playMark(ai, vanguard, nil, true)
    if result then return result end
  end
  if hand >= limit then return end
  local reserve = Health.peachValue(ai, Fk:cloneCard("peach"))
  if 2 * draw >= reserve then
    local result = playMark(ai, companion, "draw2")
    if result then return result end
  end
  local refill = hand < 2
  if (refill and 4 - hand or 2) * draw >= reserve then
    local result = playMark(ai, wild, refill and "wild_vanguard" or "draw2", refill)
    if result then return result end
  end
  return playMark(ai, fish)
end

function M.rescue(ai, target)
  for _, name in ipairs({ companion, wild }) do
    if table.contains(ai:getEnabledSkills(), name) then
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
  local reserve = key == "#wild_max-ask" and Health.peachValue(ai, Fk:cloneCard("peach"))
    or Income.unknown(ai, player)
  return saved >= reserve and saved > 0
end

return M
