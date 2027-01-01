-- 隐士候选、个人权限和被势力筛掉的普通牌均限于本局。
-- 禁用的分包、禁用的武将、君主、野心家替换等限制不受〖任我〗影响。
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local M = { mark = "@@ziqiao_renwo", reserveKey = "ziqiao_renwo_reserve" }
local conversionKey = "ziqiao_renwo_faction_excluded"
local codes = {}
for i = 1, 6 do
  local code = string.format("ys%03d", i)
  local id = "ziqiao_heg__" .. code
  codes[id], M[code] = code, id
end

function M.code(name)
  return codes[name]
end

function M.canOccupy(name, deputy)
  return not codes[name] or (deputy and name == M.ys005)
end

function M.renwo(player)
  return player and player.getMark and player:getMark(M.mark) ~= 0
end

function M.kingdoms(room)
  local candidates = room:getBanner("ziqiao_candidate_kingdoms")
  if type(candidates) == "table" and #candidates > 0 then return candidates end
  local kingdoms = table.simpleClone(room:getBanner("all_kingdoms") or {})
  table.insertTableIfNeed(kingdoms, room:getBanner("ziqiao_banned_kingdoms") or {})
  return #kingdoms > 0 and kingdoms or Ban.kingdoms
end

function M.allowedFor(room, player)
  return M.renwo(player) and M.kingdoms(room) or room:getBanner("all_kingdoms") or {}
end

function M.extract(room, locked)
  local candidates, ordinary = {}, {}
  local disabled = table.contains(room.disabled_packs or {}, "ziqiao_yinshi")
  for _, name in ipairs(room.general_pile) do
    if not codes[name] then
      table.insert(ordinary, name)
    elseif not locked and not disabled and not table.contains(room.disabled_generals or {}, name) then
      table.insertIfNeed(candidates, name)
    end
  end
  room.general_pile = ordinary
  room.ziqiaoYinshiDrafted = true
  room:setTag(M.reserveKey, {})
  room:setTag(conversionKey, {})
  return candidates
end

function M.reserve(room, plan)
  -- 普通将池先占牌位。开启同名替换时，禁选版本不能再从备牌发给另一席。
  local extra, occupied, convertible = {}, {}, {}
  local separate = room:getSettings("disableSameConvert")
  local function slot(g) return separate and g.name or g.trueName end
  for _, name in ipairs(plan.kept) do occupied[slot(Fk.generals[name])] = true end
  for _, name in ipairs(plan.excluded) do
    local g = Fk.generals[name]
    if g and not codes[name] and g.kingdom ~= "wild" and not g.hidden and not g.total_hidden
      and not table.contains(room.disabled_generals or {}, name)
      and not table.contains(room.disabled_packs or {}, g.package.name)
      and table.find(Ban.affiliations(g), function(k) return table.contains(M.kingdoms(room), k) end) then
      -- 在合并全房禁用名单前记下仅被势力筛掉的版本。同名牌位已占用时仍可换版，不能再发一张。
      if not separate then convertible[name] = true end
      if not occupied[slot(g)] then
        occupied[slot(g)] = true
        table.insert(extra, name)
      end
    end
  end
  room:setTag(conversionKey, convertible)
  room:setTag(M.reserveKey, extra)
end

function M.canConvert(room, player, name)
  return M.renwo(player) and (room:getTag(conversionKey) or {})[name] == true
end

function M.pool(room, player)
  if not M.renwo(player) then return room.general_pile or {} end
  return table.connect(room.general_pile, room:getTag(M.reserveKey) or {})
end

-- 本席被挤出的实体牌仍可供本席补牌，不提前释放给其他席位。
function M.personalPool(player)
  local room = player.room
  local pool = table.simpleClone(M.pool(room, player))
  local saved = room.ziqiaoYinshiReserves and room.ziqiaoYinshiReserves[player] or {}
  for _, name in ipairs(saved) do
    if M.renwo(player) or not table.contains(room.disabled_generals, name) then
      table.insertIfNeed(pool, name)
    end
  end
  return pool, saved
end

-- 自由选将可以指定将池外的牌，包括已发给其他人的牌。其副本不能进入实体牌堆。
function M.physical(state, names)
  if not state or not state.copies then return names end
  return table.filter(names, function(name) return not state.copies[name] end)
end

function M.take(room, name)
  while table.removeOne(room.general_pile, name) do end
  local extra = room:getTag(M.reserveKey)
  if extra and table.removeOne(extra, name) then room:setTag(M.reserveKey, extra) end
end

function M.returnUnused(room, names)
  local normal, extra = {}, room:getTag(M.reserveKey) or {}
  for _, name in ipairs(names) do
    if not codes[name] then
      if table.contains(room.disabled_generals or {}, name) then
        table.insertIfNeed(extra, name)
      else
        table.insertIfNeed(normal, name)
      end
    end
  end
  room:setTag(M.reserveKey, extra)
  if #normal > 0 then room:returnToGeneralPile(normal, "random") end
end

Fk:loadTranslationTable {
  [M.mark] = "嵇康",
  [":" .. M.mark] = "本局可选禁选势力的武将。启用客将时，选将和变更武将均可使用禁选及非禁选势力的客籍。",
}
return M
