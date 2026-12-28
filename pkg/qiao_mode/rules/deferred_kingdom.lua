-- 延迟确定势力（Issue #2）。
--
-- 大合集模式默认、自由模式可关闭：选将结束时只记录该配将的全部合法势力，
-- 不立即询问。首次明置武将牌，或某个效果在结算前必须先知道势力时，再让
-- 角色从仍可用的重合势力中选择。确定前，响应类效果按全部候选势力判断。
--
-- 为兼容暗将阶段已有的“预期势力”规则，选将结束时仍把第一项候选写入
-- `__heg_kingdom` 作为内部占位；真正确定时以玩家选择覆盖。占位值不改变
-- `player.kingdom`（仍为 unknown），也不阻止首次明置时的自由选择。
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Identity = require "packages.qiao.pkg.qiao_mode.rules.special_identity"
local M = {}

M.settingKey = "qiao_defer_kingdom"
M.tagKey = "qiao_deferred_kingdoms_v1"
M.forceTag = "qiao_deferred_force_kingdom"

local function isUnknown(kingdom)
  return kingdom == nil or kingdom == "" or kingdom == "unknown"
end

---@param room Room
---@return boolean
function M.enabled(room)
  if not Modes.inRoom(room) then return false end
  local mode = room:getSettings("gameMode")
  if Modes.isLocked(mode) then return false end
  if mode == Modes.collection then return true end
  return room:getSettings(M.settingKey) ~= false
end

local function soldier(name)
  return require("packages.qiao.pkg.qiao_mode.rules.general_exchange").isSoldier(name)
end

-- 移除、〖穿心〗和普通士兵转翼从后，士兵不限制剩余武将牌。
local function remainingOptions(room, player, main, deputy)
  local name = soldier(deputy) and main or deputy
  if soldier(name) then return end
  local entry = Guest.factionsOf(room, name, player)
  if not entry then return end
  if entry.wild then return {"wild"} end
  return entry.kingdoms
end

---@param room Room
---@param player ServerPlayer
---@return string[]?
function M.options(room, player)
  local map = room:getTag(M.tagKey)
  local stored = map and map[player.id]
  if type(stored) ~= "table" then return nil end
  local main = player:getMark("__heg_general")
  local deputy = player:getMark("__heg_deputy")
  -- 首次明置前配将可以改变。只有仍处于待声明状态的角色才重算候选。
  if stored.options ~= nil then
    if stored.main ~= main or stored.deputy ~= deputy then
      if isUnknown(player.kingdom) and ((soldier(deputy) and stored.main == main)
        or (soldier(main) and stored.deputy == deputy)) then
        local options = remainingOptions(room, player, main, deputy)
        if options and #options > 0 then
          M.store(room, player, options)
          return options
        end
      end
      M.clear(room, player)
      return nil
    end
    return #stored.options > 0 and stored.options or nil
  end
  -- 兼容直接以数组写入的旧格式；按当前配将的合法交集收窄。
  if #stored == 0 then return nil end
  if type(main) ~= "string" or main == "" or main == "anjiang"
    or type(deputy) ~= "string" or deputy == "" or deputy == "anjiang" then
    return stored
  end
  local legal = Guest.pairKingdoms(room, main, deputy, nil, player)
  if #legal == 0 then
    M.clear(room, player)
    return nil
  end
  local current = {}
  for _, kingdom in ipairs(stored) do
    if table.contains(legal, kingdom) then table.insert(current, kingdom) end
  end
  if #current == 0 then
    M.clear(room, player)
    return nil
  end
  return current
end

---@param player ServerPlayer
---@return boolean
function M.pending(player)
  return player ~= nil and M.options(player.room, player) ~= nil
end

---@param player ServerPlayer
---@param kingdom string
---@return boolean
function M.includes(player, kingdom)
  if player == nil or not isUnknown(player.kingdom) then return false end
  local options = M.options(player.room, player)
  return options ~= nil and table.contains(options, kingdom)
end

---记录选将结果里的全部合法势力，不在这里询问。
---@param room Room
---@param player ServerPlayer
---@param options string[]
function M.store(room, player, options)
  if type(options) ~= "table" or #options == 0 then return end
  local map = room:getTag(M.tagKey) or {}
  map[player.id] = {
    main = player:getMark("__heg_general"),
    deputy = player:getMark("__heg_deputy"),
    options = table.simpleClone(options),
  }
  room:setTag(M.tagKey, map)
end

---@param room Room
---@param player ServerPlayer
function M.clear(room, player)
  local map = room:getTag(M.tagKey)
  if not map or map[player.id] == nil then return end
  map[player.id] = nil
  room:setTag(M.tagKey, next(map) ~= nil and map or nil)
end

local function currentCard(player, isDeputy)
  local name = player:getMark(isDeputy and "__heg_deputy" or "__heg_general")
  if type(name) ~= "string" or name == "" or name == "anjiang" then return nil end
  return name
