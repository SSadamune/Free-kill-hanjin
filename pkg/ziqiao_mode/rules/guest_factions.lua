-- 客将 factions and per-room resolved general affiliations.
--
-- The engine's `kingdom` / `subkingdom` fields only describe printed
-- affiliations. A guest general keeps them unchanged; this module records the
-- guest factions separately and resolves, per room, which regular factions a
-- general may actually use. The result is stored on the native Room tag so that
-- dealing, the selection UI, server-side pairing checks, the initial kingdom
-- choice and later general draws all read the same decision.
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local M = {}

M.guests = {} -- general name -> guest regular kingdoms
M.key = "ziqiao_general_factions_v1"
M.guest_key = "ziqiao_guest_generals_v1"
M.settingKey = "ziqiao_guest_replacement"
local enteredKey = "ziqiao_entered_guest_generals_v1"

function M.replacementEnabled(room)
  return not room or type(room.getSettings) ~= "function" or room:getSettings(M.settingKey) ~= false
end

local function validKingdoms(kingdoms)
  assert(type(kingdoms) == "table", "Guest factions must be a list")
  local result = {}
  for _, kingdom in ipairs(kingdoms) do
    assert(table.contains(Ban.kingdoms, kingdom), "Invalid guest kingdom: " .. tostring(kingdom))
    table.insertIfNeed(result, kingdom)
  end
  assert(#result > 0, "A guest general must have at least one guest faction")
  return result
end

---Register the guest factions printed on a general.
---@param name string
---@param kingdoms string[]
---@return string[]
function M.registerGuest(name, kingdoms)
  assert(type(name) == "string" and name ~= "", "Invalid guest general name")
  local list = validKingdoms(kingdoms)
  assert(not M.guests[name], "Duplicate guest faction registration: " .. name)
  M.guests[name] = list
  return table.simpleClone(list)
end

---@param name string
---@return string[]
function M.guestKingdoms(name)
  return table.simpleClone(M.guests[name] or {})
end

---Return the catalog's registered guest factions by general name.
---@return table<string, string[]>
function M.registeredInPackage(packageName)
  local package = Fk.packages[packageName]
  if not package then return {} end
  local factions = {}
  for _, general in ipairs(package.generals) do
    if M.guests[general.name] and not general.total_hidden then
      factions[general.name] = M.guestKingdoms(general.name)
    end
  end
  return factions
end

---Resolve one general against this game's allowed kingdoms.
---
---Keep the allowed original factions and enable allowed guest factions when
---any original faction is unavailable. Wild originals retain their own rules.
---@param name string
---@param allowed string[]
---@param replacementEnabled? boolean
---@return table? @ { name, source = "original"|"mixed"|"guest"|"wild", kingdoms, guestKingdoms?, guest?, wild? }
function M.resolve(name, allowed, replacementEnabled)
  local general = Fk.generals[name]
  if not general then return nil end
  if general.kingdom == "wild" then
    return { name = name, source = "wild", kingdoms = {}, wild = true }
  end
  local printed = Ban.affiliations(general)
  local kingdoms = table.filter(printed, function(kingdom)
    return table.contains(allowed, kingdom)
  end)
  if replacementEnabled ~= false and #kingdoms < #printed then
    local guest = table.filter(M.guests[name] or {}, function(kingdom)
      return table.contains(allowed, kingdom) and not table.contains(kingdoms, kingdom)
    end)
    if #guest > 0 then
      local source = #kingdoms > 0 and "mixed" or "guest"
      table.insertTable(kingdoms, guest)
      return { name = name, source = source, kingdoms = kingdoms, guestKingdoms = guest, guest = true }
    end
  end
  if #kingdoms > 0 then
    return { name = name, source = "original", kingdoms = kingdoms }
  end
end

local function activeGuestKingdoms(entry)
  return entry and (entry.guestKingdoms or (entry.source == "guest" and entry.kingdoms)) or {}
end

---The card face shows retained original affiliations and all registered guest
---badges. Pairing and redraw eligibility use the filtered resolution.
function M.displayFactions(entry)
  local guest = activeGuestKingdoms(entry)
  if #guest == 0 then return nil end
  local factions = table.filter(entry.kingdoms, function(kingdom)
    return not table.contains(guest, kingdom)
  end)
  for _, kingdom in ipairs(M.guests[entry.name] or {}) do
    table.insertIfNeed(factions, kingdom)
  end
  return factions
end

--- 牌面势力字与阴阳鱼绘制只取本局可用势力；entry.kingdoms 已在解析时
--- 过滤禁用项。与 displayFactions 的客将徽记全集分开。
function M.resolvedFactions(entry)
  if entry == nil then return nil end
  local kingdoms = table.simpleClone(entry.kingdoms or {})
  return #kingdoms > 0 and kingdoms or nil
end

function M.replacementFactionsForDisplay(allowed)
  local factions = {}
  for name in pairs(M.guests) do
    factions[name] = M.displayFactions(M.resolve(name, allowed, true))
  end
  return factions
end

---Persist this game's resolved affiliations on the native Room.
---@param room Room
---@param factions table<string, table>
function M.store(room, factions)
  local guests = {}
  for name, entry in pairs(factions) do
    local copy = {
      name = name,
      source = entry.source,
      kingdoms = table.simpleClone(entry.kingdoms or {}),
    }
    local guest = activeGuestKingdoms(entry)
    if #guest > 0 then
      copy.guest = true
      copy.guestKingdoms = table.simpleClone(guest)
    end
    if entry.wild then copy.wild = true end
    factions[name] = copy
    if copy.guest then table.insert(guests, name) end
  end
  table.sort(guests)
  room:setTag(M.key, factions)
  room:setTag(M.guest_key, guests)
  room:setTag(enteredKey, {})
  return factions
end

---Add resolutions for names that entered through another path (for example a
---redraw replacement already present in the pile).
---@param room Room
---@param names string[]
function M.ensure(room, names)
  local map = room:getTag(M.key) or {}
  local allowed = room:getBanner("all_kingdoms") or {}
  local changed = false
  for _, name in ipairs(names) do
    if not map[name] then
      local entry = M.resolve(name, allowed, M.replacementEnabled(room))
      if entry then
        map[name] = entry
        changed = true
        if entry.guest then
          local guests = room:getTag(M.guest_key) or {}
          table.insertIfNeed(guests, name)
          table.sort(guests)
          room:setTag(M.guest_key, guests)
        end
      end
    end
  end
  if changed then room:setTag(M.key, map) end
  return map
end

-- 〖任我〗的“禁选势力的武将”包括该势力的客将。选将和变更均按候选势力取客籍。
-- 不重写全局的客籍表；同一张牌对另一位玩家仍按通常规则判断。
function M.personal(room, name, selecting)
  local g = Fk.generals[name]
  if not g or Hermit.code(name) then return nil end
  if g.kingdom == "wild" then return { name = name, source = "wild", kingdoms = {}, wild = true } end
  local all = Hermit.kingdoms(room)
  local settled = room:getBanner("ziqiao_selection_finished") and not selecting
  local allowed = settled and (room:getBanner("all_kingdoms") or {}) or all
  -- 确定势力后，升变、珠联、效忠只补回该牌入场时实际使用的禁选客籍。
  local entered = settled and (room:getTag(enteredKey) or {})[name]
  local kingdoms = table.filter(Ban.affiliations(g), function(k) return table.contains(all, k) end)
  local guests = M.replacementEnabled(room) and table.filter(M.guests[name] or {}, function(k)
    return (k == entered or table.contains(allowed, k)) and not table.contains(kingdoms, k)
  end) or {}
  if #guests == 0 then
    if #kingdoms > 0 then return { name = name, kingdoms = kingdoms, source = "original" } end
    return nil
  end
  local source = #kingdoms > 0 and "mixed" or "guest"
  table.insertTable(kingdoms, guests)
  return { name = name, source = source, kingdoms = kingdoms, guestKingdoms = guests, guest = true }
end

function M.factionsOf(room, name, player, changing)
  if name == Hermit.ys005 then
    return { name = name, source = "deputy", kingdoms = Hermit.allowedFor(room, player) }
  end
  if Hermit.renwo(player) then
    local Deferred = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom"
    return M.personal(room, name, changing or Deferred.awaitingDeclaration(room, player, name))
  end
  local map = room:getTag(M.key)
  if map and map[name] then return map[name] end
  local allowed = room:getBanner("all_kingdoms") or {}
  return M.resolve(name, allowed, M.replacementEnabled(room))
end

--- 局中按武将牌统计或匹配势力。自由选将记录可能额外含有禁选本籍，
--- 〖任我〗等个人换将权限也不改变全桌可用势力。
function M.availableKingdoms(room, name)
  local entry = M.factionsOf(room, name)
  if not entry or entry.wild then return {} end
  local allowed = room:getBanner("all_kingdoms") or {}
  return table.filter(entry.kingdoms, function(k) return table.contains(allowed, k) end)
end

---@param room Room
---@param name string
---@return boolean
function M.isGuest(room, name)
  return #activeGuestKingdoms(M.factionsOf(room, name)) > 0
end

function M.redrawEnabled(room)
  return not Modes.isLocked(room:getSettings("gameMode"))
end

-- 发牌、自由换入和重抽后的候选都按印刷主势力判断。客籍只影响配将资格。
function M.canRedraw(room, name, player)
  local general = Fk.generals[name]
  if not general or general.kingdom == "wild" or Hermit.code(name) or Hermit.renwo(player)
    or not M.redrawEnabled(room) then return false end
  local printed = Ban.affiliations(general)
  local allowed = room:getBanner("all_kingdoms") or {}
  return #printed > 0 and not table.find(printed, function(k) return table.contains(allowed, k) end)
end

--- 记录武将牌在本局按客籍进入场上的身份。交换、明暗置和角色势力变化不重记。
--- 同时有原有主势力和客籍时，按实际用于入场的势力判定。
function M.recordEntry(room, name, kingdom, player, changing)
  if not M.replacementEnabled(room) then return end
  local entry = M.factionsOf(room, name, player, changing)
  local guest = activeGuestKingdoms(entry)
  if kingdom == nil and entry and entry.source == "guest" then kingdom = guest[1] end
  local isGuest = kingdom ~= nil and table.contains(guest, kingdom)
  local entered = room:getTag(enteredKey) or {}
  local affiliation = isGuest and kingdom or nil
  if entered[name] == affiliation then return end
  entered[name] = affiliation
  room:setTag(enteredKey, entered)
end

function M.enteredAsGuest(room, name)
  return (room:getTag(enteredKey) or {})[name] ~= nil
end

---@param room Room
---@param names string[]
---@return string[]
function M.redrawCandidates(room, names, player, failed)
  return table.filter(names, function(name)
    return not (failed and failed[name]) and M.canRedraw(room, name, player)
  end)
end

---Legal initial kingdoms for a selected main/deputy pair.
---Uses the per-room resolution, not the engine's global general definitions.
---@param room Room
---@param main string
---@param deputy string
---@param allowed? string[]
---@return string[]
function M.pairKingdoms(room, main, deputy, allowed, player)
  if type(main) ~= "string" or type(deputy) ~= "string" or main == deputy then return {} end
  if not Hermit.canOccupy(main, false) or not Hermit.canOccupy(deputy, true) then return {} end
  allowed = allowed or Hermit.allowedFor(room, player)
  local first = M.factionsOf(room, main, player)
  local second = M.factionsOf(room, deputy, player)
  if not first or not second then return {} end
  if second.wild then return {} end
  if first.wild then
    return table.filter(second.kingdoms, function(k) return table.contains(allowed, k) end)
  end
  return table.filter(first.kingdoms, function(k)
    return table.contains(allowed, k) and table.contains(second.kingdoms, k)
  end)
end

---@param room Room
---@param main string
---@param deputy string
---@return boolean
function M.canPair(room, main, deputy)
  return #M.pairKingdoms(room, main, deputy) > 0
end

---Legal initial kingdoms for a free-assigned pair.
---
---Free assignment ignores the room's faction bans and the normal pairing rule,
---but the initial kingdom still comes from the two generals' printed
---affiliations: their intersection when they share one, otherwise the union of
---both, so the player can pick either general's actual original faction. A wild
---general contributes no regular kingdom and may also be the deputy.
---@param room Room
---@param main string
---@param deputy string
---@return string[]
function M.freePairKingdoms(room, main, deputy)
  if main == deputy or not Hermit.canOccupy(main, false) or not Hermit.canOccupy(deputy, true) then return {} end
  local a, b = Fk.generals[main], Fk.generals[deputy]
  if not (a and b) then return {} end
  local first = a.kingdom == "wild" and {} or Ban.affiliations(a)
  local second = b.kingdom == "wild" and {} or Ban.affiliations(b)
  local common = table.filter(first, function(kingdom)
    return table.contains(second, kingdom)
  end)
  if #common > 0 then return common end
  -- No shared faction: keep both generals' actual original affiliations so the
  -- existing kingdom dialog can ask the player to pick one.
  local result = table.simpleClone(first)
  for _, kingdom in ipairs(second) do table.insertIfNeed(result, kingdom) end
  return result
end

---Deterministic kingdom when a free-assigned pair has no printed affiliation at
---all (for example two wild generals). Prefer this game's first allowed kingdom,
---then the first built-in regular kingdom.
---@param room Room
---@return string
function M.fallbackKingdom(room)
  local allowed = room:getBanner("all_kingdoms") or {}
  return allowed[1] or Ban.kingdoms[1]
end

---Fill in faction data for a free-assigned pair. Existing resolutions are
---authoritative and keep their source, so a normal guest faction is never
---replaced. When the normal rule had no result, also add the general's printed
---affiliations to the existing entry so the chosen fallback kingdom is visible
---to later lookups. A name outside the permitted factions has no resolution, so
---it gets a printed-affiliation entry directly.
---@param room Room
---@param names string[]
function M.ensureFree(room, names)
  local map = room:getTag(M.key) or {}
  local allowed = room:getBanner("all_kingdoms") or {}
  for _, name in ipairs(names) do
    local general = Fk.generals[name]
    if general then
      local entry = map[name] or M.resolve(name, allowed, M.replacementEnabled(room))
      if not entry then
        if general.kingdom == "wild" then
          entry = { name = name, source = "wild", kingdoms = {}, wild = true }
        else
          entry = { name = name, source = "original", kingdoms = {} }
        end
      end
      if general.kingdom ~= "wild" then
        for _, kingdom in ipairs(Ban.affiliations(general)) do
          table.insertIfNeed(entry.kingdoms, kingdom)
        end
      end
      map[name] = entry
    end
  end
  room:setTag(M.key, map)
end

---@param room Room
---@param names string[]
---@return table[] @ { main, deputy, kingdoms }
function M.legalPairs(room, names)
  local result = {}
  for i = 1, #names do
    for j = i + 1, #names do
      local kingdoms = M.pairKingdoms(room, names[i], names[j])
      if #kingdoms > 0 then
        table.insert(result, { main = names[i], deputy = names[j], kingdoms = kingdoms })
      else
        kingdoms = M.pairKingdoms(room, names[j], names[i])
        if #kingdoms > 0 then
          table.insert(result, { main = names[j], deputy = names[i], kingdoms = kingdoms })
        end
      end
    end
  end
  return result
end

---@param room Room
---@param names string[]
---@return table?
function M.firstLegalPair(room, names)
  return M.legalPairs(room, names)[1]
end

return M
