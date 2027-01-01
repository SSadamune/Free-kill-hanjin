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

-- 部分核心在房间回调中就会过滤已收起的暗将技能。仅为本房间已开放的
-- prelight 请求接入暂存来源，普通预亮仍由原回调处理。
local function installRoomPrelight(room)
  local original = room.client_callbacks and room.client_callbacks.prelight
  if not original or room.ziqiaoPrelightInstalled then return end
  room.ziqiaoPrelightInstalled = true
  room:addCallback("prelight", function(self, id, data)
    if not self:getTag(WeiFlag.TEMP) then return original(self, id, data) end

    -- 与外置核心的 Room:handlePrelight 保持相同的参数、控制权和可见性检查。
    if not id or type(data) ~= "table" or #data ~= 4 then return end
    local name, flag = data[3], data[4]
    if type(name) ~= "string" or #name == 0 or #name > 128 then return end
    if flag ~= "true" and flag ~= "false" then return end
    local controller = self:getPlayerById(id)
    if not controller or not table.contains(self.players, controller) then return end
    local player = table.find(self.players, function(p)
      return p.serverplayer == controller._splayer and table.contains(p._observers, controller._splayer)
    end)
    if not player then return end
    local skill = Fk.skills[name]
    if type(skill) ~= "table" or not skill:isInstanceOf(Skill) or not skill.visible then return end
    if player:isFakeSkill(skill) then return original(self, id, data) end
    if flag == "true" and not M.canPrelight(name) then return end
    WeiFlag.deferPrelight(player, name, flag == "true")
  end, true)
end

local serverInstalled = false

function M.installServer(room)
  installRoomPrelight(room)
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
