local OnlyAs = require "packages.qiao.pkg.qiao_mode.rules.only_as"
local SkillEffects = require "packages.qiao.pkg.qiao_mode.ai.skill_effects"

local M = {}
local XIEWEI = "qiao__skill_qun139_1"

local function oneCardOptions(player, id, skills, options)
  local material = Fk:getCardById(id)
  for _, skill in ipairs(skills) do
    local converted = skill:viewAs(player, { id })
    if converted and not options[converted.trueName] then
      local filter = skill.filterPattern and skill:filterPattern(player, converted.name, {})
      -- The default cardFilter checks the current request. Keep values
      -- also need the card's uses in other request windows.
      local accepts = filter and not filter.subcards and (filter.min_num or 1) <= 1
        and (filter.max_num or 1) >= 1 and material:matchPattern(filter.pattern)
      if skill.cardFilter ~= ViewAsSkill.cardFilter then
        accepts = skill:cardFilter(player, id, {}, {})
      end
      if accepts then options[converted.trueName] = converted end
    end
  end
end

local function putOnlyAs(room, player, id, options)
  for _, mode in ipairs({ "use", "response" }) do
    for _, action in ipairs(OnlyAs.actionsForCard(room, player, id, mode)) do
      if not options[action.true_name] then
        options[action.true_name] = OnlyAs.buildCard(player, id, action.target, action.source.skill)
      end
    end
  end
end

function M.forAI(ai)
  local memory = ai.handler and ai.mem
  if memory and memory.cardOptions then return memory.cardOptions end
  local player, room = ai.player, ai.room
  local hand = player:getCardIds("h")
  local skills = table.filter(player:getAllSkills(), function(skill)
    return skill:isInstanceOf(ViewAsSkill) and not skill.interaction and not skill.interaction_helper
      and skill:isEffectable(player) and (skill:enabledAtPlay(player)
        or skill:enabledAtResponse(player, true) or skill:enabledAtResponse(player, false))
  end)
  local restriction = #OnlyAs.activeSources(player) > 0
  local xiewei = SkillEffects.effectable(player, XIEWEI)
  local index = {}
  if #skills > 0 or restriction or xiewei then
    for _, id in ipairs(hand) do
      local card, options = Fk:getCardById(id), {}
      if not restriction or not OnlyAs.isForbidden(player, card) then options[card.trueName] = card end
      oneCardOptions(player, id, skills, options)
      if restriction then putOnlyAs(room, player, id, options) end
      if xiewei then
        for _, name in ipairs({ "slash", "jink" }) do
          if not options[name] and player:getMark("qiao_xiewei_" .. name .. "-round") == 0 then
            options[name] = Fk:cloneCard("qiao__" .. name, nil, nil, XIEWEI)
          end
        end
      end
      index[id] = options
    end
  end
  if memory then memory.cardOptions = index end
  return index
end

function M.copies(ai, name, selected)
  local found, other = 0, 0
  local bait = false
  local player, options = ai.player, M.forAI(ai)
  for _, id in ipairs(player:getCardIds("h")) do
    if not table.contains(selected, id) then
      local choices = options[id]
      local converted = choices and choices[name]
      if converted and converted.skillName == XIEWEI then
        bait = true
        other = other + 1
      elseif converted or (not choices and Fk:getCardById(id).trueName == name) then
        found = found + 1
      else
        other = other + 1
      end
    end
  end
  if bait then found, other = found + 1, other - 1 end
  if name == "slash" and other >= 2 and (SkillEffects.effectable(player, "qiao__spear_skill")
    or SkillEffects.effectable(player, "qiao__skill_wu027_1")) then
    found = found + 1
  elseif name == "jink" and (SkillEffects.effectable(player, "qiao__eight_diagram_skill")
    or (other >= 2 and SkillEffects.effectable(player, "qiao__skill_wu019_2"))) then
    found = found + 1
  end
  return found
end

return M
