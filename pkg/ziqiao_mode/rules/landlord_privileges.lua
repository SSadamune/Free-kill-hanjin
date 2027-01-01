local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local PairHp = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.pair_hp"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Instances = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local Retinues = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"
local Sources = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_sources"
local Derived = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_skills"
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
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
    room:sendLog { type = "#ZiqiaoNoFarmerRetinue" }
    return
  end
  room:setTag(Locked.retinueKey, room:tableRandomPick(pool, 1)[1])
end

-- 第三张牌不入场。按技能 ID 登记对所属武将牌的操作，含有条件的后续结算。
-- 〖济世〗、〖径出〗、〖铁脊〗仅附带可选交换，无来源武将牌时照常结算其余效果。
local needsOwnGeneral = {
  ziqiao__skill_han004_1 = true, -- 滔乱：明置
  ziqiao__skill_han038_1 = true, -- 劫君：明置
  ziqiao__skill_weiwu050_2 = true, -- 举义：仅在此武将牌首次明置后发动
  ziqiao__skill_em_han001_1 = true, -- 初平：明置后取得诏书
  ziqiao__skill_han043_1 = true, -- 拔驾：明置、暗置
  ziqiao__skill_jin045_2 = true, -- 飞渡：暗置
  ziqiao__skill_qunwu254_2 = true, -- 恃力：暗置
  ziqiao__skill_shu021_2 = true, -- 勇决：移除
  ziqiao__skill_qun050_2 = true, -- 寄篱：移除
  ziqiao__skill_jin027_2 = true, -- 祸埋：移除
  ziqiao__skill_ys005_1 = true, -- 扶教：变更
  ziqiao__skill_shuwei052_1 = true, -- 谏疏：交换或变更
  ziqiao__skill_jin040_2 = true, -- 凌夺：交换
}

-- 服务端核对实际授予来源。〖蛊毒〗特许入选，延时结算时仅撤回此来源。
function M.hasExtraSkill(player, id)
  return player:getTableMark(Locked.extraSkillKey).skill == id
    and Locked.isLandlord(Fk:currentRoom())
    and table.contains(player.derivative_skills[Fk.skills[Sources.DIRECT]] or {}, Fk.skills[id])
end

function M.loseExtraSkill(room, player, id)
  if not M.hasExtraSkill(player, id) then return end
  player.tag[Locked.extraSkillKey] = nil
  room:setPlayerMark(player, Locked.extraSkillKey, 0)
  room:handleAddLoseSkills(player, "-" .. id, Sources.DIRECT)
end

function M.eligibleSkills(name)
  return table.filter(Fk.generals[name]:getSkillNameList(true), function(id)
    local skill = Fk.skills[id]
    -- 仅有配将体力修正的奥秘技不能入选。兼有局内效果的副将技仍可选。
    return Sources.isGeneralSkill(skill) and not skill:hasTag(Skill.MainPlace)
      and not PairHp.YINGQI_SKILLS[id] and not PairHp.JINQI_SKILLS[id] and not needsOwnGeneral[id]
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
    room:sendLog { type = "#ZiqiaoExtraSkillChosen", from = landlord.id, arg = slot.general, arg2 = slot.skill }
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
    room:addSkill("#ziqiao_farmer_share_hand")
  end
end

return M
