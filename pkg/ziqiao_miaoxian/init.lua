local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local data = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.data"
local package = Package:new("ziqiao_miaoxian", Package.GeneralPack)
package.extensionName = "ziqiao_hanjin"
package.game_modes_whitelist = Modes.names
package:loadSkillSkelsByPath("./packages/ziqiao_hanjin/pkg/ziqiao_miaoxian/skills")

local translations = data.translations
translations.ziqiao_miaoxian = "妙仙"
translations.ziqiao_prefix_yinxian = "隐仙"
for _, g in ipairs(data.generals) do
  local id = "ziqiao_heg__" .. g.code
  local gender = g.female and General.Female or General.Male
  local general = General:new(package, id, g.code:match("^%a+"), 3, nil, gender)
  general.trueName, general.prefix = g.name, "ziqiao_prefix_yinxian"
  translations[id], translations["#" .. id] = g.name, g.title
  if g.guests then Guest.registerGuest(id, g.guests) end
  general:addCompanions(g.companions or {})
  for i = 1, g.skills do
    general:addSkill("ziqiao__skill_" .. g.code .. "_" .. i)
  end
end

-- 客将珠联沿用 SP 的双向判定。例如禁蜀时，马超以群客籍与群张琪瑛配将。
Fk:addPostLoadFunc(function()
  local zhang, ma = Fk.generals.ziqiao_heg__qun073, Fk.generals.ziqiao_heg__shu006
  local function paired(a, b)
    if not ((a == zhang and b == ma) or (a == ma and b == zhang)) then return false end
    local room = Fk:currentRoom()
    if not room or not room.getBanner or not Guest.replacementEnabled(room) then return false end
    local allowed = room:getBanner("all_kingdoms")
    if type(allowed) ~= "table" or #allowed == 0 then return false end
    local first, second = Guest.resolve(a.name, allowed, true), Guest.resolve(b.name, allowed, true)
    return first and second and (first.guest or second.guest) or false
  end
  if ma then
    zhang:addCompanionRule(paired)
    ma:addCompanionRule(paired)
  end
end)
Fk:loadTranslationTable(translations)
return package
