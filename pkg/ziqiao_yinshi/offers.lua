-- 隐士和普通牌先分配位置，再一次发完整候选。预留的普通牌不对任何人展示。
local Hermit = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.catalog"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.selection"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard"
local M = {}

-- 从所有实体牌位中无放回抽取隐士的位置，不按玩家设固定张数。
-- 普通桌未抽中隐士的框保持不变，锁定势力桌在分离候选时已排除全部隐士。
function M.deal(room, offers, hermits)
  if #hermits == 0 then return end
  local total = #room.general_pile
  for _, player in ipairs(room.players) do total = total + #offers[player] end
  local slots = table.simpleClone(hermits)
  for i = 1, total do table.insert(slots, i) end
  room:shuffleTable(slots)
  local saved = {}
  for _, player in ipairs(room.players) do
    local list = offers[player]
    local original = table.simpleClone(list)
    for i = 1, #list do
      local tile = table.remove(slots)
      if Hermit.code(tile) then list[i] = tile end
    end
    if table.contains(list, Hermit.ys006) then
      -- 嵇康持有者的每一个普通位置均可从含禁选势力的牌堆抽取。
      local deck = table.connect(room.general_pile, room:getTag(Hermit.reserveKey) or {}, original)
      room:shuffleTable(deck)
      for i, name in ipairs(list) do
        if not Hermit.code(name) then
          local nextName = table.remove(deck)
          Hermit.take(room, nextName)
          list[i] = nextName
        end
      end
    end
    local displaced = table.filter(original, function(name) return not table.contains(list, name) end)
    if #displaced > 0 then saved[player] = displaced end
  end
  room.ziqiaoYinshiReserves = saved
end

function M.release(room, player)
  local saved = room.ziqiaoYinshiReserves
  if saved and saved[player] then
    Hermit.returnUnused(room, saved[player])
    saved[player] = nil
  end
end

function M.canPair(player, state)
  return Selection.defaultPair(player.room, state.offers[player], state.kingdom, player)
end

-- 只移去发动的隐士。被消耗的格子保留在原位置，用于更新客户端图案；
-- 服务端的可选列表和回收列表中均不再包含它。
function M.consume(player, state, name)
  if not Hermit.code(name) or not table.removeOne(state.offers[player], name) then return false end
  state.removed[name] = true
  if state.spent then state.spent[name] = true end
  return true
end

local function replace(player, state, removing, replacements)
  local list, room = state.offers[player], player.room
  for i, name in ipairs(removing) do
    list[table.indexOf(list, name)] = replacements[i]
    Hermit.take(room, replacements[i])
  end
end

-- 只替换有效的备选位置。换下的实体牌留作本席预留牌，调试副本直接消失。
function M.assign(player, state, original, name)
  local room, list = player.room, state.offers[player]
  if not state.copies or not Selection.freeAssign(room) or not Selection.validFreeGeneral(name)
    or state.removed[name] or state.spent[name] then return false end
  local index = table.indexOf(list, original)
  if index < 1 then return false end
  local other = table.indexOf(list, name)
  if other > 0 then
    list[index], list[other] = name, original
    return true
  end

  room.ziqiaoYinshiReserves = room.ziqiaoYinshiReserves or {}
  local saved = room.ziqiaoYinshiReserves[player] or {}
  room.ziqiaoYinshiReserves[player] = saved
  if not Hermit.code(original) and not state.copies[original] then table.insert(saved, original) end
  state.copies[original], state.copies[name] = nil, nil
  if not Hermit.code(name) and not table.removeOne(saved, name) then
    if table.contains(room.general_pile, name) or table.contains(room:getTag(Hermit.reserveKey) or {}, name) then
      Hermit.take(room, name)
    else
      state.copies[name] = true
    end
  end
  list[index] = name
  state.failed[name] = nil
  return true
end

local function mentionsDamage(name)
  return table.find(Fk.generals[name]:getSkillNameList(), function(skill)
    local description = Fk:translate(":" .. skill, "zh_CN"):gsub("<[^>]*>", "")
    return description:find("伤害", 1, true) ~= nil
  end) ~= nil
end

function M.exchangeable(player, state)
  local map = {}
  if not table.contains(state.offers[player], Hermit.ys002) then return map end
  for _, name in ipairs(state.offers[player]) do
    if not Hermit.code(name) and mentionsDamage(name) then
      local entry = Guest.factionsOf(player.room, name, player)
      if entry then map[name] = entry.wild and { "wild" } or entry.kingdoms end
    end
  end
  return map
end

