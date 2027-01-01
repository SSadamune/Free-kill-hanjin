-- 平行时空·君临天下·兵情篇
-- 兵情篇普通武将、君主与翼从共用包开关。
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Versions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local package = Package:new("ziqiao_bingqing", Package.GeneralPack)
package.extensionName = "ziqiao_hanjin"
package.game_modes_whitelist = Modes.names

local Jin = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.bingqing_lord_jin"
local Han = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.bingqing_lord_han"
local Shi = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.shi_vector"
local Nu = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.nu"
local Fa = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.fa"
local FaFlags = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.fa_flags"
local Sources = { Jin, Han, Shi, Nu, Fa }
local prefixBySource = {
  [Jin] = "ziqiao_prefix_nu", [Han] = "ziqiao_prefix_shi_vec",
  [Shi] = "ziqiao_prefix_shi_vec", [Nu] = "ziqiao_prefix_nu", [Fa] = "ziqiao_prefix_fa",
}
package:loadSkillSkelsByPath("./packages/ziqiao_hanjin/pkg/ziqiao_bingqing/skills")
for _, data in ipairs(Sources) do
  assert(type(data) == "table" and type(data.generals) == "table",
    "bingqing data fragment missing generals")
end

local translations = {
  ["ziqiao_bingqing"] = "君临天下·兵情篇",
  ["ziqiao_prefix_nu"] = "弩",
  ["ziqiao_prefix_shi_vec"] = "矢",
  ["ziqiao_prefix_fa"] = "发",
}
for _, data in ipairs(Sources) do
  for _, general in ipairs(data.generals) do
    translations[general.id] = general.displayName or general.name
    translations["#" .. general.id] = general.title
    for _, skill in ipairs(general.skills) do
      translations[skill.id] = skill.name
      translations[":" .. skill.id] = skill.text
    end
  end
end
for _, r in ipairs(Nu.retinues) do
  translations[r.id] = r.name
  translations[r.skill.id] = r.name
  translations[":" .. r.skill.id] = r.skill.text
  local general = General:new(package, r.id, "unknown", 4)
  general.trueName, general.prefix = r.name, "ziqiao_prefix_nu"
  general:addSkill(r.skill.id)
end
for key, text in pairs(FaFlags) do
  translations[key] = text
  if key:sub(1, 1) == ":" then
    -- 桌面旗标的 Qt 浮窗直接读取富文本。明细索引仍读取旗面原文。
    translations[":@!!" .. key:sub(2)] = text:gsub("&", "&amp;"):gsub("<", "&lt;")
      :gsub(">", "&gt;"):gsub("\n", "<br/>")
  end
end
Fk:loadTranslationTable(translations)

for _, data in ipairs(Sources) do
  for _, general in ipairs(data.generals) do
    assert(general.gender == "female" or general.gender == "male",
      "Missing gender metadata for " .. general.id)
    local generalObj = General:new(package, general.id, general.kingdom, general.hp, nil,
      general.gender == "female" and General.Female or General.Male)
    generalObj.trueName = general.name
    generalObj.prefix = prefixBySource[data]
    generalObj.mainMaxHpAdjustedValue = general.mainHpAdjust or 0
    generalObj.deputyMaxHpAdjustedValue = general.deputyHpAdjust or 0
    generalObj:addCompanions(general.companions or {})
    if #general.guests > 0 then Guest.registerGuest(general.id, general.guests) end
    for _, skill in ipairs(general.skills) do
      if skill.related then generalObj:addRelatedSkill(skill.id) else generalObj:addSkill(skill.id) end
    end
  end
end

Fk:addPostLoadFunc(function()
  -- 客将珠联随本局替换状态判定。引擎只查询调用方的关系函数，两端均需登记。
  for _, entry in ipairs(table.connect(Shi.generals, Fa.generals)) do
    local owner = Fk.generals[entry.id]
    for _, id in ipairs(entry.guestCompanions or {}) do
      local partner = assert(Fk.generals[id])
      local function paired(a, b)
        if not ((a == owner and b == partner) or (a == partner and b == owner)) then return false end
        local room = Fk:currentRoom()
        if not room or not room.getBanner or not Guest.replacementEnabled(room) then return false end
        local allowed = room:getBanner("all_kingdoms")
        if type(allowed) ~= "table" or #allowed == 0 then return false end
        local first = Guest.resolve(owner.name, allowed, true)
        local second = Guest.resolve(partner.name, allowed, true)
        return first and second and (first.guest or second.guest) or false
      end
      owner:addCompanionRule(paired)
      partner:addCompanionRule(paired)
    end
  end

  local commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
  local sources = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"
  for _, r in ipairs(Nu.retinues) do
    commander.registerRetinue(r.id, { name = r.name, limited = false })
    sources.registerRetinue(r.id, r.skill.id)
  end
  require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.skill_source_labels").register(Nu.retinues)
  for _, g in ipairs(Nu.generals) do
    local c = g.commander
    if c then
      commander.registerCommander(g.id, { card = c.card, card_text = c.cardText,
        source_text = c.name .. " | " .. c.cardText, retinues = { c.retinue }, limited = false })
    end
  end

  local yang, xu = Fk.generals.ziqiao_heg__han043, Fk.generals.ziqiao_heg__wei010
  local function guestPair(a, b)
    if not ((a == yang and b == xu) or (a == xu and b == yang)) then return false end
    local room = Fk:currentRoom()
    if not room or not Guest.replacementEnabled(room) then return false end
    local factions = room:getBanner("all_kingdoms")
    if type(factions) ~= "table" or #factions == 0 then return false end
    local guest = Guest.resolve(xu.name, factions, true)
    return guest ~= nil and guest.guest and table.contains(guest.kingdoms, "han")
  end
  yang:addCompanionRule(guestPair)
  xu:addCompanionRule(guestPair)

  for _, data in ipairs(Sources) do
    for _, version in ipairs(data.versions or {}) do Versions.register(version) end
  end
end)

return package
