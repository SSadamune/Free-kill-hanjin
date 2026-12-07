-- 通用「跳过可选技能／标记询问」公共接口。
--
-- 设计目标：
--   1. 任何汉晋技能或上游国战标记（如未来的弃牌阶段阴阳鱼 `#yinyangfish_max&`）
--      只需调用一次 `PromptSkip.register(spec)` 即可接入，无需改 QML、状态栏或机器人。
--   2. 询问时沿用原生 `AskForSkillInvoke`，客户端在底部「确定／取消」左侧显示一颗
--      与引擎「本轮不再询问无懈可击」一致风格的按钮；点击即通过原生 `PushRequest`
--      静默写入仅本人可见的私密标记，并取消本次询问。
--   3. 跳过期间仅本人头像状态栏显示可点击的「恢复XX提示」标签（支持悬停说明），
--      在任意回合、任意阶段左键点击即可通过 `PushRequest` 静默恢复；其他玩家、
--      旁观者与重连快照均不可见，重连后自动保留本人偏好。
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local PrivateMarks = require "packages.qiao.pkg.qiao_mode.rules.private_marks"

local M = {}

M.COMMAND = "qiao_prompt_skip"
M.RESUME_ACTION = "prompt_skip_resume"
M.MARK_PREFIX = "qiao_prompt_skip_"

local DEFAULT_SKIP_LABELS = {
  phase = "#qiao_prompt_skip_phase",
  turn = "#qiao_prompt_skip_turn",
  game = "#qiao_prompt_skip_game",
}

Fk:loadTranslationTable {
  ["#qiao_prompt_skip_phase"] = "本阶段不再提示",
  ["#qiao_prompt_skip_turn"] = "本回合不再提示",
  ["#qiao_prompt_skip_game"] = "本局不再提示",
}

local registry = {}
local order = {}
local watchedMarks = {}

local function encodeMarkPart(id)
  return (tostring(id):gsub("([^A-Za-z0-9])", function(ch)
    if ch == "_" then return "__" end
    return string.format("_%02x", ch:byte())
  end))
end

local function translateText(value)
  if type(value) ~= "string" or value == "" then return nil end
  local translated = Fk:translate(value)
  return translated ~= "" and translated or value
end

function M.markName(id)
  return M.MARK_PREFIX .. encodeMarkPart(id)
end

--- 双端共用的公开明置技能判定。
--- 锁定引擎原生 Client:addSkill(fake=true) 会把可见假技能也插入 player_skills，
--- 导致客户端 player:hasShownSkill 对暗置预亮技能误返回 true；此处以公开来源复核。
function M.hasPublicShownSkill(player, skillName)
  if not player or type(skillName) ~= "string" then return false end
  if not player:hasShownSkill(skillName) then return false end
  if ServerPlayer and player:isInstanceOf(ServerPlayer) then return true end
  if player.qiaoPublicDetailSkills and player.qiaoPublicDetailSkills[skillName] then
    return true
  end
  return not player:isFakeSkill(skillName)
end

---@class QiaoPromptSkipSpec
---@field id string 唯一键（不得含逗号），同时用于 PushRequest 与私有标记名
---@field skill_name? string 匹配 AskForSkillInvoke 的 skill_name
---@field prompt_prefix? string 可选，进一步按 prompt 前缀区分同一技能下的多个询问
---@field match? fun(player: Player, skillName: string, prompt?: string): boolean 自定义匹配函数
---@field scope? "phase"|"turn"|"game" 自动清理作用域，默认 "phase"
---@field phase? integer 当 scope == "phase" 时限定生效阶段（如 Player.Play）
---@field skip_label? string 底部跳过按钮文案或翻译键
---@field resume_title? string 本人头像恢复标签文案或翻译键（默认「恢复<技能名>提示」）
---@field resume_description? string|fun(player: Player, entry: table): string 悬停提示文案、翻译键或函数
---@field can_skip? fun(player: Player, skillName?: string, prompt?: string): boolean 当前询问是否允许跳过（客户端与服务端共用，仅读公开或本人同步状态）
---@field should_skip? fun(player: Player, context?: table): boolean 已开启跳过时是否实际抑制本次询问（默认恒为 true；如未来阴阳鱼可按手牌<=上限返回）
---@field show_resume? fun(player: Player, entry: table): boolean 是否在本人头像显示恢复标签
---@field clear_on_hide_skill? boolean 暗置或失去 skill_name 时是否自动清除，默认 true

