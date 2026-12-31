-- 正式可见技能/旗/公开牌堆的本地化完整性检查。
-- 只覆盖会在技能面板、旗状态栏或牌名中显示的键；内部规则/代理技能不强行配文案。
Testziqiao_translation_completeness = {}

function Testziqiao_translation_completeness:testSkillReferenceCatalog()
  local references = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_references"
  local sameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
  local ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
  local catalog = references.catalog()
  local skills, byId = {}, {}
  for _, skill in ipairs(catalog.skills) do
    lu.assertEquals(sameName.canonicalHistoryKey(skill.id), skill.id)
    skills[skill.title] = skill
    byId[skill.id] = skill
  end
  lu.assertEquals(catalog.skillAliases[sameName.instanceName(ci.CONSUME)], ci.CONSUME)
  lu.assertEquals(byId[ci.CONSUME].description, Fk:translate(":" .. ci.MARK))

  local banner = byId.ziqiao__skill_em_wu001_flag
  lu.assertEquals(banner.description, Fk:getDescription(banner.id))
  lu.assertEquals(banner.page, "banner")
  local faFlags = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.fa_flags"
  for id, title in pairs(faFlags) do
    if id:sub(1, 1) ~= ":" then
      lu.assertEquals(byId[id].page, "banner")
      lu.assertEquals(byId[id].description, faFlags[":" .. id])
      lu.assertStrContains(skills["君主大旗"].description, title)
      lu.assertEquals(Fk:translate("@!!" .. id), title)
      local tooltip = Fk:translate(":@!!" .. id)
      lu.assertStrContains(tooltip, "<br/>")
      local plain = tooltip:gsub("<br/>", "\n"):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&amp;", "&")
      lu.assertEquals(plain, faFlags[":" .. id])
    end
  end
  lu.assertNil(byId.ziqiao__wu_turn_effects_second_source, "没有正式说明的内部后续效果不能进入详情索引")
  lu.assertNil(skills["诏书"].page)
  lu.assertStrContains(skills["烽火"].description, "缘江烽火图")
  lu.assertEquals(skills["统领能力"].description, Fk:translate(":ziqiao_commander_ability"))
  lu.assertEquals(skills["野心家"].description, Fk:translate(":@!!wild"))
  lu.assertEquals(catalog.cards["杀"].id, "ziqiao__slash")
  lu.assertEquals(catalog.cards["赤霄剑"].description, Fk:translate(":ziqiao__chixiao_sword"))
  lu.assertNotNil(catalog.cards["洛水之誓"])
  lu.assertEquals(catalog.cards["挟天子"].id, "ziqiao__threaten_emperor")
  lu.assertEquals(catalog.cards["赋礼"].description, Fk:translate(":battle_royal_fuli"))
  lu.assertNotNil(skills["军令三"])
  lu.assertStrContains(catalog.variants["雷杀·孤军"][1].description, "应变·孤军")
  lu.assertStrContains(catalog.variants["挟天子以令诸侯·合纵"][1].description, "合纵")
  local pages = {}
  for _, entry in ipairs(catalog.generals) do
    pages[entry.title] = entry.page
  end
  lu.assertEquals(pages["并州狼骑"], "retinue")
  lu.assertEquals(pages["司马师"], "general")
  local liuBei = table.find(catalog.generals, function(entry) return entry.id == "ziqiao_heg__shu001" end)
  local jiangWei = table.find(catalog.generals, function(entry) return entry.id == "ziqiao_heg__shu012" end)
  lu.assertEquals(liuBei.lord, "ziqiao_heg__em_shu001")
  lu.assertEquals(jiangWei.commander.retinues, { "ziqiao_heg__retinue_bazhenbing" })
  for _, general in ipairs(catalog.generals) do
    if general.commander and general.id:startsWith("ziqiao_heg__") then
      lu.assertNotNil(catalog.cards[general.commander.card], general.id)
      for _, retinue in ipairs(general.commander.retinues) do
        lu.assertEquals(pages[Fk:translate(retinue)], "retinue", retinue)
      end
    end
  end
end

function Testziqiao_translation_completeness:testZhenshiOverviewOrderUsesCategoryPackKingdomAndNumber()
  local ranks = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.general_overview").zhenshiRanks()
  local ordered = {
    "em_shu001", "em_qun010", "em_wu001", "em_wei001",
    "han014", "han015", "wei018", "wei032", "shu012", "shu018b", "wu017", "qun011", "jin023",
    "han019", "jin022b", "han023", "jin020", "han003", "jin024",
    "retinue_bazhenbing", "retinue_qingzhou_jingrui", "retinue_lujiang_shangjia",
    "retinue_feixiongjun", "retinue_wudang_feijun", "retinue_hucheer",
  }
  for i, name in ipairs(ordered) do
    local rank = assert(ranks["ziqiao_heg__" .. name], name)
    if i > 1 then lu.assertTrue(ranks["ziqiao_heg__" .. ordered[i - 1]] < rank, name) end
  end
  lu.assertNil(ranks.ziqiao_heg__han001)
  lu.assertEquals(Fk:translate("ziqiao_guest_illustrations", "zh_CN"), "客将")
