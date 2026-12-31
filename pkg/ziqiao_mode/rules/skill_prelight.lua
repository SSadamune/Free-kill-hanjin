local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local WeiFlag = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
local M = {}

local revealQueryInstalled = false
function M.installRevealQuery()
  if revealQueryInstalled then return end
  revealQueryInstalled = true
  local original = Player.prohibitReveal
  function Player:prohibitReveal(isDeputy)
    if not Modes.inRoom(Fk:currentRoom()) then return original(self, isDeputy) end
    local position = isDeputy and "d" or "m"
    local key = MarkEnum.RevealProhibited
    if table.contains(self:getTableMark(key), position) then return true end
    for name, positions in pairs(self.mark) do
      if name:startsWith(key .. "-") and type(positions) == "table" and table.contains(positions, position) then
        for _, suffix in ipairs(MarkEnum.TempMarkSuffix) do
          if name:find(suffix, 1, true) then return true end
        end
      end
    end
    return false
  end
end

-- 引擎以 TriggerSkill 承载纯 refresh；判断预亮时只认实际可发动的效果。
function M.canPrelight(skillName)
  local skill = Fk.skills[skillName]
  local skeleton = skill and skill:getSkeleton()
  if not skeleton then return true end
  if skeleton.ziqiaoCanPrelight ~= nil then return skeleton.ziqiaoCanPrelight end
  if #skeleton.effect_spec_list == 0 then return true end

  for _, effect in ipairs(skeleton.effect_spec_list) do
    local key, attr, spec = effect[1], effect[2], effect[3]
    if type(key) == "table" and not (spec.is_delay_effect or (attr and attr.is_delay_effect)) then
      if not spec.can_refresh or spec.can_trigger or spec.can_wake or spec.on_trigger
        or spec.on_cost or spec.on_use then
        return true
      end
    end
  end
  return false
end

local serverInstalled = false

function M.installServer()
  if serverInstalled then return end
  serverInstalled = true
  local ServerPlayer = require "ltk.server.serverplayer"
  local prelightSkill = ServerPlayer.prelightSkill
  function ServerPlayer:prelightSkill(skill, isPrelight)
    local name = type(skill) == "string" and skill or skill.name
    if Modes.inRoom(self.room) then
      if isPrelight and not M.canPrelight(name) then return end
      if WeiFlag.deferPrelight(self, name, isPrelight) then return end
    end
    return prelightSkill(self, skill, isPrelight)
  end
end

return M