--- 注册一项可跳过的技能／标记询问（幂等，按 id 覆盖更新）。
---@param spec QiaoPromptSkipSpec
function M.register(spec)
  assert(type(spec) == "table" and type(spec.id) == "string" and spec.id ~= "",
    "PromptSkip.register requires a non-empty string id")
  assert(not spec.id:find(",", 1, true), "PromptSkip id must not contain ','")
  local scope = spec.scope or "phase"
  assert(scope == "phase" or scope == "turn" or scope == "game",
    "PromptSkip scope must be 'phase', 'turn', or 'game'")

  local mark = M.markName(spec.id)
  local entry = {
    id = spec.id,
    mark = mark,
    skill_name = spec.skill_name,
    prompt_prefix = spec.prompt_prefix,
    match = spec.match,
    scope = scope,
    phase = spec.phase,
    skip_label = spec.skip_label or DEFAULT_SKIP_LABELS[scope],
    resume_title = spec.resume_title,
    resume_description = spec.resume_description,
    can_skip = spec.can_skip,
    should_skip = spec.should_skip,
    show_resume = spec.show_resume,
    clear_on_hide_skill = spec.clear_on_hide_skill ~= false,
  }
  if registry[spec.id] == nil then
    table.insert(order, spec.id)
  end
  registry[spec.id] = entry
  watchedMarks[mark] = entry
  return entry
end

--- 注销已登记项（供隔离测试清理使用）。
function M.unregister(id)
  local entry = registry[id]
  if not entry then return end
  watchedMarks[entry.mark] = nil
  registry[id] = nil
  table.removeOne(order, id)
end

function M.get(id)
  return registry[id]
end

function M.all()
  return table.map(order, function(id) return registry[id] end)
end

function M.watches(mark)
  return watchedMarks[mark] ~= nil
    or (type(mark) == "string" and mark:startsWith(M.MARK_PREFIX))
end

local function entryMatches(entry, player, skillName, prompt)
  if not entry or not player or player.dead then return false end
  if entry.match then
    if not entry.match(player, skillName, prompt) then return false end
  else
    if entry.skill_name and skillName ~= entry.skill_name then return false end
    if entry.prompt_prefix then
      if type(prompt) ~= "string" or not prompt:startsWith(entry.prompt_prefix) then
        return false
      end
    end
  end
  if entry.phase ~= nil and player.phase ~= entry.phase then return false end
  if entry.can_skip and not entry.can_skip(player, skillName, prompt) then return false end
  return true
end

--- 客户端／服务端共用：匹配当前 AskForSkillInvoke 是否应显示跳过按钮。
function M.matchInvoke(player, skillName, prompt)
  if not player or player.dead or type(skillName) ~= "string" then return nil end
  for _, id in ipairs(order) do
    local entry = registry[id]
    if entryMatches(entry, player, skillName, prompt) then
      return {
        id = entry.id,
        label = translateText(entry.skip_label) or translateText(DEFAULT_SKIP_LABELS[entry.scope]),
      }
    end
  end
  return nil
end

--- 检查该角色是否已存储某项跳过标记（忽略动态条件）。
function M.isStoredSkipped(player, id)
  local entry = registry[id]
  return entry ~= nil and player ~= nil and (player:getMark(entry.mark) or 0) > 0
end

