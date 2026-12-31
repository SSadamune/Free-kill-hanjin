-- 服务端保留授予时的角色。客户端只收到公开的技能、来源技及角色 ID，
-- 不依赖原生 AddSkill（没有来源），也不从当前武将牌反推授予者。
local Equipment = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_equipment"
local Public = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local M = { MARK = "ziqiao_derived_skills" }

-- 这些来源由各自的结算模块提供公开名称与授予者。
local explicit = {
  ziqiao__skill_shuhan058_1 = true, -- 赀累
  ziqiao__skill_em_han003_1 = true, -- 宇内曲衡铨
  ziqiao__skill_em_shu001_flag = true,
  ziqiao__skill_em_wu001_flag_source = true,
  ziqiao__skill_em_wei001_banner_source = true,
  ziqiao__fa_lord_temp_source = true,
  ziqiao__zongheng_rule = true,
}

local function publish(player)
  local Same = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
  local rows = {}
  for _, entry in ipairs(player.tag.ziqiaoDerivedSkills or {}) do
    for _, id in ipairs(entry.owners) do
      table.insert(rows, { skill = entry.equipment or Same.canonicalHistoryKey(entry.name), via = entry.via, from = id })
    end
  end
  Public.setPlayerMark(player.room, player, M.MARK, #rows > 0 and rows or 0)
end

-- 每个引擎来源对应一份授技，阵法等同一来源可同时由多人提供。
local function stillGranted(player, name, source)
  local list = source and player.derivative_skills[Fk.skills[source]]
  if not source then list = player.player_skills end
  return table.contains(list or {}, Fk.skills[name])
end

local function record(player, name, source, via, owners, equipment)
  if not stillGranted(player, name, source) then return end
  local entries = player.tag.ziqiaoDerivedSkills or {}
  player.tag.ziqiaoDerivedSkills = entries
  local entry = table.find(entries, function(e) return e.name == name and e.source == source end)
  if not entry then
    entry = { name = name, source = source }
    table.insert(entries, entry)
  end
  entry.via, entry.owners, entry.equipment = via, owners, equipment
  publish(player)
end

function M.record(player, name, source, via, owners)
  local Sources = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_sources"
  source = source or Sources.DIRECT
  local equipment = Equipment.extraCard(player, Fk.skills[name], Fk.skills[source])
  if equipment or Sources.isGeneralSkill(Fk.skills[name], player) then
    record(player, name, source, via, owners, equipment)
  end
end

-- 通常以授予技能自身为引擎来源。特殊记账来源和持续改变的授予者
-- 由对应结算模块提供，不把内部清理技能名发给客户端。
function M.added(player, skill, source)
  local Sources = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_sources"
  local equipment = Equipment.extraCard(player, skill, source)
  if not source and not equipment then return end
  if source and (source == skill or explicit[source.name] or source.name:startsWith("#")
    or source.name == require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills").SOURCE
    or not (equipment or Sources.isGeneralSkill(skill, player))
    or skill.name == "ziqiao__skill_shu010_1_recast" or skill.name == "ziqiao__bafang_convert"
    or require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.lord_flag_display").flags[skill.name]) then return end
  local origin = source and source.name
  local via = origin
  if via == "ziqiao__wu010_hunshang_cleanup" then
    via = "ziqiao__skill_wu010_3"
  elseif via == Sources.DIRECT then
    via = nil
  end
  local event = player.room.logic:getCurrentEvent()
  if event and event.event == GameEvent.SkillEffect then
    local root = event.data.skill:getSkeleton()
    if root and (root.name == via or not via and Sources.isGeneralSkill(Fk.skills[root.name], event.data.who)) then
      return record(player, skill.name, origin, root.name, { event.data.who.id }, equipment)
    end
  end
  record(player, skill.name, origin, via, { player.id }, equipment)
end

-- 换将导致一项授技改用独立计次实例时，公开的名称和来源都不变。
function M.move(player, name, alias, source)
  for _, e in ipairs(player.tag.ziqiaoDerivedSkills or {}) do
    if e.name == name and e.source == source then e.name = alias end
  end
end

-- 撤销父技能时引擎会一并删除派生表，逐一核对还存在的独立来源。
function M.prune(player)
  local entries = player.tag.ziqiaoDerivedSkills
  if not entries then return end
  for i = #entries, 1, -1 do
    local e = entries[i]
    if not stillGranted(player, e.name, e.source) then
      table.remove(entries, i)
    end
  end
  if #entries == 0 then player.tag.ziqiaoDerivedSkills = nil end
  publish(player)
end

-- 只有额外取得和共享的翼从脱离主副将位置。实体翼从仍由牌面表示。
function M.retinues(player)
  local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
  local entries = player.tag.ziqiaoDerivedSkills or {}
  for i = #entries, 1, -1 do
    if entries[i].source == R.SOURCE_SKILL then table.remove(entries, i) end
  end
  for _, instance in ipairs(R.instances(player)) do
    if instance.origin ~= "entity" and not instance.skillLost then
      table.insert(entries, { name = instance.skill, source = R.SOURCE_SKILL,
        via = instance.via or (instance.shared_from and "ziqiao__skill_qun024_2" or "ziqiao__skill_qun024_1"),
        owners = { instance.shared_from or player.id } })
    end
  end
  player.tag.ziqiaoDerivedSkills = #entries > 0 and entries or nil
  publish(player)
end

return M
