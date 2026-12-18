local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Identity = require "packages.qiao.pkg.qiao_mode.rules.special_identity"
local package = Package:new(Modes.undeterminedPack, Package.GeneralPack)
package.extensionName = "qiao"
package.game_modes_whitelist = Modes.identityModes
package:loadSkillSkelsByPath("./packages/qiao/pkg/qiao_identities/skills")

local function add(id, name, kingdom, hp, skills)
  local g = General:new(package, id, kingdom, hp)
  g.trueName = name
  g.prefix = Identity.rebels[id] and "qiao_prefix_rebel" or "qiao_prefix_spy"
  for _, s in ipairs(skills) do g:addSkill("qiao__" .. s) end
end

Identity.rebels.qiao_heg__reb_wei211 = {responseLimit = function(p) return p:hasSkill("qiao__huocai") and 2 or 1 end}
Identity.rebels.qiao_heg__reb_qun001 = {}
Identity.covers.qiao_heg__weixu_songxian = "qun"
Identity.covers.qiao_heg__spy_diaochan = "qun"

add("qiao_heg__reb_wei211", "魏讽", "wei", 3, {"qingdu", "huocai"})
add("qiao_heg__reb_qun001", "张脩", "qun", 3, {"shouzhong"})
add("qiao_heg__weixu_songxian", "魏续＆宋宪", "wei", 4, {"tuidao", "zheji"})

-- Reuse the printed skills and companion registration of the original card.
local standard = require "packages.qiao.pkg.qiao_generals.data.standard"
local original = assert(table.find(standard.generals, function(g) return g.id == "qiao_heg__qun003" end))
local diaochan = General:new(package, "qiao_heg__spy_diaochan", "han", original.hp, nil, General.Female)
diaochan.trueName = original.name
diaochan.prefix = "qiao_prefix_spy"
for _, skill in ipairs(original.skills) do diaochan:addSkill(skill.id) end
diaochan:addCompanions(original.companions)

Fk:addPostLoadFunc(function()
  local commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
  commander.registerCommander("qiao_heg__weixu_songxian", {
    retinues = {"qiao_heg__retinue_xianzhenying"}, card = "qiao__analeptic",
    card_text = "酒（仅可于濒死状态使用）", dying_only = true,
  })
  Identity.installShowRule()
end)

Fk:loadTranslationTable {
  qiao_identities = "未定", qiao_prefix_rebel = "叛首", qiao_prefix_spy = "叛谍",
  qiao_heg__spy_diaochan = "貂蝉", ["#qiao_heg__spy_diaochan"] = original.title,
  qiao_spy_revealed = "叛谍现身",
  qiao_heg__reb_wei211 = "魏讽", ["#qiao_heg__reb_wei211"] = "霸业的祸乱者",
  qiao_heg__reb_qun001 = "张脩", ["#qiao_heg__reb_qun001"] = "米道元师",
  qiao_heg__weixu_songxian = "魏续＆宋宪", ["#qiao_heg__weixu_songxian"] = "虓虎食报",
  qiao__qingdu = "倾都", [":qiao__qingdu"] = "轮次技，你攻击范围外的角色受到伤害后，你可以视为对你攻击范围内的任意名角色使用一张火【杀】，有角色以此法受到伤害后，其可以与你各摸一张牌并令你叠置或平置。",
  qiao__huocai = "惑才", [":qiao__huocai"] = "锁定技，你的“拉拢人心”可响应角色数+1；你平置后，你移动场上一张牌。",
  qiao__shouzhong = "收众", [":qiao__shouzhong"] = "锁定技，你对未横置角色使用牌无距离和次数限制；当你对未横置的其他角色造成普通伤害后，其选择是否横置并与你各摸一张牌。",
  qiao__tuidao = "颓盗", [":qiao__tuidao"] = "轮次技，你成为【杀】或【决斗】的目标后，你可以获得与你势力相同的角色两张牌，这些牌本回合只能当【杀】或【闪】使用或打出。",
  qiao__zheji = "折戟", [":qiao__zheji"] = "当你受到伤害后，你可以将来源势力装备区一张牌交给另一名角色，后者可以使用一张牌。",
  qiao_rebel_invite = "拉拢人心", qiao_rebel_join = "加入新势力",
  ["#qiao_rebel-found"] = "叛首：选择新势力的国号", ["#qiao_rebel-join"] = "是否响应 %dest 的拉拢，加入 %arg？",
  ["#qiao__qingdu-target"] = "倾都：对攻击范围内任意名角色使用一张火【杀】",
  ["#qiao__qingdu-benefit"] = "倾都：是否与 %dest 各摸一张牌，并令其叠置或平置？",
  qiao_face_up = "平置", qiao_face_down = "叠置",
  ["#qiao__shouzhong-chain"] = "收众：是否横置并与 %dest 各摸一张牌？",
  ["#qiao__tuidao-take"] = "颓盗：选择一名同势力角色，获得其两张牌",
  qiao__tuidao_cards = "颓盗·杀闪", [":qiao__tuidao_cards"] = "本回合，你可以将一张〖颓盗〗获得的牌当【杀】或【闪】使用或打出。", ["#qiao__tuidao-use"] = "将本回合〖颓盗〗获得的一张牌当【杀】或【闪】",
  ["#qiao__zheji-from"] = "折戟：选择伤害来源势力的一名角色，移交其装备",
  ["#qiao__zheji-give"] = "折戟：将选定的装备牌交给另一名角色",
  ["#qiao__zheji-use"] = "折戟：你可以使用一张牌",
}
return package
