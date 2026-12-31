-- 通用「跳过可选技能／标记询问」公共接口。
--
-- 设计目标：
--   1. 任何汉晋技能或上游国战标记（如弃牌阶段阴阳鱼 `#yinyangfish_max-ask`）
--      只需调用一次 `PromptSkip.register(spec)` 即可接入，无需改 QML、状态栏或机器人。
--   2. 询问时沿用原生 `AskForSkillInvoke`，客户端在底部「确定／取消」左侧显示一颗
--      与引擎「本轮不再询问无懈可击」一致风格的按钮；点击即通过原生 `PushRequest`
--      静默写入仅本人可见的私密标记，并取消本次询问。
--   3. 所有生效中的选项共用头像上的「交互设置」，仅当前控制者可逐项取消勾选。
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local PrivateMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.private_marks"
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"

local M = {}

M.COMMAND = "ziqiao_prompt_skip"
M.BUTTON_COMMAND = "ziqiao_prompt_button"
M.SETTINGS = "ziqiao_interaction_settings"
M.MARK_PREFIX = "ziqiao_prompt_skip_"

local DEFAULT_SKIP_LABELS = {
  phase = "#ziqiao_prompt_skip_phase",
  turn = "#ziqiao_prompt_skip_turn",
  game = "#ziqiao_prompt_skip_game",
}

