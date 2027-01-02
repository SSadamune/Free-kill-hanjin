-- 汉晋大小势力公共查询适配。
--
-- 只对 ziqiao_heg_mode 生效：
--   * 势力人数查询排除已移出游戏的角色；
--   * 存在已确定势力的【玉玺】持有者时，所有持有者所属势力均为大势力，
--     其余势力为小势力（可同时有多个持有势力）。
--
-- 保留原始 room.alive_players：汉晋胜负判定和自然野心家
-- 人数预演仍须把移出角色计入。这里只在这些查询的返回值上做局部过滤，因此
-- 其它模式以及胜负例外保持原行为。仍以 #room.players 作分母的调用方
-- （如阵法召唤阈值、battle_royal）不属于本次公共查询，另见交回说明。
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local WildLord = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wild_lord"
local H = require "packages.hegemony.util"

local M = {}
local installed = false

local JADE_SEAL = "ziqiao__jade_seal"

local function isZiqiaoRoom(room)
  return room ~= nil and type(room.getSettings) == "function"
    and Modes.inRoom(room)
end

local function hasJadeSeal(player)
  for _, id in ipairs(player:getCardIds(Player.Equip)) do
    local card = player:getVirtualEquip(id) or Fk:getCardById(id)
    if card ~= nil and (card.name == JADE_SEAL or card.trueName == "jade_seal") then
      return true
    end
  end
  return false
end

--- 返回所有存活、未移出且势力已确定的玉玺持有势力。
local function jadeKingdoms(room)
  local kingdoms, any = {}, false
  for _, player in ipairs(room.alive_players or {}) do
    if not player:isRemoved() and hasJadeSeal(player) then
      local kingdom = H.getKingdom(player)
      if kingdom ~= nil and kingdom ~= "" and kingdom ~= "unknown" then
        kingdoms[kingdom] = true
        any = true
      end
    end
  end
  return kingdoms, any
end

-- 供同一次查询批量判定。按汉晋实体【玉玺】、上游首个固定大势力
-- （含〖伪帝〗）、人数最多且至少两人的顺序，避免逐人反复扫描全桌。
local function bigKingdomTest(room)
  local kingdoms, any = jadeKingdoms(room)
  if any then return function(p) return kingdoms[H.getKingdom(p)] end end

  for _, skill in ipairs(room.status_skills[H.BigKingdomSkill] or {}) do
    for _, owner in ipairs(room.alive_players) do
      if skill:getFixed(owner) then
        return function(p) return H.compareKingdomWith(owner, p) end
      end
    end
  end

  local counts = H.getKingdomPlayersNum(room)
  local largest = 2
  for _, n in pairs(counts) do largest = math.max(largest, n) end
  return function(p) return counts[H.getKingdom(p)] == largest end
end

-- 只在有在场大势力角色时才有小势力。未确定势力的在场角色也可属于小势力。
function M.groups(room)
  local query = PublicState.currentQuery(room)
  if query and query.big then return query.big, query.small end
  local isBig = bigKingdomTest(room)
  local big, small = {}, {}
  for _, p in ipairs(room.alive_players) do
    if not p:isRemoved() then
      if p.kingdom ~= "unknown" and isBig(p) then
        big[p] = true
      else
        small[p] = true
      end
    end
  end
  if not next(big) then small = {} end
  if query then query.big, query.small = big, small end
  return big, small
end

function M.sameSize(room, player)
  local big, small = M.groups(room)
  if big[player] then return big end
  if small[player] then return small end
  return {}
end

--- 统计需要从原查询结果中扣除的移出角色数。
local function removedCounts(room, includeDead)
  local result = {}
  local list = includeDead and (room.players or {}) or (room.alive_players or {})
  for _, player in ipairs(list) do
    if player:isRemoved() then
      local kingdom = H.getKingdom(player)
      if kingdom ~= nil and kingdom ~= "" and kingdom ~= "unknown" then
        result[kingdom] = (result[kingdom] or 0) + 1
      end
    end
  end
  return result
end

