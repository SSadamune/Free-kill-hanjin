-- 汉晋普通出牌请求的主动技次数声明检查。
--
-- 限定范围：汉晋扩展的正式主主动效果及主动出牌时有骨架次数声明的转化技。
-- 辅助/额外发动、翼从逐实例机制、响应和其他模式继续走各自的原有路径。
--
-- 次数来源仍是引擎记录的声明，不新增标记或计数：
--   * 效果（UsableSkill）的 max_use_time：按 usedEffectTimes 比较；
--   * 技能骨架的 max_use_time：按 usedSkillTimes 比较。
-- 两者都只在声明的同一时段（阶段/回合/轮次/本局）内判断。声明可以是数字，也
-- 可以是函数（奋钺按席面势力数、破竹按三陈复原数）。UsableSkill:getMaxUseTime
-- 的无牌路径会原样返回函数字段，因此这里直接解析函数，不拿函数与数字比较。
-- 未声明的技能不在此拦截，继续由既有 can_use/on_use 业务逻辑处理。
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
local Array = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.array_summon"
local Bian = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.bian_common"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local SameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
local RemovedTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local Edict = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han"
local ReqPlayCard = require "ltk.core.request_type.play_card"
local DebugMode = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.debug_mode"
local M = {}

local function inMode(room)
  return room ~= nil and type(room.getSettings) == "function"
    and Modes.inRoom(room)
end

--- 声明的上限；nil 表示不限制。函数声明的调用签名与引擎骨架一致：
--- (声明所属对象, 使用者)。函数返回 nil 同样视为不限制。
local function limitAt(declarations, scope, owner, player)
  local limit = declarations and declarations[scope]
  if type(limit) == "function" then
    limit = limit(owner, player)
  end
  if type(limit) == "number" then return limit end
  return nil
end

--- 主出牌效果或其骨架是否声明了出牌阶段限一次。
function M.declaresOnceInPlayPhase(skill, player)
  local skeleton = skill:getSkeleton()
  if not skeleton then return false end
  return limitAt(skeleton.max_use_time, Player.HistoryPhase, skeleton, player) == 1
    or (skill:isInstanceOf(ActiveSkill) or skill:isInstanceOf(ViewAsSkill))
      and limitAt(skill.max_use_time, Player.HistoryPhase, skill, player) == 1
end

--- 是否为本模块负责的正式出牌技能。
---@param skill Skill?
---@return boolean
function M.appliesTo(skill)
  if skill == nil or not skill.name:startsWith("ziqiao__") then return false end
  local skeleton = skill:getSkeleton()
  -- 主效果在 createSkill 时取得骨架名；辅助主动技使用独立名字，不在此列。
  if skeleton == nil or skeleton.name ~= skill.name then return false end
  return skill:isInstanceOf(ActiveSkill)
    or (skill:isInstanceOf(ViewAsSkill) and next(skeleton.max_use_time or {}) ~= nil)
end

-- 主动效果声明的次数只算该效果，不能把同名技能的受伤等触发也算进去。
function M.reachedLimit(skill, player, scope)
  local effectLimit = limitAt(skill.max_use_time, scope, skill, player)
  if effectLimit ~= nil and player:usedEffectTimes(skill.name, scope) >= effectLimit then return true end
  local skeleton = skill:getSkeleton()
  local skillLimit = limitAt(skeleton.max_use_time, scope, skeleton, player)
  return skillLimit ~= nil and player:usedSkillTimes(skeleton.name, scope) >= skillLimit
end

-- 〖合异〗选项和服务端复核共用。仅在探测期间屏蔽所借的阶段次数，
-- 不广播临时历史，不改变其他时段的次数、将池或召唤条件。
function M.canUseWithFreshPhase(sk, player)
  if sk == nil then return false end
  local hist = player.skillUsedHistory
  if type(hist) ~= "table" then return false end
  local name = sk.name
  local mname = "#" .. name .. "_main_skill"
  local oldSkill, oldMain = hist[name], hist[mname]
  hist[name] = table.simpleClone(oldSkill or { 0, 0, 0, 0 })
  hist[mname] = table.simpleClone(oldMain or { 0, 0, 0, 0 })
  hist[name][Player.HistoryPhase], hist[mname][Player.HistoryPhase] = 0, 0
  local check = sk:isInstanceOf(ViewAsSkill) and sk.enabledAtPlay or sk.canUse
  local ok, result = pcall(check, sk, player)
  hist[name] = oldSkill
  hist[mname] = oldMain
  return ok and result == true
