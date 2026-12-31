local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local PrivateMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.private_marks"
local skill = fk.CreateSkill { name = "ziqiao__retinue_skill_danyang_qingjin", tags = { Skill.Compulsory } }
local mark = "ziqiao_danyang_active-turn"
local previewMark = "ziqiao_danyang_preview_unavailable"

local function unused(p, instance, to)
  local seen = p:getMark(mark) ~= 0 and p.tag.ziqiaoDanyangTargets or {}
  local targets = seen[instance and instance.id or "direct"]
  return not targets or not targets[to.id]
end

local function unavailableTargets(_, player)
  if player:getMark(mark) == 0 then return end
  local instances = R.instancesForSkill(player, skill.name)
  local seen = player.tag.ziqiaoDanyangTargets or {}
  local first = #instances > 0 and instances[1].id or "direct"
  local unavailable = {}
  for id in pairs(seen[first] or {}) do
    if table.every(instances, function(instance) return (seen[instance.id] or {})[id] end) then
      table.insert(unavailable, id)
    end
  end
  return #unavailable > 0 and unavailable or 0
end

local function syncPreview(player)
  local unavailable = unavailableTargets(player.room, player)
  if unavailable ~= nil then PrivateMarks.notify(player, previewMark, unavailable) end
end

R.addChangeListener(syncPreview)
skill.ziqiaoTargetPreview = function(player, to)
  return to:hasShownSkill(skill.name, true)
    and (player:getMark(mark) == 0 or not table.contains(player:getTableMark(previewMark), to.id))
end

skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.to:hasSkill(skill.name, true)
  end,
  on_trigger = function(self, event, target, p, data)
    if #R.instancesForSkill(p, skill.name) == 0 then
      if unused(p, nil, data.to) then return self:doCost(event, target, p, data) end
      return
    end
    return R.triggerEach(self, event, target, p, data, function(instance) return unused(p, instance, data.to) end)
  end,
  on_use = function(self, event, target, p, data)
    local instance = R.currentForEvent(self, event)
    local key = instance and instance.id or "direct"
    if p:getMark(mark) == 0 then
      p.tag.ziqiaoDanyangTargets = {}
      p.room:setPlayerMark(p, mark, 1)
    end
    local seen = p.tag.ziqiaoDanyangTargets
    seen[key] = seen[key] or {}
    seen[key][data.to.id] = true
    PrivateMarks.register(p.room, previewMark, unavailableTargets)
    syncPreview(p)
    p:drawCards(1, skill.name)
  end,
})
return skill
