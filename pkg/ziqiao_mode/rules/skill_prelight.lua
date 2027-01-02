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

-- 发送者是连接所属玩家，实际操作对象是该连接正在控制并查看的座位。
local function installRoomPrelight(room)
  if room.ziqiaoPrelightInstalled then return end
  room.ziqiaoPrelightInstalled = true
  room:addCallback("prelight", function(self, id, data)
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
    if player:isFakeSkill(skill) then
      player:prelightSkill(skill, flag == "true")
    elseif flag == "false" or M.canPrelight(name) then
      -- 魏君主大旗暂时收起暗将来源时，只更新仍有效的暂存记录。
      WeiFlag.deferPrelight(player, name, flag == "true")
    end
  end, true)
end

-- 视角切换后紧接着就是操作请求。先私发完整来源，不能等界面再向房间查询，
-- 也不能用座位广播把暗置技能带给旁观者。
local function installSeatSync()
  local Request = require "server.request"
  local send = Request._sendPacket
  function Request:_sendPacket(player)
    local controller = player.serverplayer
    if self.room.ziqiaoPrelightInstalled and not controller:thinking()
      and not table.contains(player._observers, controller)
      and table.find(self.room.players, function(p) return table.contains(p._observers, controller) end) then
      local skills = {}
      for _, skill in ipairs(player._manually_fake_skills) do
        table.insert(skills, { skill.name, table.contains(player.prelighted_skills, skill) })
      end
      controller:doNotify("ZiqiaoSeatSkills", cbor.encode { player.id, skills })
    end
    return send(self, player)
  end
end

local serverInstalled = false

function M.installServer(room)
  installRoomPrelight(room)
  if serverInstalled then return end
  serverInstalled = true
  installSeatSync()
  local ServerPlayer = require "ltk.server.serverplayer"
  local prelightSkill = ServerPlayer.prelightSkill
  function ServerPlayer:prelightSkill(skill, isPrelight)
    local name = type(skill) == "string" and skill or skill.name
    if Modes.inRoom(self.room) then
      if isPrelight and not M.canPrelight(name) then return end
      if WeiFlag.deferPrelight(self, name, isPrelight) then return end
      -- 重复的开启请求仍要确认，客户端收到回包才会重新启用按钮。
      if isPrelight and table.contains(self.prelighted_skills, Fk.skills[name]) then
        return self:doNotify("PrelightSkill", { name, true })
      end
    end
    return prelightSkill(self, skill, isPrelight)
  end
end

return M