end

--- 该主动技在声明次数内是否已经用尽。
---@param skill Skill?
---@param player Player
---@param room? Room|Client
---@return boolean
---@param borrowedPhase? boolean @ 已确认借用阶段次数的出牌回包
function M.exhausted(skill, player, room, borrowedPhase)
  if player == nil then return false end
  room = room or Fk:currentRoom()
  if not inMode(room) or not M.appliesTo(skill) then return false end

  local firstScope = borrowedPhase and Player.HistoryTurn or Player.HistoryPhase
  for scope = firstScope, Player.HistoryGame do
    if M.reachedLimit(skill, player, scope) then return true end
  end
  return false
end

-- The server-side request handler is also the robot's dashboard. The client
-- has its own handler because the edict button can still open a pile for viewing.
local ServerPlayCard = ReqPlayCard:subclass("ZiqiaoServerPlayCard")

function ServerPlayCard:skillButtonValidity(name)
  return not M.exhausted(Fk.skills[name], self.player, self.room)
    and ReqPlayCard.skillButtonValidity(self, name)
end

function ServerPlayCard:targetValidity(id)
  return not RemovedTargets.isRemoved(self.room:getPlayerById(id)) and ReqPlayCard.targetValidity(self, id)
end

-- 仅给服务端确认的这份出牌回包借一次阶段额度。原生技能事件仍会记录实际发动。
local borrowedUses = setmetatable({}, { __mode = "k" })

function M.useWithBorrowedPhase(room, player, reply, donor)
  local previous = borrowedUses[player]
  borrowedUses[player] = { reply = reply, donor = donor }
  local ok, err = pcall(room.handleUseCardReply, room, player, reply, nil)
  borrowedUses[player] = previous
  if not ok then error(err, 0) end
end

function M.takePhaseDonor(player, skill)
  local use = borrowedUses[player]
  if use and use.reply.card.skill == skill.name then
    borrowedUses[player] = nil
    return use.donor
  end
end

function M.validReply(room, player, reply)
  if reply.targets ~= nil and type(reply.targets) ~= "table" then return false end
  if not RemovedTargets.validReply(room, player, reply) then return false end
  if reply.special_skill == DebugMode.name then return false end
  if type(reply.card) ~= "table" then return true end
  local name = reply.card.skill
  local skill = Fk.skills[name]
  local borrowed = borrowedUses[player]
  local borrowedPhase = borrowed and borrowed.reply == reply
  if skill == nil or M.exhausted(skill, player, room, borrowedPhase) then return false end
  local cards, targets = reply.card.subcards, reply.targets or {}
  if type(cards) ~= "table" then return false end
  if name == DebugMode.name then
    return DebugMode.validReply(room, player, cards, targets, reply.interaction_data)
  end
  if name == Array.skill or name == Bian.ZUOCI_SKILL then
    local check = borrowedPhase and M.canUseWithFreshPhase or skill.canUse
    if not check(skill, player) then return false end
  end
  if not Selection.validDirectOption(skill, player, reply) then return false end
  local mouzhu = SameName.canonicalHistoryKey(name) == "ziqiao__skill_han005_1"
  if name == "ziqiao__skill_han001_2" or mouzhu then
    -- 〖密诏〗和各来源的〖谋诛〗都在明置前复核交牌消耗，拒绝旧回包时不消耗次数。
    local to = #targets == 1 and room:getPlayerById(targets[1])
    if not to or player.dead or not skill:targetFilter(player, to, {}, cards)
      or not skill:isEffectable(player) or not (player:hasSkill(name) or player:isFakeSkill(name))
      or #cards < skill:getMinCardNum(player) then return false end
    local deputy = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills").revealPosition(player, name)
    if deputy ~= nil and player:prohibitReveal(deputy) then return false end
    if mouzhu then return #cards == 0 end
    local owned, seen = player:getCardIds("he"), {}
    for _, id in ipairs(cards) do
      if seen[id] or not table.contains(owned, id) then return false end
      seen[id] = true
    end
    return true
  elseif name == Ci.CONSUME then
    return #cards == 0 and #targets == 0 and Ci.validAction(player, reply.interaction_data, room)
  elseif name == Edict.BANNER then
    return #targets == 0 and player:hasSkill(name) and skill:canUse(player) and Edict.validPlacement(player, cards)
  elseif name == Edict.CONSUME then
    return #targets == 0 and #cards == 0 and player:hasSkill(name) and skill:canUse(player)
  end
  return true
