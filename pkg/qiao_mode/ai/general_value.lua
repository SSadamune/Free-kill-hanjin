local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local Requests = require "packages.qiao.pkg.qiao_mode.ai.requests"

local M = {}

local function skillWeight(to, id)
  local hand = to:getHandcardNum()
  if id == "qiao__skill_wu032_1" then return hand == to.hp and 3 or 1.5 end
  if id == "qiao__skill_jin066_1" then return 2 + (hand >= to:getMaxCards() and 1 or 0) end
  if id == "qiao__skill_jin066_2" then return 3 end
  if id == "qiao__skill_wu027_1" or id == "qiao__skill_wei035_1" then return hand >= 3 and 2 or 0.5 end
  if id == "qiao__skill_shu091_2" then return -1 end
  return 1
end

function M.value(ai, name, to, deputy)
  local general = Fk.generals[name]
  if not general or Exchange.isSoldier(name) then return 0 end
  local value = 2
  for _, id in ipairs(general:getSkillNameList(true)) do
    local skill = Fk.skills[id]
    if skill and Exchange.cardProvidesSkill(ai.room, name, id)
      and not skill:hasTag(deputy and Skill.MainPlace or Skill.DeputyPlace, false) then
      value = value + skillWeight(to, id)
    end
  end
  if Exchange.isLordGeneral(name) or Exchange.isWildGeneral(name) then return 1.5 * value end
  return value
end

function M.changeReply(ai, component)
  if not component or component.url ~= "packages/qiao/pkg/qiao_mode/qml/GeneralChangeBox.qml" then return end
  local prop = component.prop
  if prop and prop.skillChoices then
    -- 地主只取得一个技能，其他技能、体力和珠联都不计入收益。
    local best, score = "", 0
    for _, name in ipairs(prop.candidates) do
      local id, gain = Requests.bestOutcome(prop.skillChoices[name], function(skill)
        return skillWeight(ai.player, skill)
      end, score)
      if id then best, score = { general = name, action = id }, gain end
    end
    return best
  end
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