--- 只计在场且已确定的势力。按国号或归附关系合并同一阵营，独立野心家各计一次。
--- @param exclude? Player 排除该角色已确定的势力（〖密诏〗）
function M.countPresent(exclude)
  local room = Fk:currentRoom()
  if not room then return 0 end
  local own = exclude and H.getKingdom(exclude)
  local seen, count = {}, 0
  for _, p in ipairs(room:getPresentPlayers()) do
    local key = H.getKingdom(p)
    if key and key ~= "" and key ~= "unknown" and key ~= own and not seen[key] then
      seen[key] = true
      count = count + 1
    end
  end
  return count
end

-- 人数表可保留人数为零的势力键。比较场上最少人数时只计有人的势力。
function M.isLeastPopulous(room, player)
  local counts = H.getKingdomPlayersNum(room)
  local own = counts[H.getKingdom(player)]
  if not own or own <= 0 then return false end
  for _, count in pairs(counts) do
    if count > 0 and count < own then return false end
  end
  return true
end

function M.install()
  if installed then return end
  installed = true

  local originalKingdom = H.getKingdomPlayersNum
  local originalSame = H.getSameKingdomPlayersNum
  local originalBig = H.isBigKingdomPlayer
  local originalSmall = H.isSmallKingdomPlayer
  local originalGetKingdom = H.getKingdom

  H.getKingdom = function(player)
    if player.kingdom == "wild" and isZiqiaoRoom(Fk:currentRoom()) then
      -- 君司马懿的势力名固定为“野”，不占用普通野心家的国号。
      if WildLord.isPublicMember(player) then
        return "wild"
      end
      if player.role_shown and table.contains(H.wildKingdoms, player.role) then
        return player.role
      end
      -- 独立野心家用两端都已知的角色 ID 区分，临时身份不表示势力。
      return "ziqiao_independent_wild_" .. player.id
    end
    return originalGetKingdom(player)
  end

  H.getKingdomPlayersNum = function(room, includeDead)
    local result = originalKingdom(room, includeDead)
    if isZiqiaoRoom(room) then
      for kingdom, count in pairs(removedCounts(room, includeDead)) do
        -- 即使扣到 0 也保留键：上游存在 `mapper[kingdom] < number` 的锁定调用，
        -- 返回 nil 会直接报错；0 与原始 mapper 中已知势力的存在语义一致。
        result[kingdom] = math.max(0, (result[kingdom] or 0) - count)
      end
    end
    return result
  end

  H.getSameKingdomPlayersNum = function(room, player, kingdom, includeDead)
    local result = originalSame(room, player, kingdom, includeDead)
    if isZiqiaoRoom(room) then
      local key = kingdom
      if player ~= nil then key = H.getKingdom(player) end
      if key ~= nil and key ~= "" and key ~= "unknown" then
        local removed = 0
        local list = includeDead and (room.players or {}) or (room.alive_players or {})
        for _, other in ipairs(list) do
          if other:isRemoved() and H.getKingdom(other) == key then
            removed = removed + 1
          end
        end
        result = math.max(0, result - removed)
      end
    end
    return result
  end

  H.isBigKingdomPlayer = function(player)
    if player == nil then return originalBig(player) end
    local room = Fk:currentRoom()
    if not isZiqiaoRoom(room) then return originalBig(player) end
    if player:isRemoved() then return false end
    -- 插入死亡后事件仍可能引用死者。其势力已无人时人数表没有该键，
    -- 直接按在场人数比较，不能给人数表补键影响势力种数。
    if player.dead then
      return player.kingdom ~= "unknown" and bigKingdomTest(room)(player) == true
    end
    if PublicState.currentQuery(room) then
      local big = M.groups(room)
      return big[player] == true
    end

    local kingdoms, any = jadeKingdoms(room)
    if not any then return originalBig(player) end

    local kingdom = H.getKingdom(player)
    return kingdom ~= nil and kingdom ~= "" and kingdom ~= "unknown"
      and kingdoms[kingdom] == true
  end

  H.isSmallKingdomPlayer = function(player)
    if player == nil then return originalSmall(player) end
    local room = Fk:currentRoom()
    if not isZiqiaoRoom(room) then return originalSmall(player) end
    if player:isRemoved() then return false end
    if PublicState.currentQuery(room) and not player.dead then
      local _, small = M.groups(room)
      return small[player] == true
    end

    local _, any = jadeKingdoms(room)
    if any then return not H.isBigKingdomPlayer(player) end
    return originalSmall(player)
  end
end

return M
