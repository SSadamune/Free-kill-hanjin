local CardSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local Derived = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_skills"
local Snapshot = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.private_marks"
local SameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local M = { source = "ziqiao__fa_lord_temp_source" }
local known = {}
for _, name in ipairs({"ziqiao__skill_han034_1", "ziqiao__skill_han005_1", "ziqiao__skill_han051_1",
  "ziqiao__skill_shu013_2", "ziqiao__skill_wei014_2"}) do
  known[name] = name .. "_fa_grant"
  SameName.addCardInstance(name, known[name], function() return nil end, function(holder, source)
    local grants = holder.tag.ziqiao_fa_grant_instances
    return grants and grants[source.name .. ":" .. name] ~= nil
  end)
end

local function overlaps(holder, name, source)
  local skill = Fk.skills[name]
  if table.contains(holder.player_skills, skill) or holder:isFakeSkill(name) then return true end
  for provenance, list in pairs(holder.derivative_skills) do
    if provenance ~= Fk.skills[source] and table.contains(list, skill) then return true end
  end
  for _, deputy in ipairs({false, true}) do
    if Exchange.cardProvidesSkill(holder.room, Exchange.actualGeneral(holder, deputy), name) then return true end
  end
  return false
end

function M.instance(holder, name, source)
  local list = holder.tag.ziqiao_fa_grant_instances or {}
  return list[source .. ":" .. name] or name
end

-- 原生快照只保存 player_skills。发包显式授予的技能在 derivative_skills 中，
-- 只把仍对所有人公开的实际来源补入重连快照；不序列化整张派生技能表。
local function addVisibleGrants(room, snapshot)
  for _, p in ipairs(room.players) do
    local record = snapshot.players[p.id]
    for _, name in ipairs(p.tag.ziqiao_fa_public_grants or {}) do
      if record and p:hasShownSkill(name, true, true) then table.insertIfNeed(record.skills, name) end
    end
  end
end

function M.attach(room, holder, name, source, via, grantor)
  room.ziqiaoFaLordGrants = true
  Snapshot.registerSnapshotFilter(room, addVisibleGrants)
  holder.tag.ziqiao_fa_grant_instances = holder.tag.ziqiao_fa_grant_instances or {}
  local key = source .. ":" .. name
  if not holder.tag.ziqiao_fa_grant_instances[key] then
    local alias = known[name] or SameName.instanceName(name)
    holder.tag.ziqiao_fa_grant_instances[key] = Fk.skills[alias] and overlaps(holder, name, source) and alias or name
  end
  holder.tag.ziqiao_fa_public_grants = holder.tag.ziqiao_fa_public_grants or {}
  if holder.tag.ziqiao_fa_grant_instances[key] ~= name and holder:hasShownSkill(name, true, true) then
    table.insertIfNeed(holder.tag.ziqiao_fa_public_grants, name)
  end
  name = holder.tag.ziqiao_fa_grant_instances[key]
  table.insertIfNeed(holder.tag.ziqiao_fa_public_grants, name)
  if holder:hasSkill(name, true, true) then
    holder:addSkill(name, source)
  else
    room:handleAddLoseSkills(holder, name, source, false)
  end
  if grantor then Derived.record(holder, name, source, via, { grantor.id }) end
end

function M.detach(room, holder, name, source)
  local key = source .. ":" .. name
  name = M.instance(holder, name, source)
  if holder.tag.ziqiao_fa_grant_instances then holder.tag.ziqiao_fa_grant_instances[key] = nil end
  CardSkills.detachSource(room, holder, name, Fk.skills[source])
  if not holder:hasShownSkill(name, true, true) and holder.tag.ziqiao_fa_public_grants then
    table.removeOne(holder.tag.ziqiao_fa_public_grants, name)
  end
end

-- 角色先领旗卡、再换入带同名技能的武将时，原名留给将牌。
-- 把已使用过的公开技能与次数迁到独立实例，避免用换将重置限次。
CardSkills.addChangeListener(function(room)
  if not room.ziqiaoFaLordGrants then return end
  for _, holder in ipairs(room.alive_players) do
    for key, effective in pairs(holder.tag.ziqiao_fa_grant_instances or {}) do
      local source, name = key:match("^([^:]+):(.+)$")
      local alias = known[name]
      if effective == name and alias and Fk.skills[alias]
        and overlaps(holder, name, source) then
        holder.tag.ziqiao_fa_grant_instances[key] = alias
        M.attach(room, holder, name, source)
        Derived.move(holder, name, alias, source)
        CardSkills.detachSource(room, holder, name, Fk.skills[source])
        for scope = Player.HistoryPhase, Player.HistoryGame do
          local count = holder:usedSkillTimes(name, scope)
          if count > 0 then
            holder:setSkillUseHistory(alias, count, scope)
            holder:setSkillUseHistory(name, 0, scope)
          end
        end
      end
    end
  end
end)

local function showTemporary(holder, name, visible)
  local owners = {}
  for _, grant in ipairs(visible) do
    if grant.skill == name then table.insert(owners, grant.source) end
  end
  local via = name == "ziqiao__skill_shu013_2" and "ziqiao__skill_em_shu013_2" or "ziqiao__skill_em_wei014_2"
  Derived.record(holder, M.instance(holder, name, M.source), M.source, via, owners)
end

-- 已建立的平明、沉吟按授予者的下一个回合到期。即使他失去原技能也照常清算。
function M.untilNextTurn(room, grantor, holder, name)
  local grants = grantor.tag.ziqiao_fa_temp_grants or {}
  for _, grant in ipairs(grants) do
    if grant.id == holder.id and grant.skill == name then return end
  end
  table.insert(grants, { id = holder.id, skill = name })
  grantor.tag.ziqiao_fa_temp_grants = grants
  M.attach(room, holder, name, M.source)
  local visible = table.simpleClone(holder:getTableMark("ziqiao_fa_temp_grants"))
  table.insert(visible, { source = grantor.id, skill = name })
  room:setPlayerMark(holder, "ziqiao_fa_temp_grants", visible)
  showTemporary(holder, name, visible)
end

function M.expire(room, grantor)
  local old = grantor.tag.ziqiao_fa_temp_grants or {}
  grantor.tag.ziqiao_fa_temp_grants = nil
  for _, grant in ipairs(old) do
    local holder = room:getPlayerById(grant.id)
    if holder then
      local visible = table.filter(holder:getTableMark("ziqiao_fa_temp_grants"), function(entry)
        return entry.source ~= grantor.id or entry.skill ~= grant.skill
      end)
      room:setPlayerMark(holder, "ziqiao_fa_temp_grants", #visible > 0 and visible or 0)
      local otherSource = table.find(room.players, function(other)
        return table.find(other.tag.ziqiao_fa_temp_grants or {}, function(g)
          return g.id == grant.id and g.skill == grant.skill
        end)
      end)
      if otherSource then showTemporary(holder, grant.skill, visible)
      else M.detach(room, holder, grant.skill, M.source) end
    end
  end
end
return M
