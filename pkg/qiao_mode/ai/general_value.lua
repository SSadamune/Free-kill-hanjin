local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"

local M = {}

function M.value(ai, name, to, deputy)
  local general = Fk.generals[name]
  if not general or Exchange.isSoldier(name) then return 0 end
  local value, hand = 2, to:getHandcardNum()
  for _, id in ipairs(general:getSkillNameList(true)) do
    local skill = Fk.skills[id]
    if skill and Exchange.cardProvidesSkill(ai.room, name, id)
      and not skill:hasTag(deputy and Skill.MainPlace or Skill.DeputyPlace, false) then
      local weight = 1
      if id == "qiao__skill_wu032_1" then
        weight = hand == to.hp and 3 or 1.5
      elseif id == "qiao__skill_jin066_1" then
        weight = 2 + (hand >= to:getMaxCards() and 1 or 0)
      elseif id == "qiao__skill_jin066_2" then
        weight = 3
      elseif id == "qiao__skill_wu027_1" or id == "qiao__skill_wei035_1" then
        weight = hand >= 3 and 2 or 0.5
      elseif id == "qiao__skill_shu091_2" then
        weight = -1
      end
      value = value + weight
    end
  end
  if Exchange.isLordGeneral(name) or Exchange.isWildGeneral(name) then return 1.5 * value end
  return value
end

function M.changeReply(ai, component)
  if not component or component.url ~= "packages/qiao/pkg/qiao_mode/qml/GeneralChangeBox.qml" then return end
  local prop = component.prop
  if not prop or not prop.aiReplacement or #(prop.actions or {}) > 0 then return end
  local deputy = prop.isDeputy == true
  local old = Exchange.actualGeneral(ai.player, deputy)
  local before = M.value(ai, old, ai.player, deputy)
  local best = Requests.bestOutcome(prop.candidates, function(name)
    return M.value(ai, name, ai.player, deputy) - before
  end, prop.cancelable and 0 or nil)
  if best then return { general = best } end
  return ""
end

return M