Fk:loadTranslationTable {
  ["#ziqiao_prompt_skip_phase"] = "本阶段不再询问",
  ["#ziqiao_prompt_skip_turn"] = "本回合不再询问",
  ["#ziqiao_prompt_skip_game"] = "本局不再询问",
  ["#ziqiao_interaction_settings"] = "交互设置",
  ["#ziqiao_interaction_settings-desc"] = "点击查看已开启的选项，取消勾选即可恢复询问。",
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

M.hasPublicShownSkill = PublicSkills.isShown

---@class ZiqiaoPromptSkipSpec
---@field id string 唯一键（不得含逗号），同时用于 PushRequest 与私有标记名
---@field skill_name? string 匹配 AskForSkillInvoke 的 skill_name
---@field prompt_prefix? string 可选，进一步按 prompt 前缀区分同一技能下的多个询问
---@field match? fun(player: Player, skillName: string, prompt?: string): boolean 自定义匹配函数
---@field scope? "phase"|"turn"|"game" 自动清理作用域，默认 "phase"
---@field phase? integer 当 scope == "phase" 时限定生效阶段（如 Player.Play）
---@field skip_label? string 底部跳过按钮文案或翻译键
---@field panel_button? fun(player: Player): boolean 仅在专用面板中切换，默认关闭询问
---@field skill_button? boolean 允许点击已公开的触发技切换本局询问（id 与 skill_name 相同）
---@field setting_label? string 交互设置中的完整选项文案或翻译键
---@field can_skip? fun(player: Player, skillName?: string, prompt?: string): boolean 当前询问是否允许跳过（客户端与服务端共用，仅读公开或本人同步状态）
---@field should_skip? fun(player: Player, context?: table): boolean 已开启跳过时是否实际抑制本次询问（默认恒为 true；可按当前状态判断）
---@field show_resume? fun(player: Player, entry: table): boolean 是否在交互设置中显示此项
---@field clear_on_hide_skill? boolean 暗置或失去 skill_name 时是否自动清除，默认 true

--- 注册一项可跳过的技能／标记询问（幂等，按 id 覆盖更新）。
---@param spec ZiqiaoPromptSkipSpec
function M.register(spec)
  assert(type(spec) == "table" and type(spec.id) == "string" and spec.id ~= "",
    "PromptSkip.register requires a non-empty string id")
  assert(not spec.id:find(",", 1, true), "PromptSkip id must not contain ','")
  local scope = spec.scope or "phase"
  assert(scope == "phase" or scope == "turn" or scope == "game",
    "PromptSkip scope must be 'phase', 'turn', or 'game'")

  if spec.skill_button then
    assert(spec.id == spec.skill_name and scope == "game", "skill button requires skill id and game scope")
  end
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
    panel_button = spec.panel_button,
    skill_button = spec.skill_button,
    setting_label = spec.setting_label,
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
        checkbox = entry.panel_button and true or nil,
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
  -- 面板开关用 0 表示尚未启用，-1 表示主动开启询问，1 表示手动关闭。
  -- 只有手动关闭的项目进入「交互设置」，首次启用仍从对应面板进入。
  local value = player:getMark(entry.mark) or 0
  if value < 0 or (value == 0 and not entry.panel_button) then return false end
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
  if not room or room.ziqiaoPromptSkipSnapshotInstalled then return end
  room.ziqiaoPromptSkipSnapshotInstalled = true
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
    if val ~= 0 then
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
  local value = skipped and 1 or (skipped == false and entry.panel_button and -1 or 0)
  if (player:getMark(entry.mark) or 0) == value then return true end
  player:setMark(entry.mark, value)
  notifyConn(player.serverplayer or player._splayer, player.id, entry.mark, value)
  return true
end

function M.hasAnyStored(player)
  if not player then return false end
  for _, id in ipairs(order) do
    local entry = registry[id]
    if entry and (player:getMark(entry.mark) or 0) ~= 0 then return true end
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
    if entry and (player:getMark(entry.mark) or 0) ~= 0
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
    if entry and (player:getMark(entry.mark) or 0) ~= 0
      and entryMatchesClear(entry, player, scope, phase, eventTarget) then
      M.setSkipped(room, player, id, nil)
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

local function isTargetPendingInRequest(req, target)
  local controller = target and target.serverplayer
  local pending = controller and type(req.pending_requests) == "table" and req.pending_requests[controller]
  return type(pending) == "table" and table.contains(pending, target.id)
end

local function activeInvokeFor(room, target)
  if not room or not target then return nil, nil, false end
  local req = room.current_request
  if not req or req._asked or req.command ~= "AskForSkillInvoke" then
    return nil, nil, false
  end
  if type(req.players) ~= "table" or not table.contains(req.players, target) then
    return nil, nil, false
  end
  if type(req.result) == "table" and req.result[target.id] ~= nil then
    return nil, nil, false
  end
  if isTargetPendingInRequest(req, target) then
    return nil, nil, false
  end
  local payload = type(req.data) == "table" and req.data[target.id] or nil
  if type(payload) ~= "table" then
    return nil, nil, false
  end
  return payload[1], payload[2], true
end

local function canAcceptSkip(room, target, entry)
  local reqSkill, reqPrompt, hasActive = activeInvokeFor(room, target)
  if not hasActive then return false end
  return entryMatches(entry, target, reqSkill, reqPrompt)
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
--- 协议格式：ziqiao_prompt_skip,<id>,<true|false>[,<targetPlayerId>]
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
  if resumed and entry.panel_button and (not M.isStoredSkipped(target, id)
    or not entry.panel_button(target)) then return false end
  if skipped and not canAcceptSkip(room, target, entry) then
    return false
  end
  return M.setSkipped(room, target, entry.id, skipped)
end

-- 技能栏开关不依赖当前询问或发动时机。只开放显式登记、公开持有的触发技。
local function canToggle(player, entry)
  if not entry or not entry.skill_button or not player or player.dead then return false end
  local skill = Fk.skills[entry.skill_name]
  return skill and skill:isInstanceOf(TriggerSkill) and PublicSkills.isShown(player, entry.skill_name)
end

function M.skillButtons(player)
  local buttons = {}
  for _, id in ipairs(order) do
    if canToggle(player, registry[id]) then buttons[id] = M.isStoredSkipped(player, id) end
  end
  return buttons
end

-- 独立于底部询问的请求，明确指定受控座位和目标状态，避免迟到的询问点击变成永久开关。
function M.handleButtonRequest(room, senderId, data)
  if not room or not Modes.inRoom(room) or not data then return false end
  local sender = room:getPlayerById(senderId)
  local seat = tonumber(data[5])
  local player = seat and room:getPlayerById(seat)
  if not sender or not player or not sender:isControlling(player) then return false end
  if data[4] ~= "true" and data[4] ~= "false" then return false end
  local entry = registry[data[3]]
  if entry and entry.panel_button then
    if player.dead or player.serverplayer:getState() ~= fk.Player_Online or not entry.panel_button(player) then
      return false
    end
  elseif not canToggle(player, entry) then
    return false
  end
  return M.setSkipped(room, player, data[3], data[4] == "true")
end

--- 向汉晋房间安装 PushRequest 回调、控制权同步与 AskForSkillInvoke 公共跳过拦截。
function M.installServer(room)
  if not room or room.ziqiaoPromptSkipInstalled then return end
  room.ziqiaoPromptSkipInstalled = true
  installSnapshotFilter(room)
  installControlSync()

  room:addCallback(M.BUTTON_COMMAND, M.handleButtonRequest)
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
    end
    return askInvoke(self, player, params)
  end
end

--- 仅向当前控制者展示一个入口。跨回合选项在询问条件暂不满足时仍可取消。
function M.appendStates(states, player, own)
  if not own or not player or player.dead then return end
  local options = {}
  for _, id in ipairs(order) do
    local entry = registry[id]
    if M.isStoredSkipped(player, id) then
      local visible = entry.scope ~= "phase" or entry.phase == nil or player.phase == entry.phase
      if entry.show_resume then visible = entry.show_resume(player, entry) end
      if visible then
        table.insert(options, {
          id = id,
          label = translateText(entry.setting_label)
            or (Fk:translate(entry.skill_name or id) .. " · " .. translateText(entry.skip_label)),
        })
      end
    end
  end
  if #options == 0 then return end
  table.insert(states, {
    id = M.SETTINGS,
    title = Fk:translate("#ziqiao_interaction_settings"),
    value = "",
    parameterized = false,
    description = Fk:translate("#ziqiao_interaction_settings-desc"),
    action = M.SETTINGS,
    options = options,
  })
end

return M