end

local function playPhase(room, player)
  local current = room.logic:getCurrentEvent()
  local phase = current and current:findParent(GameEvent.Phase, true)
  if phase and phase.data.who == player and phase.data.phase == Player.Play then return phase end
end

local function keepPlayClock(room, player, reply)
  local request = room.last_request
  if not request or request.command ~= "PlayCard" or request.result[player.id] ~= reply then return end
  local phase = playPhase(room, player)
  if phase then phase.ziqiaoRejectedPlay = request end
end

local retryInstalled = false

local function installPlayRetry()
  if retryInstalled then return end
  retryInstalled = true
  local Request = require "server.request"
  local ask = Request.ask
  function Request:ask()
    if not self._asked and self.command == "PlayCard" and self.room.ziqiaoActiveSkillLimitsInstalled then
      local phase = playPhase(self.room, self.players[1])
      local previous = phase and phase.ziqiaoRejectedPlay
      if previous then
        phase.ziqiaoRejectedPlay = nil
        -- The client calculates its countdown from the original request timestamp.
        self.timestamp = previous.timestamp
        self.timeout = previous.timeout
        if self.timeout >= 0 then
          self.ziqiaoPlayDeadline = previous.ziqiaoPlayDeadline or self.timestamp + self.timeout * 1000
          if self.ziqiaoPlayDeadline <= os.getms() / 1000 then self.timeout = 0 end
        end
      end
    end
    return ask(self)
  end
end

--- 只为单个汉晋房间包装普通出牌回包入口；params 非空的其他询问保持原路径。
---@param room Room
function M.installServer(room)
  if room == nil or room.ziqiaoActiveSkillLimitsInstalled then return end
  room.ziqiaoActiveSkillLimitsInstalled = true
  Ci.installPlayRequest()
  installPlayRetry()
  room:addRequestHandler("PlayCard", ServerPlayCard)

  local moveFocus = room.notifyMoveFocus
  function room:notifyMoveFocus(players, command, timeout)
    local request = self.current_request
    if command == "PlayCard" and request and request.ziqiaoPlayDeadline then
      timeout = math.max(0, request.ziqiaoPlayDeadline - math.ceil(os.getms() / 1000))
      -- Request:ask has just armed the native timer using the full duration.
      self.room:destroyRequestTimer()
      self.room:setRequestTimer(timeout + 500)
    end
    return moveFocus(self, players, command, timeout)
  end

  local handleReply = room.handleUseCardReply
  function room:handleUseCardReply(player, data, params)
    if params == nil and type(data) == "table" then
      -- 旧版赐面板用旗的名字回包，仍按标记持有者的独立消耗入口校验。
      local reply = data
      if type(data.card) == "table" and data.card.skill == Ci.SKILL then
        reply = table.simpleClone(data)
        reply.card = table.simpleClone(data.card)
        reply.card.skill = Ci.CONSUME
      end
      if not M.validReply(self, player, reply) then
        keepPlayClock(self, player, data)
        return nil
      end
      return handleReply(self, player, reply, params)
    end
    return handleReply(self, player, data, params)
  end
end

return M
