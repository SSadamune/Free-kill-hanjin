-- 两张普通司马懿共享唯一的野君，势力名固定为“野”；暗置成员只记录待公布的归属。
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local M = { general = "ziqiao_heg__em_am_wei002_jin009", skill = "ziqiao__skill_em_am_wei002_jin009_1" }

M.PUBLIC_MEMBER = "ziqiao_jiaping_member"

function M.isPublicMember(player)
  return player.kingdom == "wild" and player:getMark(M.PUBLIC_MEMBER) ~= 0
end

function M.taken(room)
  return room:getTag("ziqiao_jiaping_taken") or table.find(room.players, function(p) return p.general == M.general end)
end

-- 正常选将和客将替换已确定实际入场势力，魏、晋底牌各自沿用这一结果；
-- 延迟确定势力时按配将候选与该将牌实际支持的魏/晋势力交集判断。
function M.originKingdoms(room, player, main)
  local factions = Guest.factionsOf(room, main, player)
  local Deferred = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom"
  local pending = Deferred.options(room, player)
  if pending ~= nil then
    local result = {}
    for _, kingdom in ipairs(pending) do
      if (kingdom == "wei" or kingdom == "jin")
        and ((factions and table.contains(factions.kingdoms, kingdom))
          or (factions == nil and Fk.generals[main] and Fk.generals[main].kingdom == kingdom)) then
        table.insert(result, kingdom)
      end
    end
    return result
  end
  local expected = player:getMark("__heg_kingdom")
  if (expected == "wei" or expected == "jin") and factions and table.contains(factions.kingdoms, expected) then
    return { expected }
  end
  local printed = Fk.generals[main] and Fk.generals[main].kingdom
  return printed and { printed } or {}
end

function M.originKingdom(room, player, main)
  return M.originKingdoms(room, player, main)[1]
end

function M.holder(room)
  return table.find(room.alive_players, function(p)
    return not p:isRemoved() and p.general == M.general and p:hasShownSkill(M.skill)
  end)
end

function M.join(room, player, country)
  player.tag.ziqiao_jiaping_country = country
  -- 暗置成员尚未确定势力时只记录归属；延迟确定势力时清除常规候选，
  -- 避免明置时再从副将势力中选择。
  if player.kingdom == "unknown" then
    local Deferred = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.deferred_kingdom"
    Deferred.clear(room, player)
    return
  end
  room:setPlayerMark(player, M.PUBLIC_MEMBER, 1)
  if player.kingdom ~= "wild" then room:setPlayerProperty(player, "kingdom", "wild") end
  room:setPlayerProperty(player, "role_shown", true)
  room:setPlayerProperty(player, "role", country)
  room:setPlayerMark(player, "__heg_join_wild", 1)
  Commander.queueFactionChange(room, player)
end

function M.found(room, player, originalKingdom)
  room:setTag("ziqiao_jiaping_taken", true)
  room:changeKingdom(player, "wild")
  -- 君司马懿的势力名就是“野”，不进入野心家建国选号流程。
  player.role = "wild"
  player.tag.ziqiao_jiaping_country = "wild"
  room:setPlayerMark(player, M.PUBLIC_MEMBER, 1)
  room:setPlayerProperty(player, "role_shown", true)
  room:setPlayerProperty(player, "role", "wild")
  room:setPlayerMark(player, "__heg_construct_wild", 1)
  room:setPlayerMark(player, "_wild_gained", 1) -- “野”势力的君主没有可消耗的野心家标记。
end

-- 只有首次定势力导致超员的普通角色才可凭此归附嘉平。
function M.joinOnOverflow(room, player)
  local holder = M.holder(room)
  if player:getMark("__heg_wild") == 1 or not holder or holder == player or not holder.tag.ziqiao_jiaping_country then return false end
  M.join(room, player, holder.tag.ziqiao_jiaping_country)
  Commander.flushConversions(room)
  return true
end

function M.onWildReveal(player)
  if player.tag.ziqiao_jiaping_country then
    if player.general ~= M.general then M.join(player.room, player, player.tag.ziqiao_jiaping_country) end
    return
  end
  local rules = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faq_core_rules"
  if player:getMark("__heg_wild") == 1 or player.tag.ziqiao_departed_kingdom
    or player:getMark("__heg_join_wild") ~= 0 or player:getMark("__heg_construct_wild") ~= 0
    or not rules.revealingUnknown(player) then return end
  local intended = player:getMark("__heg_kingdom")
  if type(intended) ~= "string" or intended == "wild" or intended == "unknown" then return end
  local count = #table.filter(player.room.players, function(other)
    return other ~= player and other.kingdom == intended
  end)
  local max = rules.max_kingdom_players(player.room)
  if count >= max then M.joinOnOverflow(player.room, player) end
end

return M