end

local function cardKingdoms(room, player, name)
  if soldier(name) then return end
  local entry = name and Guest.factionsOf(room, name, player)
  if entry == nil or entry.wild then return nil end
  return entry.kingdoms
end

---仍可在本次明置中声明的势力。免费选将可能出现两张牌没有共同势力，
---此时只保留即将明置的那张牌实际支持的势力；正常配将本就已经是交集。
---@param room Room
---@param player ServerPlayer
---@param isDeputy boolean?
---@return string[]
local function revealOptions(room, player, isDeputy)
  local stored = M.options(room, player) or {}
  local allowed = {}
  for _, kingdom in ipairs(stored) do allowed[kingdom] = true end

  local function restrict(kingdoms)
    if type(kingdoms) ~= "table" then return end
    local set = {}
    for _, kingdom in ipairs(kingdoms) do set[kingdom] = true end
    for kingdom in pairs(allowed) do
      if not set[kingdom] then allowed[kingdom] = nil end
    end
  end

  -- 已经亮出的另一张牌也构成限制。
  if player.general ~= "anjiang" then restrict(cardKingdoms(room, player, currentCard(player, false))) end
  if player.deputyGeneral ~= "anjiang" then restrict(cardKingdoms(room, player, currentCard(player, true))) end
  -- 调用发生在引擎明置之前，本次要亮出的位置仍是 anjiang。
  if isDeputy ~= nil then
    local public = isDeputy and player.deputyGeneral or player.general
    if public == "anjiang" then restrict(cardKingdoms(room, player, currentCard(player, isDeputy))) end
  end

  local result = {}
  for _, kingdom in ipairs(stored) do
    if allowed[kingdom] then table.insert(result, kingdom) end
  end
  return #result > 0 and result or stored
end

local function recordEntry(room, player, kingdom)
  local main, deputy = currentCard(player, false), currentCard(player, true)
  Guest.recordEntry(room, main, kingdom, player)
  Guest.recordEntry(room, deputy, kingdom, player)
end

---本次要亮出的将牌本身是否支持该势力。用于响应时只提供真正可行的
---亮将选项，避免玩家选中后仍需再改选其他势力。
---@param player ServerPlayer
---@param isDeputy boolean
---@param kingdom string
---@return boolean
function M.cardSupports(player, isDeputy, kingdom)
  local kingdoms = cardKingdoms(player.room, player, currentCard(player, isDeputy))
  return kingdoms ~= nil and table.contains(kingdoms, kingdom)
end

-- 阵法召唤与〖将略〗共用。叛谍配将的候选是副将势力，明置主将时仍归真实势力。
function M.canRespondAs(player, isDeputy, kingdom)
  local options = M.options(player.room, player)
  if not options then return Identity.revealKingdom(player, isDeputy) == kingdom end
  if not isUnknown(player.kingdom) then return false end
  if not isDeputy then
    local name = currentCard(player, false)
    local cover = Identity.printedCover(player.room, name)
    if cover and table.contains(options, cover) then
      return Fk.generals[name].kingdom == kingdom
    end
  end
  return table.contains(options, kingdom) and M.cardSupports(player, isDeputy, kingdom)
end

---写入确定后的势力。明置流程由引擎随后读取该标记写入 player.kingdom；
---已经明置的角色（例如效果要求先确定势力，或死亡翻牌）则直接同步属性。
---@param room Room
---@param player ServerPlayer
---@param kingdom string
---@param forceProperty? boolean
function M.commit(room, player, kingdom, forceProperty)
  -- 配法记录在初始势力上，单亮副将时由 beforeReveal 切到假势力。
  local expected = Identity.realKingdom(room, currentCard(player, false), kingdom)
  room:setPlayerMark(player, "__heg_kingdom", expected)
  room:setPlayerMark(player, "__heg_init_kingdom", kingdom)
  player.tag.qiao_departed_kingdom = nil
  recordEntry(room, player, kingdom)
  M.clear(room, player)
  if forceProperty then
    room:setPlayerProperty(player, "kingdom", expected)
  elseif kingdom ~= "wild" and isUnknown(player.kingdom)
    and ((player.general ~= "anjiang" and not soldier(player.general))
      or (player.deputyGeneral ~= "anjiang" and not soldier(player.deputyGeneral))) then
    room:setPlayerProperty(player, "kingdom", kingdom)
  end
end

