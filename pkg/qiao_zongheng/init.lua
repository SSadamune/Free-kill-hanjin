local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local data = require "packages.qiao.pkg.qiao_zongheng.data"
local package = Package:new("qiao_zongheng", Package.GeneralPack)
package.extensionName = "qiao"
package.game_modes_whitelist = Modes.names
package:loadSkillSkelsByPath("./packages/qiao/pkg/qiao_zongheng/skills")

for _, module in ipairs({ "lieshi", "gushe", "weimeng", "boyan", "fenglue", "cihuang" }) do
  local create = require("packages.qiao.pkg.qiao_zongheng.paired." .. module)
  package:loadSkillSkels({ create(false), create(true) })
end

local translations = data.translations
translations.qiao_zongheng = "纵横捭阖"
for _, g in ipairs(data.generals) do
  local id = "qiao_heg__" .. g.code
  local general = General:new(package, id, g.code:match("^%a+"), g.hp, nil, General.Male)
  general.trueName, general.prefix = g.name, "qiao_zongheng"
  translations[id], translations["#" .. id] = g.name, g.title
  if g.guests then Guest.registerGuest(id, g.guests) end
  general:addCompanions(g.companions or {})
  for i = 1, g.skills do
    local skill = "qiao__skill_" .. g.code .. "_" .. i
    general:addSkill(skill)
    if i == g.variant then general:addRelatedSkill(skill .. "_zongheng") end
  end
end

Fk:addPostLoadFunc(function()
  local miheng = Fk.generals.qiao_heg__qun060
  for _, id in ipairs({ "qiao_heg__han035", "qiao_heg__wei042" }) do
    local partner = Fk.generals[id]
    if partner then
      local function paired(a, b)
        if not ((a == miheng and b == partner) or (b == miheng and a == partner)) then return false end
        local room = Fk:currentRoom()
        if not room or not Guest.replacementEnabled(room) then return false end
        local allowed = room:getBanner("all_kingdoms")
        if type(allowed) ~= "table" or #allowed == 0 then return false end
        local entry = Guest.resolve(miheng.name, allowed, true)
        return entry and entry.guest or false
      end
      miheng:addCompanionRule(paired)
      partner:addCompanionRule(paired)
    end
  end
end)
Fk:loadTranslationTable(translations)
Fk:loadTranslationTable {
  ["#qiao-zongheng-grant"] = "纵横：你可以选择一名角色授予〖%arg〗",
  ["#qiao-zongheng-give"] = "请选择交给 %dest 的 %arg 张牌",
  ["#qiao-lieshi"] = "烈誓：你可以弃置一张符合条件的手牌，视为对 %dest 使用【杀】",
  ["#qiao-qiongjie"] = "穷竭：你可以支付一项代价，令 %dest 摸两张牌",
  ["qiao-qiongjie-hp"] = "减1点体力上限",
  ["qiao-qiongjie-deputy"] = "移除副将",
  ["#qiao-wanggui"] = "望归：你可以令一名已确定势力的角色失去1点体力",
  ["#qiao-wanggui-hide"] = "望归：是否暗置另一张武将牌？",
  ["#qiao-yuyan"] = "御严：你可以选择一名未受到此牌伤害的其他目标",
  ["qiao-yuyan-discard"] = "由发动者弃置你的一张牌",
  ["qiao-yuyan-give"] = "交给发动者一张手牌",
  ["qiao-yusui-hp"] = "令用牌者失去体力至与你相同",
  ["qiao-yusui-discard"] = "令用牌者弃置等同其体力上限的牌",
  ["#qiao-honghuan"] = "弘缓：你可以打出一张牌代替判定牌",
  ["#qiao-dunmu"] = "敦睦：你可以展示一张手牌，令其本回合视为有合纵标记",
  ["qiao-shejian-discard"] = "弃置用牌者等量的牌",
  ["qiao-shejian-damage"] = "对用牌者造成1点伤害",
  ["#qiao-feidu"] = "飞渡：是否令 %dest 本回合不能响应牌？",
  ["@@qiao_boyan-turn"] = "驳言",
  ["@@qiao_feidu-turn"] = "飞渡",
}
return package