--- 检查该角色当前是否应当跳过该项询问（含作用域阶段与动态条件检查）。
function M.isSkipped(player, id, context)
  local entry = registry[id]
  if not entry or not player or player.dead then return false end
  if (player:getMark(entry.mark) or 0) <= 0 then return false end
  if entry.phase ~= nil and player.phase ~= entry.phase then return false end
  local skillName = type(context) == "table" and context.skill_name or entry.skill_name
  local prompt = type(context) == "table" and context.prompt or nil
  if entry.can_skip and not entry.can_skip(player, skillName, prompt) then return false end
  if entry.should_skip then
    return entry.should_skip(player, context) == true
  end
  return true
end

local function notifyConn(conn, playerId, mark, value)
  if conn and conn:getState() ~= fk.Player_Robot then
    conn:doNotify("SetPlayerMark", cbor.encode { playerId, mark, value })
  end
end

local function installSnapshotFilter(room)
  if not room or room.qiaoPromptSkipSnapshotInstalled then return end
  room.qiaoPromptSkipSnapshotInstalled = true
  PrivateMarks.registerSnapshotFilter(room, function(self, snapshot, viewer, observing)
    local viewerConn = (not observing) and viewer and viewer._splayer or nil
    for _, p in ipairs(self.players) do
      local record = snapshot.players[p.id]
      if record and (not viewerConn or p.serverplayer ~= viewerConn) then
        local marks
        for name in pairs(p.mark) do
          if type(name) == "string" and name:startsWith(M.MARK_PREFIX) then
            marks = marks or cbor.decode(record.mark)
            marks[name] = nil
          end
        end
        if marks then record.mark = cbor.encode(marks) end
      end
    end
  end)
end

local controlSyncInstalled = false
local function syncStoredOnControlChange(target, oldController, newController)
  if not target or oldController == newController then return end
  for _, id in ipairs(order) do
    local entry = registry[id]
    local val = entry and (target:getMark(entry.mark) or 0) or 0
    if val > 0 then
      notifyConn(oldController, target.id, entry.mark, 0)
      notifyConn(newController, target.id, entry.mark, val)
    end
  end
end

local function installControlSync()
  if controlSyncInstalled or not ServerPlayer then return end
  controlSyncInstalled = true
  local origControl = ServerPlayer.control
  function ServerPlayer:control(p)
    local oldController = p and p.serverplayer or nil
    local ret = origControl(self, p)
    if p and self.room and Modes.inRoom(self.room) then
      syncStoredOnControlChange(p, oldController, p.serverplayer)
    end
    return ret
  end
  local origUncontrol = ServerPlayer.uncontrol
  function ServerPlayer:uncontrol(p)
    local oldController = p and p.serverplayer or nil
    local ret = origUncontrol(self, p)
    if p and self.room and Modes.inRoom(self.room) then
      syncStoredOnControlChange(p, oldController, p.serverplayer)
    end
    return ret
  end
end

--- 服务端静默更新跳过状态，仅向当前控制该座位的玩家同步且在重连快照中对其他视角隐藏。
function M.setSkipped(room, player, id, skipped)
  local entry = registry[id]
  if not room or not player or not entry then return false end
  installSnapshotFilter(room)
  local value = skipped and 1 or 0
  if (player:getMark(entry.mark) or 0) == value then return true end
  player:setMark(entry.mark, value)
  notifyConn(player.serverplayer or player._splayer, player.id, entry.mark, value)
  return true
end

function M.hasAnyStored(player)
  if not player then return false end
  for _, id in ipairs(order) do
    local entry = registry[id]
    if entry and (player:getMark(entry.mark) or 0) > 0 then return true end
  end
  return false
end

local function entryMatchesClear(entry, player, scope, phase, eventTarget)
  if scope == "all" then return true end
  if scope == "turn" then
    return entry.scope == "turn" or entry.scope == "phase"
  end
  if scope == "phase" and entry.scope == "phase" then
    if entry.phase == nil then return true end
    return (phase == nil or entry.phase == phase)
      and (eventTarget == nil or player == eventTarget or player.phase ~= entry.phase)
  end
  return false