---死亡翻牌前确定势力：由死亡角色在全部合法候选中选择。仍为多候选时才询问；
---唯一候选直接采用。势力确定后不再保留延迟状态。
---@param player ServerPlayer
---@param publish boolean @ 君主直接翻面，普通死者由 revealGeneral 公布并处理超员。
---@return boolean
function M.resolveDeath(player, publish)
  local room = player.room
  if not M.pending(player) then return false end
  if not isUnknown(player.kingdom) then
    M.clear(room, player)
    return false
  end
  -- 野心家主将的死亡翻牌直接成为“野”，不从副将势力中另选。
  if player:getMark("__heg_wild") == 1 then
    M.commit(room, player, "wild", publish)
    return true
  end
  local options = M.options(room, player)
  if options == nil then return false end
  local choice = options[1]
  if #options > 1 then
    local Selection = require "packages.qiao.pkg.qiao_mode.rules.selection"
    choice = Selection.askKingdom(room, player, options)
  end
  if choice == nil then return false end
  M.commit(room, player, choice, publish)
  return true
end

---供响应类效果在亮将前固定本次声明的势力。仅接受候选内的势力。
---@param player ServerPlayer
---@param kingdom string
---@return boolean
function M.force(player, kingdom)
  if not M.includes(player, kingdom) then return false end
  player.tag[M.forceTag] = kingdom
  return true
end

---明置前解析势力。由引擎入口包装调用；未处于延迟状态时不做任何事。
---@param player ServerPlayer
---@param isDeputy boolean?
function M.prepareReveal(player, isDeputy)
  local room = player and player.room
  if room == nil then return end
  local forced = player.tag[M.forceTag]
  player.tag[M.forceTag] = nil
  if not M.pending(player) then return end
  if not isUnknown(player.kingdom) then
    M.clear(room, player)
    return
  end

  -- 野心家主将明置（含双亮与死亡翻牌）即成为“野”，不再从副将的常规势力中另选。
  if (not isDeputy or player.dead or player.tag.qiao_deferred_revealing_both)
    and player:getMark("__heg_wild") == 1 then
    M.clear(room, player)
    return
  end
  -- 已由君主死亡、嘉平归附或建国确定为野心家的角色，不重新选择常规势力。
  local intended = player:getMark("__heg_kingdom")
  if intended == "wild" or (player.role == "wild" and player:getMark("__heg_wild") ~= 1)
    or player:getMark("__heg_join_wild") ~= 0
    or player:getMark("__heg_construct_wild") ~= 0
    or player.tag.qiao_jiaping_country ~= nil then
    M.clear(room, player)
    return
  end

  -- 死亡翻牌或同时双亮时同时亮出主副将，不按单槽位收窄候选（适配自由选将无共同势力配将）。
  local slot = isDeputy
  if player.dead or player.tag.qiao_deferred_revealing_both then
    slot = nil
  end
  local legal = revealOptions(room, player, slot)
  if #legal == 0 then
    M.clear(room, player)
    return
  end
  local choice = forced
  if choice == nil or not table.contains(legal, choice) then
    local Selection = require "packages.qiao.pkg.qiao_mode.rules.selection"
    choice = Selection.askKingdom(room, player, legal)
  end
  if choice == nil then return end
  M.commit(room, player, choice)
end

---按响应对象指定的势力亮将；候选不含该势力时退回普通明置流程。
---@param player ServerPlayer
---@param isDeputy boolean
---@param kingdom string
function M.revealAs(player, isDeputy, kingdom)
  local slot = isDeputy and player.deputyGeneral or player.general
  if slot == "anjiang" then M.force(player, kingdom) end
  return player:revealGeneral(isDeputy)
end

---@param player ServerPlayer
---@param kingdom string
function M.revealGeneralsAs(player, kingdom)
  if player.general == "anjiang" or player.deputyGeneral == "anjiang" then
    M.force(player, kingdom)
  end
  return player:revealGenerals()
end

local installed = false

---全局包装一次；仅在汉晋房间且延迟选项仍存在时介入。
function M.install()
  if installed then return end
  installed = true
  local class = ServerPlayer
  if class == nil or type(class.revealGeneral) ~= "function" then
    local ok, mod = pcall(require, "ltk.server.serverplayer")
    if ok then class = mod end
  end
  if class == nil or type(class.revealGeneral) ~= "function" then return end
  local original = class.revealGeneral
  class.revealGeneral = function(self, isDeputy, noTrigger)
    if Modes.inRoom(self.room) and M.pending(self) then
      local slot = isDeputy and self.deputyGeneral or self.general
      if slot == "anjiang" then
        M.prepareReveal(self, isDeputy)
      end
    end
    return original(self, isDeputy, noTrigger)
  end
  local originalGenerals = class.revealGenerals
  if type(originalGenerals) == "function" then
    class.revealGenerals = function(self, ...)
      if Modes.inRoom(self.room) and M.pending(self)
        and self.general == "anjiang" and self.deputyGeneral == "anjiang" then
        self.tag.qiao_deferred_revealing_both = true
        local ok, res = pcall(originalGenerals, self, ...)
        self.tag.qiao_deferred_revealing_both = nil
        if not ok then error(res, 0) end
        return res
      end
      return originalGenerals(self, ...)
    end
  end
end

return M