-- 预检与实际重铸使用同一套配将规则，只有提交时才移动实体牌。
local function reforgePlan(player, state, list, pool)
  local room = player.room
  local count = math.max(2, #list)
  local slots = {}
  for i = 1, count do slots[i] = i end
  local replacement = Selection.replacements(room, {}, slots, player, state.kingdom, false, pool)
  if not replacement then
    -- 极小将池可能没有整框替换量，保留原框中的普通牌，再从可用牌中补成一组。
    local keep = table.filter(list, function(name)
      -- 重铸会移去未发动的嵇康，不能把无合法势力的牌带回普通选将框。
      return not Hermit.code(name) and Guest.factionsOf(room, name, player) ~= nil
    end)
    for _, n in ipairs({ 1, 2 }) do
      local required = table.slice(slots, 1, n + 1)
      local fill = Selection.replacements(room, keep, required, player, state.kingdom, false, pool)
      if fill then
        local pair = Selection.firstLegalPair(room, table.connect(keep, fill), state.kingdom, player)
        -- 换版只决定可选组合。补牌及回收仍按牌堆中的实体版本处理。
        replacement = pair.slots or { pair.main, pair.deputy }
        for _, name in ipairs(table.connect(keep, fill)) do
          if #replacement < count then table.insertIfNeed(replacement, name) end
        end
        break
      end
    end
  end
  return replacement
end

function M.humin(player, state, names)
  local room, list = player.room, state.offers[player]
  if not table.contains(list, Hermit.ys002) then return false end
  local available, seen = M.exchangeable(player, state), {}
  for _, name in ipairs(names) do
    if not available[name] or #available[name] == 0 then return false end
    for _, kingdom in ipairs(available[name]) do
      if seen[kingdom] then return false end
      seen[kingdom] = true
    end
  end
  local replacements = Selection.replacements(room, list, names, player, state.kingdom)
  local reserve
  if not replacements or #names == 0 then
    -- 预留牌仍属于本框。先在副本上连同它们试算，失败时保留原候选和预留牌。
    local pool = Hermit.personalPool(player)
    replacements = Selection.replacements(room, list, names, player, state.kingdom, true, pool)
    if not replacements then return false end
    local nextList = table.filter(list, function(name)
      return name ~= Hermit.ys002 and not table.contains(names, name)
    end)
    for _, name in ipairs(replacements) do
      table.insert(nextList, name)
      table.removeOne(pool, name)
    end
    if not Selection.defaultPair(room, nextList, state.kingdom, player) then
      local plan = reforgePlan(player, state, nextList, pool)
      if not plan then return false end
      -- 其他席位也能同时重抽。在本席重铸或超时前保住需要的补牌。
      reserve = table.filter(plan, function(name) return not table.contains(nextList, name) end)
    end
    M.release(room, player)
  end
  M.consume(player, state, Hermit.ys002)
  replace(player, state, names, replacements)
  if reserve then
    for _, name in ipairs(reserve) do Hermit.take(room, name) end
    room.ziqiaoYinshiReserves = room.ziqiaoYinshiReserves or {}
    room.ziqiaoYinshiReserves[player] = reserve
  end
  if #names > 0 then Discard.add(room, Hermit.physical(state, names)) end
  return true
end

-- 只有确实无合法组合时才展示、重铸；通常用掉隐士不会补位。
function M.reforge(player, state)
  if M.canPair(player, state) then return false end
  local room, list = player.room, state.offers[player]
  M.release(room, player)
  local replacement = reforgePlan(player, state, list)
  if not replacement then return false end
  room:sendLog { type = "#ziqiao-yinshi-reforge", from = player.id,
    arg = table.concat(table.map(list, function(name) return Fk:translate(name) end), "、") }
  local discarded = table.filter(list, function(name)
    return not Hermit.code(name) and not table.contains(replacement, name)
  end)
  Discard.add(room, Hermit.physical(state, discarded))
  for _, name in ipairs(replacement) do Hermit.take(room, name) end
  state.offers[player] = replacement
  -- 通常仅替换活跃格；若仅剩一格仍凑不成双将，借用一个已移去的空格。
  local vacancies = #replacement - #list
  for _, name in ipairs(state.slots) do
    if vacancies > 0 and state.removed[name] then
      state.removed[name] = nil
      vacancies = vacancies - 1
    elseif vacancies < 0 and not state.removed[name] and not table.contains(replacement, name) then
      -- 同样禁选，但区别于 consume 写入的 true，重铸空位不能显示「已发动」。
      state.removed[name] = "reforge"
      vacancies = vacancies + 1
    end
  end
  return true
end

return M