end

function M.hasStoredForScope(player, scope, phase, eventTarget)
  if not player then return false end
  for _, id in ipairs(order) do
    local entry = registry[id]
    if entry and (player:getMark(entry.mark) or 0) > 0
      and entryMatchesClear(entry, player, scope, phase, eventTarget) then
      return true
    end
  end
  return false
end

function M.hasAnyStoredForScope(room, scope, phase, eventTarget)
  if not room then return false end
  for _, p in ipairs(room.players or {}) do
    if M.hasStoredForScope(p, scope, phase, eventTarget) then
      return true
    end
  end
  return false
end

function M.clearForScope(room, player, scope, phase, eventTarget)
  if not room or not player then return end
  for _, id in ipairs(order) do
    local entry = registry[id]
    if entry and (player:getMark(entry.mark) or 0) > 0
      and entryMatchesClear(entry, player, scope, phase, eventTarget) then
      M.setSkipped(room, player, id, false)
    end
  end
end

function M.clearAllForScope(room, scope, phase, eventTarget)
  if not room then return end
  for _, p in ipairs(room.players or {}) do
    M.clearForScope(room, p, scope, phase, eventTarget)
  end
end

function M.clearLostSkills(room, player, hiddenOnly)
  if not room or not player then return end
  for _, id in ipairs(order) do
    local entry = registry[id]
    if entry and entry.clear_on_hide_skill and entry.skill_name
      and (player:getMark(entry.mark) or 0) > 0 then
      local lost = hiddenOnly and (not player:hasShownSkill(entry.skill_name))
        or (not player:hasSkill(entry.skill_name, true))
      if lost then
        M.setSkipped(room, player, id, false)
      end
    end
  end
end