end

function Testziqiao_translation_completeness:testEmbeddedDescriptionsAreRegisteredForDisplayOnly()
  local references = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_references"
  local ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
  local qun = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_qun"
  local related = {
    [ci.SKILL] = ci.CONSUME,
    [qun.BANNER_SKILL] = qun.ENTRY,
    ziqiao__skill_shu021_2 = "ziqiao__skill_shu021_3",
  }
  local originals = {}
  for parent in pairs(related) do originals[parent] = Fk:translate(":" .. parent) end

  local catalog = references.catalog()
  local byId = {}
  for _, skill in ipairs(catalog.skills) do byId[skill.id] = skill end
  for parent, target in pairs(related) do
    local omission = catalog.omissions[parent]
    lu.assertEquals(omission.target, target)
    lu.assertStrContains(originals[parent], omission.fragments[1])
    lu.assertEquals(Fk:translate(":" .. parent), originals[parent])
    lu.assertEquals(byId[parent].description, Fk:getDescription(parent))
    lu.assertStrContains(byId[target].description, Fk:translate(":" .. target))
  end
  lu.assertStrContains(byId[ci.CONSUME].description, "〖赐〗是一种国战标记：")
  local bannerTip = Fk:translate(":@!!" .. ci.SKILL)
  lu.assertNotStrContains(bannerTip, Fk:translate(":" .. ci.MARK))
  lu.assertStrContains(bannerTip, "置为“赐”")
  lu.assertStrContains(bannerTip, "交给其")
  lu.assertStrContains(bannerTip, "并防止之")
end

local PUBLIC_SKILLS = {
  "ziqiao__skill_em_han001_banner",
  "ziqiao__skill_em_han001_consume",
  "ziqiao__skill_em_jin001_banner",
  "ziqiao__skill_em_wei001_banner",
  "ziqiao__skill_em_wu001_flag_entry",
  "ziqiao__skill_em_wu001_flag",
  "ziqiao__gongxin",
  "ziqiao__em_qun010_banner",
}

local PUBLIC_PROMPTS = {
  "#ziqiao__skill_han002_1-invoke",
  "#ziqiao__skill_han018_1-invoke",
  "#ziqiao__skill_em_wu001_flag-grant",
  "#ziqiao__skill_em_wu001_flag-remove",
  "#ziqiao__gongxin-prompt",
  "#ziqiao__gongxin-panel",
  "#ziqiao__gongxin-discard",
  "#ziqiao__gongxin-top",
  "#ziqiao__gongxin-end",
  "#ziqiao_adaptation_add_target",
  "#ziqiao_adaptation_remove_target",
  "#ziqiao_adaptation_discard_equip",
  "#ziqiao_adaptation_ignore",
  "#InvokeSkillZiqiaoAdaptation",
  "#ziqiao_retinue_skill_mushun_delay",
  "#ziqiao__skill_jin013_2_effect",
  "ziqiao__zouyu_fan_delay",
  "#ziqiao_vine_nullifies",
  "#ziqiao__halberd_active",
  "#ziqiao_temporary_effect_ended",
  "#ZiqiaoChuanxinReveal1",
  "#ZiqiaoChuanxinReveal2",
  "#ZiqiaoChuanxinReveal3",
  "#ziqiao__skill_shu015_2-card",
}

