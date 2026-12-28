local Locked = require "packages.qiao.pkg.qiao_mode.rules.locked_factions"
local Commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
local Instances = require "packages.qiao.pkg.qiao_generals.util.retinue_instances"
local Retinues = require "packages.qiao.pkg.qiao_generals.util.retinue_instance_sources"
local Sources = require "packages.qiao.pkg.qiao_mode.rules.skill_sources"
local Derived = require "packages.qiao.pkg.qiao_mode.rules.derived_skills"
local Ban = require "packages.qiao.pkg.qiao_mode.rules.faction_ban"
local M = {}

function M.retinuePool(room, kingdom)
  -- 按统领的原印势力合并兵种。同一兵种有多个来源也只有一次抽中机会。
  local provided = {}
  for general, spec in pairs(Commander.commanders) do
    if table.contains(Ban.affiliations(Fk.generals[general]), kingdom) then
      for _, name in ipairs(spec.retinues) do provided[name] = true end
    end
  end
  return table.filter(Commander.randomRetinueCandidates(room), function(name)
    return provided[name] and Retinues.skillFor(name) ~= nil
  end)
end

-- 选将请求只向两名农民透露兵种，挂载技能时再公开。
function M.prepare(room, kingdom)
  if room:getSettings(Locked.retinueKey) ~= true then return end
  local pool = M.retinuePool(room, kingdom)
  if #pool == 0 then
    room:sendLog { type = "#QiaoNoFarmerRetinue" }
    return
  end
  room:setTag(Locked.retinueKey, room:tableRandomPick(pool, 1)[1])
end

function M.eligibleSkills(name)
  return table.filter(Fk.generals[name]:getSkillNameList(true), function(id)
    local skill = Fk.skills[id]
    if not Sources.isGeneralSkill(skill) then return false end
    for _, tag in ipairs(skill:getSkeleton().tags) do
      if tag ~= Skill.Compulsory then return false end
    end
    -- 轮次技等牌面标签可能没有登记为引擎标签。
    local text = Fk:translate(":" .. id, "zh_CN"):gsub("^锁定技，", "")
    local first = text:match("^(.-)，")
    return not first or not first:endsWith("技")
  end)
end

function M.skillChoices(offers)
  local skills = {}
  for _, name in ipairs(offers) do
    local ids = M.eligibleSkills(name)
    if #ids > 0 then skills[name] = ids end
  end
  return skills
end

function M.reserve(room, landlord, offers, unused, slot)
  if room:getSettings(Locked.extraSkillKey) ~= true or type(slot) ~= "table" then return end
  -- 主副将及其同名替换所消耗的原候选已经从 unused 移除。
  local name, id = slot.general, slot.skill
  if not table.contains(offers, name) or not table.contains(unused, name)
    or not table.contains(M.eligibleSkills(name), id) then return end
  table.removeOne(unused, name)
  landlord.tag[Locked.extraSkillKey] = { general = name, skill = id }
end

function M.attach(room, landlord)
  local slot = landlord.tag[Locked.extraSkillKey]
  if slot then
    room:setPlayerMark(landlord, Locked.extraSkillKey, slot)
    room:sendLog { type = "#QiaoExtraSkillChosen", from = landlord.id, arg = slot.general, arg2 = slot.skill }
    room:handleAddLoseSkills(landlord, slot.skill, Sources.DIRECT, false)
    Derived.record(landlord, slot.skill, Sources.DIRECT, Locked.extraSkillKey, { landlord.id })
  end
  local retinue = room:getTag(Locked.retinueKey)
  if retinue then
    for seat = 2, 3 do
      Instances.grant(room.players[seat], {
        general = retinue, skill = Retinues.skillFor(retinue), origin = "granted", via = Locked.retinueKey,
      })
    end
  end
  if room:getSettings(Locked.shareHandKey) == true then
    local a, b = room.players[2], room.players[3]
    room:setPlayerMark(a, Locked.shareHandKey, { partner = b.id })
    room:setPlayerMark(b, Locked.shareHandKey, { partner = a.id })
    room:addSkill("#qiao_farmer_share_hand")
  end
end

return M