local function activeInvokeFor(room, target)
  if not room or not target then return nil, nil, false end
  local req = room.current_request
  if req and not req._asked and req.command == "AskForSkillInvoke"
    and type(req.players) == "table" and table.contains(req.players, target)
    and type(req.data) == "table" then
    local payload = req.data[target.id]
    if type(payload) == "table" then
      return payload[1], payload[2], true
    end
  end
  local stack = room.qiaoActiveSkillInvoke and room.qiaoActiveSkillInvoke[target.id]
  local top = stack and stack[#stack]
  if top then
    return top.skill_name, top.prompt, true
  end
  return nil, nil, false
end

local function canAcceptSkip(room, target, entry)
  local reqSkill, reqPrompt, hasActive = activeInvokeFor(room, target)
  if hasActive then
    return entryMatches(entry, target, reqSkill, reqPrompt)
  end
  return entryMatches(entry, target, entry.skill_name, nil)
end

local function resolveControlledTarget(room, sender, entry, skipped)
  local senderConn = sender._splayer
  local function controls(p)
    return p ~= nil and not p.dead and sender:isControlling(p)
  end
  local function matchesAction(p)
    if skipped then
      return canAcceptSkip(room, p, entry)
    end
    return (p:getMark(entry.mark) or 0) > 0
  end

  local req = room.current_request
  if req and type(req.players) == "table" then
    local candidate
    for _, p in ipairs(req.players) do
      if controls(p) and (not skipped or req.command == "AskForSkillInvoke") then
        if table.contains(p._observers or {}, senderConn) and matchesAction(p) then
          return p
        end
        if not candidate and matchesAction(p) then candidate = p end
      end
    end
    if candidate then return candidate end
  end

  local observed
  for _, p in ipairs(room.players) do
    if controls(p) and table.contains(p._observers or {}, senderConn) then
      if matchesAction(p) then return p end
      observed = observed or p
    end
  end

  local matched = {}
  for _, p in ipairs(room.players) do
    if controls(p) and matchesAction(p) then
      table.insert(matched, p)
    end
  end
  if #matched == 1 then return matched[1] end
  return observed or sender
end

--- 服务端处理客户端通过原生 PushRequest 发来的跳过／恢复切换请求。
--- 协议格式：qiao_prompt_skip,<id>,<true|false>[,<targetPlayerId>]
function M.handlePushRequest(room, senderId, data)
  if not room or not Modes.inRoom(room) then return false end
  local sender = room:getPlayerById(senderId)
  if not sender then return false end
  local id = data and data[3]
  local rawFlag = data and data[4]
  local entry = id and registry[id]
  if not entry then return false end
  local skipped = rawFlag == "true" or rawFlag == "1"
  local resumed = rawFlag == "false" or rawFlag == "0"
  if not skipped and not resumed then return false end

  local explicitTargetId = data and tonumber(data[5])
  local target = explicitTargetId and room:getPlayerById(explicitTargetId)
    or resolveControlledTarget(room, sender, entry, skipped)
  if not target or target.dead or not sender:isControlling(target) then
    return false
  end
  if skipped and not canAcceptSkip(room, target, entry) then
    return false
  end
  return M.setSkipped(room, target, entry.id, skipped)
end

--- 向汉晋房间安装 PushRequest 回调、控制权同步与 AskForSkillInvoke 公共跳过拦截。
function M.installServer(room)
  if not room or room.qiaoPromptSkipInstalled then return end
  room.qiaoPromptSkipInstalled = true
  installSnapshotFilter(room)
  installControlSync()

  room:addCallback(M.COMMAND, function(self, senderId, data)
    M.handlePushRequest(self, senderId, data)
  end)

  local askInvoke = room.askToSkillInvoke
  function room:askToSkillInvoke(player, params)
    if Modes.inRoom(self) and player and params then
      for _, id in ipairs(order) do
        local entry = registry[id]
        if entryMatches(entry, player, params.skill_name, params.prompt)
          and M.isSkipped(player, id, params) then
          return false
        end
      end
      self.qiaoActiveSkillInvoke = self.qiaoActiveSkillInvoke or {}
      local stack = self.qiaoActiveSkillInvoke[player.id]
      if not stack then
        stack = {}
        self.qiaoActiveSkillInvoke[player.id] = stack
      end
      table.insert(stack, { skill_name = params.skill_name, prompt = params.prompt })
      local ok, result = pcall(askInvoke, self, player, params)
      table.remove(stack)
      if #stack == 0 then self.qiaoActiveSkillInvoke[player.id] = nil end
      if not ok then error(result, 0) end
      return result
    end
    return askInvoke(self, player, params)
  end
end

--- 向本人头像状态栏追加可点击的「恢复XX提示」私密状态标签。
function M.appendStates(states, player, own)
  if not own or not player or player.dead then return end
  for _, id in ipairs(order) do
    local entry = registry[id]
    if entry and (player:getMark(entry.mark) or 0) > 0 then
      local visible = true
      if entry.show_resume then
        visible = entry.show_resume(player, entry) == true
      elseif entry.scope == "phase" then
        if entry.phase ~= nil and player.phase ~= entry.phase then
          visible = false
        end
      end
      if visible then
        local title = translateText(entry.resume_title)
          or ("恢复" .. Fk:translate(entry.skill_name or entry.id) .. "提示")
        local description
        if type(entry.resume_description) == "function" then
          description = entry.resume_description(player, entry)
        elseif type(entry.resume_description) == "string" then
          description = translateText(entry.resume_description)
        else
          description = ("已暂停〖%s〗询问，点击恢复提示。"):format(Fk:translate(entry.skill_name or entry.id))
        end
        table.insert(states, {
          id = entry.mark,
          title = title,
          value = "",
          parameterized = false,
          description = description,
          action = M.RESUME_ACTION,
          skipId = entry.id,
        })
      end
    end
  end
end

return M