local PUBLIC_PILES = {
  (require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_han").PILE,
  "ziqiao_em_wu001_fenghuo",
  "ziqiao_em_qun010_tianbing",
  "$sa_carriage",
  "@[ziqiao_luanji_suits]",
  "@[ziqiao_kannan_damage]-turn",
  "@[ziqiao_keqing]",
  "@[ziqiao_bingzhou_pairs]",
  "@@ziqiao_bazhen_viewas",
  "@@ziqiao_feiying_layers",
}

function Testziqiao_translation_completeness:testPublicSkillsHaveNameAndDescription()
  for _, name in ipairs(PUBLIC_SKILLS) do
    local shown = Fk:translate(name)
    local desc = Fk:translate(":" .. name)
    lu.assertNotEquals(shown, name, "可见技能缺名称：" .. name)
    lu.assertNotEquals(desc, ":" .. name, "可见技能缺说明：" .. name)
    lu.assertTrue(#desc > 0, "可见技能说明为空：" .. name)
  end
end

function Testziqiao_translation_completeness:testPublicPromptsAreTranslated()
  for _, key in ipairs(PUBLIC_PROMPTS) do
    lu.assertNotEquals(Fk:translate(key), key, "请求提示缺本地化：" .. key)
  end
end

function Testziqiao_translation_completeness:testChineseChoiceAndPanelLabels()
  for key, expected in pairs {
    ziqiao_fenshi_close = "关闭", damage1 = "造成1点伤害",
    mainGeneral = "主将", deputyGeneral = "副将",
    ["$Hand"] = "手牌区", ziqiao_zongyu_candidates = "候选牌", pile_discard = "弃牌堆",
  } do
    lu.assertEquals(Fk:translate(key, "zh_CN"), expected, key)
  end
end

function Testziqiao_translation_completeness:testCaiFurenAndLiuBiaoAreCompanions()
  local cai, liu = Fk.generals.ziqiao_heg__qun033, Fk.generals.ziqiao_heg__qunhan030
  lu.assertTrue(cai:isCompanionWith(liu))
  lu.assertTrue(liu:isCompanionWith(cai))
  lu.assertEquals(Fk:translate(liu.name, "zh_CN"), "刘表")
end

function Testziqiao_translation_completeness:testPublicPilesAndMarksHaveReadableText()
  for _, name in ipairs(PUBLIC_PILES) do
    lu.assertNotEquals(Fk:translate(name), name, "公开牌堆缺本地化：" .. name)
  end
  local retinues = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
  lu.assertEquals(Fk:translate(retinues.PUBLIC_MARK, "zh_CN"), "翼从")
  lu.assertEquals(Fk:translate(retinues.PUBLIC_MARK:sub(3), "zh_CN"), "翼从")
  for _, name in ipairs({ "ziqiao_use_target_policy", "ziqiao_commander_sources" }) do
    local spec = assert(Fk.qml_marks[name], "缺少 QML 标记注册：" .. name)
    lu.assertEquals(spec.how_to_show(), "#hidden", "内部标记应隐藏：" .. name)
  end
end

function Testziqiao_translation_completeness:testFormalContentHasText()
  local missing = {}
  local published = Fk.extensions.ziqiao_hanjin
  local function check(key)
    local text = Fk:translate(key, "zh_CN")
    if text == key or text == "" then missing[#missing + 1] = key end
  end

  lu.assertEquals(Fk:translate("jin", "zh_CN"), "晋")
  for id, general in pairs(Fk.generals) do
    if table.contains(published, general.package.name) then
      check(id)
      check(general.kingdom)
      for _, companion in ipairs(general.companions) do
        if companion:startsWith("ziqiao_heg__") then check(companion) end
      end
      if general.subkingdom and general.subkingdom ~= "" then check(general.subkingdom) end
      if general.prefix and general.prefix ~= "" then check(general.prefix) end
      for _, skill in ipairs(general:getSkillNameList(true, true)) do
        check(skill)
        check(":" .. skill)
      end
    end
  end
  for id, card in pairs(Fk.all_card_types) do
    if card.package and table.contains(published, card.package.name) then
      check(id)
      check(":" .. id)
    end
  end
  lu.assertEquals(#missing, 0, "正式内容缺少可见文案：" .. table.concat(missing, ", "))
end

function Testziqiao_translation_completeness:testDelayedEffectsHaveTheirSourceName()
  for key, expected in pairs {
    ["#ziqiao_jin017_cruise"] = "遄征",
    ziqiao__han019_1_rule = "烈医",
    ziqiao__jin_adaptation_rule = "前驱",
    ziqiao__jin_sources_rule = "复礼",
    ziqiao__skill_em_wu001_rule = "缘江烽火图",
    ziqiao__wei023_hengjiang_rule = "横江",
    ziqiao__wu020_pojun_rule = "破军",
    ziqiao__jin_deck_rule = "权变",
    ziqiao__wu_turn_effects = "好施",
  } do
    lu.assertEquals(Fk:translate(key, "zh_CN"), expected, key)
    local skeleton = Fk.skill_skels[key]
    for index, effect in ipairs(skeleton.effect_names) do
      local isTianyi = key == "ziqiao__wu_turn_effects" and skeleton.effects[index]:isInstanceOf(ProhibitSkill)
      lu.assertEquals(Fk:translate(effect, "zh_CN"), isTianyi and "天义" or expected, effect)
    end
  end
end

return { name = "ziqiao_translation_completeness" }
