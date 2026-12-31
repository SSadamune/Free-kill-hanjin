local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local data = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.data"
local package = Package:new("ziqiao_zongheng", Package.GeneralPack)
package.extensionName = "ziqiao_hanjin"
package.game_modes_whitelist = Modes.names
package:loadSkillSkelsByPath("./packages/ziqiao_hanjin/pkg/ziqiao_zongheng/skills")

for _, module in ipairs({ "lieshi", "gushe", "weimeng", "boyan", "fenglue", "cihuang" }) do
  local create = require("packages.ziqiao_hanjin.pkg.ziqiao_zongheng.paired." .. module)
  package:loadSkillSkels({ create(false), create(true) })
end

local translations = data.translations
translations.ziqiao_zongheng = "纵横捭阖"
for _, g in ipairs(data.generals) do
  local id = "ziqiao_heg__" .. g.code
  local general = General:new(package, id, g.code:match("^%a+"), g.hp, nil, General.Male)
  general.trueName, general.prefix = g.name, "ziqiao_zongheng"
  translations[id], translations["#" .. id] = g.name, g.title
  if g.guests then Guest.registerGuest(id, g.guests) end
  general:addCompanions(g.companions or {})
  for i = 1, g.skills do
    local skill = "ziqiao__skill_" .. g.code .. "_" .. i
    general:addSkill(skill)
    if i == g.variant then general:addRelatedSkill(skill .. "_zongheng") end
  end
end

Fk:addPostLoadFunc(function()
  local miheng = Fk.generals.ziqiao_heg__qun060
  for _, id in ipairs({ "ziqiao_heg__han035", "ziqiao_heg__wei042" }) do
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
  ["#ziqiao-zongheng-grant"] = "纵横：你可以授予一名角色〖%arg〗，直到其下个回合结束",
  ["#ziqiao-zongheng-give"] = "%arg：选择 %arg2 张牌交给 %dest",
  ["#ziqiao-lieshi"] = "烈誓：你可以弃置一张红色手牌，视为对 %dest 使用【杀】",
  ["#ziqiao-qiongjie"] = "穷竭：你可以支付一项代价，令 %dest 摸两张牌",
  ["ziqiao-qiongjie-hp"] = "减1点体力上限",
  ["ziqiao-qiongjie-deputy"] = "移除副将",
  ["#ziqiao-wanggui"] = "望归：你可以令一名已确定势力的角色失去1点体力",
  ["#ziqiao-wanggui-hide"] = "望归：是否暗置另一张武将牌？",
  ["#ziqiao-yuyan"] = "御严：你可以选择一名未受到此牌伤害的其他目标，由其选择让你弃置其一张牌，或交给你一张手牌",
  ["ziqiao-yuyan-discard"] = "由发动者弃置你的一张牌",
  ["ziqiao-yuyan-give"] = "交给发动者一张手牌",
  ["ziqiao-yusui-hp"] = "令用牌者失去体力至与你相同",
  ["ziqiao-yusui-discard"] = "令用牌者弃置等同其体力上限的牌",
  ["#ziqiao-honghuan"] = "弘缓：你可以打出一张牌代替判定牌",
  ["#ziqiao-dunmu"] = "敦睦：你可以展示一张手牌，令其本回合视为有合纵标记",
  ["ziqiao-shejian-discard"] = "弃置用牌者等量的牌",
  ["ziqiao-shejian-damage"] = "对用牌者造成1点伤害",
  ["#ziqiao-feidu"] = "飞渡：是否令 %dest 本回合不能响应牌？若受伤的是〖飞渡〗持有者，其随后暗置此武将牌",
  ["@@ziqiao_boyan-turn"] = "驳言",
  ["@@ziqiao_feidu-turn"] = "飞渡",

  -- 技能操作提示
  ["#ziqiao_lieshi-heart"] = "烈誓·纵横：你可以弃置一张红桃手牌，视为对 %dest 使用【杀】",
  ["#ziqiao_mingzhe-draw"] = "明哲：你可以摸一张牌",
  ["#ziqiao_ziqiao-first-discard"] = "%arg：先弃置 %dest 的一张牌，然后弃置自己的一张牌",
  ["#ziqiao_ziqiao-self-discard"] = "气傲：弃置自己的一张牌",
  ["#ziqiao_shejian-discard"] = "%arg：弃置 %dest 的 %arg2 张牌",
  ["#ziqiao_wanggui-draw"] = "望归：你可以令所有与你势力相同的角色各摸一张牌",
  ["#ziqiao_weimeng-take"] = "%arg：获得 %dest 的一至 %arg2 张手牌，然后交给其等量的牌",
  ["#ziqiao_yusui-discard"] = "玉碎：弃置等同于你体力上限的 %arg 张牌",
  ["#ziqiao_yuyan-discard"] = "%arg：弃置 %dest 的一张牌",
  ["#ziqiao__skill_han027_1-activate"] = "烈誓：选择一名角色，攻击范围内有其的角色均可弃置一张红色手牌，视为对其使用【杀】",
  ["#ziqiao__skill_han027_1_zongheng-activate"] = "烈誓·纵横：选择一名角色，攻击范围内有其的角色均可弃置一张红桃手牌，视为对其使用【杀】",
  ["#ziqiao__skill_jin042_1-activate"] = "雌黄：与一名角色拼点，赢家视为使用一张你本回合被响应过的牌",
  ["#ziqiao__skill_jin042_1_zongheng-activate"] = "雌黄·纵横：与一名角色拼点，赢家视为使用一张你本回合被响应过的牌，没赢的角色不能响应此牌",
  ["#ziqiao__skill_qun078_1-activate"] = "锋略：与一名角色拼点。若你赢，其交给你区域内两张牌。若其赢，你交给其一张牌",
  ["#ziqiao__skill_qun078_1_zongheng-activate"] = "锋略·纵横：与一名角色拼点。若你赢，其交给你区域内一张牌。若其赢，你交给其两张牌",
  ["#ziqiao__skill_shu074_2-activate"] = "危盟：获得一名其他角色至多等同于你体力值的手牌，再交给其等量的牌",
  ["#ziqiao__skill_shu074_2_zongheng-activate"] = "危盟·纵横：获得一名其他角色至多等同于你体力上限的手牌，再交给其等量的牌",
  ["#ziqiao__skill_wei058_1-activate"] = "鼓舌：与一名角色拼点。若你赢，其交给你一张手牌。若你没赢，其获得〖鼓舌·纵横〗",
  ["#ziqiao__skill_wei058_1_zongheng-activate"] = "鼓舌·纵横：与一名角色拼点。若你赢，其交给你一张手牌",
  ["#ziqiao__skill_wu089_2-activate"] = "驳言：令一名其他角色将手牌摸至体力上限，其本回合不能使用或打出手牌",
  ["#ziqiao__skill_wu089_2_zongheng-activate"] = "驳言·纵横：令一名其他角色本回合不能使用或打出手牌",
  ["#ziqiao_cihuang-use"] = "雌黄：你拼点赢，视为使用一张发动者本回合被响应过的牌",
  ["#ziqiao_cihuang-use-variant"] = "雌黄·纵横：你拼点赢，视为使用一张发动者本回合被响应过的牌，没赢的角色不能响应此牌",
  ["#ziqiao_jizhan-activate"] = "计战：将一张手牌当【调虎离山】，或将攻击范围不小于全部合法目标数的武器牌当【万箭齐发】。此牌无视防具",
  ["#ziqiao_yuyan-choice"] = "御严：选择让 %dest 弃置你的一张牌，或交给其一张手牌",

}
return package
