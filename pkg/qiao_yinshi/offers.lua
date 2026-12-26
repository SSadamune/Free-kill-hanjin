-- 隐士和普通牌先分配位置，再一次发完整候选。预留的普通牌不对任何人展示。
local Hermit = require "packages.qiao.pkg.qiao_yinshi.catalog"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.selection"
local Discard = require "packages.qiao.pkg.qiao_mode.rules.general_discard"
local M = {}

-- 从所有实体牌位中无放回抽取隐士的位置，不按玩家设固定张数。
-- 沿用原先发牌器对普通桌和锁定桌的分配，未抽中隐士的框完全不变。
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
  room.qiaoYinshiReserves = saved
end

function M.release(room, player)
  local saved = room.qiaoYinshiReserves
  if saved and saved[player] then
    Hermit.returnUnused(room, saved[player])
    saved[player] = nil
  end
end

function M.canPair(player, state)
  return Selection.firstLegalPair(player.room, state.offers[player], state.kingdom, player)
end

-- 只移去发动的隐士。被消耗的格子保留在原位置，用于更新客户端图案；
-- 服务端的可选列表和回收列表中均不再包含它。
function M.consume(player, state, name)
  if not Hermit.code(name) or not table.removeOne(state.offers[player], name) then return false end
  state.removed[name] = true
  return true
end

local function replace(player, state, removing, replacements)
  local list, room = state.offers[player], player.room
  for i, name in ipairs(removing) do
    list[table.indexOf(list, name)] = replacements[i]
    Hermit.take(room, replacements[i])
  end
end

function M.decline(player, state)
  local room, list = player.room, state.offers[player]
  local invalid = table.filter(list, function(name)
    return not Hermit.code(name) and not Guest.factionsOf(room, name)
  end)
  if #invalid > 0 then
    M.release(room, player)
    local deck = table.simpleClone(room.general_pile)
    room:shuffleTable(deck)
    local replacements = Selection.replacements(room, list, invalid, player, state.kingdom)
      or table.slice(deck, 1, #invalid + 1)
    if #replacements < #invalid then return false end
    replace(player, state, invalid, replacements)
    Hermit.returnUnused(room, invalid)
  end
  state.pending = false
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
  if not replacements then
    M.release(room, player)
    replacements = Selection.replacements(room, list, names, player, state.kingdom, true)
  end
  if not replacements then return false end
  M.consume(player, state, Hermit.ys002)
  replace(player, state, names, replacements)
  if #names > 0 then Discard.add(room, names) end
  return true
end

-- 只有确实无合法组合时才展示、重铸；通常用掉隐士不会补位。
function M.reforge(player, state)
  if state.pending or M.canPair(player, state) then return false end
  local room, list = player.room, state.offers[player]
  M.release(room, player)
  local count = math.max(2, #list)
  local slots = {}
  for i = 1, count do slots[i] = i end
  local replacement = Selection.replacements(room, {}, slots, player, state.kingdom)
  if not replacement then
    -- 极小将池可能没有整框替换量，保留原框中的普通牌，再从可用牌中补成一组。
    local keep = table.filter(list, function(name) return not Hermit.code(name) end)
    for _, n in ipairs({ 1, 2 }) do
      local required = table.slice(slots, 1, n + 1)
      local fill = Selection.replacements(room, keep, required, player, state.kingdom)
      if fill then
        local pair = Selection.firstLegalPair(room, table.connect(keep, fill), state.kingdom, player)
        replacement = { pair.main, pair.deputy }
        for _, name in ipairs(table.connect(keep, fill)) do
          if #replacement < count then table.insertIfNeed(replacement, name) end
        end
        break
      end
    end
  end
  if not replacement then return false end
  room:sendLog { type = "#qiao-yinshi-reforge", from = player.id,
    arg = table.concat(table.map(list, function(name) return Fk:translate(name) end), "、") }
  local discarded = table.filter(list, function(name)
    return not Hermit.code(name) and not table.contains(replacement, name)
  end)
  Discard.add(room, discarded)
  for _, name in ipairs(replacement) do Hermit.take(room, name) end
  state.offers[player] = replacement
  -- 通常仅替换活跃格；若仅剩一格仍凑不成双将，借用一个已移去的空格。
  local vacancies = #replacement - #list
  for _, name in ipairs(state.slots) do
    if vacancies > 0 and state.removed[name] then
      state.removed[name] = nil
      vacancies = vacancies - 1
    elseif vacancies < 0 and not state.removed[name] and not table.contains(replacement, name) then
      -- 将池只能凑回较少的候选时，保留灰掉的空位，不能再从这里选择旧牌。
      state.removed[name] = true
      vacancies = vacancies + 1
    end
  end
  return true
end

return M
