-- 直接读取当前扩展和引擎翻译，不依赖本地专栏或采集工具。
local Meta = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.general_metadata"
local credits = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.data.general_credits"
local voices = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.data.general_voice_lines"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Guest = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions"
local LtkUI = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"

local mx = Fk.packages.ziqiao_miaoxian and 1 or 0
local ys = Fk.packages.ziqiao_yinshi and 1 or 0

Testziqiao_general_metadata = {}

function Testziqiao_general_metadata:testGeneralWithMissingSkills()
  -- 锁定的国战包引用其他扩展的技能。缺少全部技能时仍能查看资料和反向珠联璧合。
  local hui = LtkUI:getGeneralDetail("ol_heg__xiahouhui")
  lu.assertEquals(hui.skill, {})
  lu.assertEquals({ hui.extension, hui.kingdom, hui.hp, hui.maxHp, hui.gender },
    { "hegemony", "jin", 3, 3, General.Female })
  -- 两个版本的司马师都登记了夏侯徽，按真名只显示一次。
  lu.assertEquals(table.map(hui.companions, function(id) return Fk.generals[id].trueName end), { "simashi" })

  -- 缺少首个技能不影响其后技能的原文，也不从武将牌上删除技能。
  local xunyu = LtkUI:getGeneralDetail("hs__xunyu")
  lu.assertEquals(xunyu.skill, {
    { name = "hs__jieming", description = Fk:getDescription("hs__jieming"), is_related_skill = false },
  })
  lu.assertEquals(Fk.generals.hs__xunyu.all_skills[1][1], "quhu")
end

function Testziqiao_general_metadata:testMissingRelatedSkillKeepsParent()
  local hong = LtkUI:getGeneralDetail("nos_heg__caohong")
  lu.assertEquals(table.map(hong.skill, function(skill) return skill.name end),
    { "nos_heg__huyuan", "nos_heg__heyi" })
  lu.assertFalse(hong.skill[2].is_related_skill)
  lu.assertEquals(hong.skill[2].description, Fk:getDescription("nos_heg__heyi"))
  lu.assertTrue(table.contains(hong.companions, "hs__caoren"))
  lu.assertEquals(Fk.skill_skels.nos_heg__heyi.related_skills, { "feiying" })
end

function Testziqiao_general_metadata:testCatalogSourceSkipsMissingSkills()
  -- 内置核心的源码页对每个名字直接读取 Fk.skill_skels[name].file_path。
  local pack = Package:new("ziqiao_test_catalog")
  local direct = General:new(pack, "ziqiao_test__direct", "wei", 4)
  direct:addRelatedSkill("feiying")
  direct:addRelatedSkill("nos_heg__huyuan")
  lu.assertEquals(direct:getSkillNameList(true, true), { "nos_heg__huyuan" })
  lu.assertEquals(direct.related_other_skills, { "feiying", "nos_heg__huyuan" })

  -- 模拟第一层〖鹤翼〗存在，但它引用的第二层〖飞影〗未安装。
  local nested = General:new(pack, "ziqiao_test__nested", "wei", 4)
  nested:addSkill("nos_heg__huyuan")
  local parent = Fk.skill_skels.nos_heg__huyuan
  local original = parent.related_skills
  parent.related_skills = { "nos_heg__heyi" }
  local ok, names = pcall(nested.getSkillNameList, nested, true, true)
  parent.related_skills = original
  lu.assertTrue(ok, tostring(names))
  lu.assertEquals(names, { "nos_heg__huyuan", "nos_heg__heyi" })
end

local function search(criteria, candidates)
  local filter = {
    name = "", title = "", headnote = "", endnote = "", kingdoms = {}, maxHps = {}, hps = {},
    genders = {}, skillName = "", skillDesc = "", designer = "", voiceActor = "",
    illustrator = "", audioText = "", enabledStates = {}, skinStates = {},
  }
  for field, value in pairs(criteria) do filter[field] = value end
  local result = LtkUI:filterAllGenerals(filter, candidates)
  for field, value in pairs(criteria) do lu.assertEquals(filter[field], value) end
  return result
end

function Testziqiao_general_metadata:testCatalogSearchWithMissingRelatedSkill()
  local matches = LtkUI:searchAllGenerals("乔")
  lu.assertTrue(table.contains(matches, "ziqiao_heg__wu006"))
  lu.assertTrue(table.contains(matches, "ziqiao_heg__wu011"))
  -- 外置核心还搜索技能名。不能因为缺少〖飞影〗就跳过曹洪或整个分包。
  if UsingNewCore then
    lu.assertTrue(table.contains(LtkUI:searchAllGenerals("鹤翼"), "nos_heg__caohong"))
    lu.assertTrue(table.contains(LtkUI:searchGenerals("hegemony_nos", "NOS_HEG__HEYI"), "nos_heg__caohong"))
  end
end

function Testziqiao_general_metadata:testCatalogSkillFiltersWithMissingRelatedSkill()
  local id = "nos_heg__caohong"
  local hong = Fk.generals[id]
  lu.assertEquals(hong:getSkillNameList(true, true), { "nos_heg__huyuan", "nos_heg__heyi" })
  lu.assertEquals(search({ skillName = "鹤翼", skillDesc = "同一队列" }, { id, "caocao" }), { id })
  lu.assertEquals(search({ skillName = "feiying" }, { id }), {})
  lu.assertEquals(Fk.skill_skels.nos_heg__heyi.related_skills, { "feiying" })
  -- 同一技能引用的第一项缺失，仍可按后续已注册的相关技能查到武将。
  local duo = "ol_heg__zhanghuyuechen"
  lu.assertEquals(search({ skillName = "nos__xiaoguo" }, { duo }), { duo })
end

function Testziqiao_general_metadata:testSearchIllustrationCredits()
  for id, info in pairs(credits) do
    for _, face in ipairs({ info.normal, info.guest }) do
      lu.assertEquals(search({ title = face.title }, { id }), { id }, id .. face.title)
      if face.illustrator then
        lu.assertEquals(search({ illustrator = face.illustrator }, { id }), { id }, id .. face.illustrator)
      end
    end
  end
end

function Testziqiao_general_metadata:testCombinedGeneralFilters()
  local id = "ziqiao_heg__wu052"
  lu.assertEquals(Fk:translate("#" .. id), "子皮之诚")
  lu.assertEquals(search({ title = "存补", illustrator = "zoo", name = "严畯" }), { id })
  lu.assertEquals(search({ title = "子皮", illustrator = "YanBai" }, { id }), { id })
  lu.assertEquals(search({ title = "志存", designer = "不存在" }, { id }), {})
  lu.assertEquals(search({ title = "志存", illustrator = "z.o" }, { id }), {})
  lu.assertEquals(search({ illustrator = "zoo" }, {}), {})
  local mixed = { id, "caocao", "ziqiao_heg__han002" }
  lu.assertEquals(search({ illustrator = "zoo" }, mixed), { id, "ziqiao_heg__han002" })
  lu.assertEquals(search({ illustrator = "黯荧岛" }, { "ziqiao_heg__han014" }), { "ziqiao_heg__han014" })
  lu.assertEquals(search({ title = Fk:translate("#caocao") }, { "caocao" }), { "caocao" })
end

function Testziqiao_general_metadata:testSearchDisplayedTranscripts()
  local total, wingLines = 0, 0
  for id, info in pairs(credits) do
    if info.normal then
      local detail = Meta.detail(id)
      local function check(lines)
        for _, line in ipairs(lines or {}) do
          lu.assertEquals(search({ audioText = line.text }, { id }), { id }, id .. line.text)
          total = total + 1
        end
      end
      check(detail.lines)
      for _, wing in ipairs(detail.retinues or {}) do
        check(wing.lines)
        wingLines = wingLines + #(wing.lines or {})
      end
    end
  end
  lu.assertEquals({ total, wingLines }, { 670 + 34 * mx + 12 * ys, 14 })
end

function Testziqiao_general_metadata:testTranscriptSearchOwnership()
  local zhou, lv = "ziqiao_heg__wujin046", "ziqiao_heg__wu003"
  lu.assertEquals(search({ audioText = "胡羌之寇" }), { zhou })
  lu.assertEquals(search({ audioText = "手不释卷" }, { lv, zhou }), { zhou })
  lu.assertEquals(search({ audioText = "随周大人之义", name = "周处" }), { zhou })
  lu.assertEquals(search({ audioText = "随周大人之义", title = "浪子", illustrator = "枭瞳" }), { zhou })
  lu.assertEquals(search({ audioText = "随周大人之义", name = "吕蒙" }), {})
  local owners = { "ziqiao_heg__wei061", "ziqiao_heg__wei034" }
  lu.assertEquals(search({ audioText = "发现敌军主将" }, { owners[1], zhou, owners[2] }), owners)
  lu.assertEquals(search({ audioText = "因发动脱先而死" }, { "ziqiao_heg__wei044" }), { "ziqiao_heg__wei044" })
  local caocao = Fk:translate("~caocao")
  lu.assertNotEquals(caocao, "~caocao")
  lu.assertEquals(search({ audioText = caocao }, { zhou, "caocao" }), { "caocao" })
  lu.assertEquals(search({ audioText = "小小.*畜" }, { zhou }), {})
  lu.assertEquals(search({ audioText = "[" }), {})
end


function Testziqiao_general_metadata:testRosterAndIllustrations()
  local generals, wings, guestArt, registered, artists = 0, 0, 0, 0, 0
  for id, info in pairs(credits) do
    local general = Fk.generals[id]
    lu.assertNotNil(general, id)
    lu.assertEquals(general.package.extensionName, "ziqiao_hanjin")
    if Commander.retinues[id] then
      wings = wings + 1
      lu.assertNil(info.normal)
      lu.assertNil(info.guest)
      lu.assertEquals(info.designer, id == "ziqiao_heg__retinue_wenhu" and "谦豫" or nil, id)
      lu.assertEquals(Fk:translate("illustrator:" .. id), "illustrator:" .. id)
    else
      generals = generals + 1
      lu.assertNotNil(info.normal.title)
      lu.assertTrue(type(info.designer) == "string" and info.designer ~= "", id)
      lu.assertEquals(Fk:translate("designer:" .. id), info.designer, id)
      lu.assertNil(info.designer:find("三国杀设计吧"), id)
      if info.guest then guestArt = guestArt + 1 end
      if Guest.guests[id] then
        registered = registered + 1
        lu.assertNotNil(info.guest, id)
      end
      for _, face in ipairs({ info.normal, info.guest }) do
        if face.illustrator then
          artists = artists + 1
          lu.assertNotEquals(face.illustrator, "XXX")
          lu.assertNotEquals(face.illustrator, "佚名")
        end
      end
    end
  end
  lu.assertEquals({ generals, wings, guestArt, registered, artists }, {
    332 + 12 * mx + 6 * ys, 27, 140 + 6 * mx + ys, 135 + 6 * mx, 457 + 17 * mx + 7 * ys,
  })
  lu.assertNil(Meta.detail("caocao"))
  lu.assertEquals(Meta.detail("ziqiao_heg__qun073") ~= nil, mx == 1)
  lu.assertEquals(Meta.detail("ziqiao_heg__ys006") ~= nil, ys == 1)
end

function Testziqiao_general_metadata:testSkillDesigners()
  local expected = {
    shu001 = "乔剪", wei044 = "乔剪", wei061 = "乔剪", em_wei014 = "乔剪",
    hanwei032 = "乔剪", wujin046 = "乔剪", qun081 = "乔剪",
    jin022a = "紫乔&黑寡妇", shu078 = "紫乔&翊策", wu078 = "紫乔&猫咪大院&贞木",
    shu002 = "石激改", shu004 = "贞木&汉晋群友改", shuxxx = "拉拉&纵横改",
    han070 = "拉拉", han016 = "伊莱&顾修", wu018 = "西凉", shu054 = "司天&翊策改",
    am_wu122 = "乔剪改", wu122 = "猪猪", jin014 = "聆星", retinue_wenhu = "谦豫",
  }
  for suffix, name in pairs(expected) do
    local id = "ziqiao_heg__" .. suffix
    lu.assertEquals(Meta.detail(id).credits.designer, name, id)
    lu.assertEquals(Fk:translate("designer:" .. id), name, id)
  end
  lu.assertEquals(credits.ziqiao_heg__han070.proposals[1].author, "拉拉")
  lu.assertEquals(credits.ziqiao_heg__qun081.proposals[1].author, "玩点版本")
end

function Testziqiao_general_metadata:testScopesAndGuestFallback()
  local id = "ziqiao_heg__wu052"
  local info = Meta.detail(id).credits
  lu.assertEquals(info.normal.title, "志存补益")
  lu.assertEquals(info.guest.title, "子皮之诚")
  lu.assertEquals(Fk:translate("illustrator:" .. id), "YanBai")
  lu.assertEquals(info.guest.illustrator, "zoo")
  lu.assertNil(Guest.guests.ziqiao_heg__han014)
  lu.assertEquals(credits.ziqiao_heg__han014.guest.illustrator, "黯荧岛")
  lu.assertEquals(Fk:translate("#ziqiao_heg__han001"), "幽宫饲龙")
  lu.assertEquals(credits.ziqiao_heg__han001.normal.title, "遥日瞬熄")
  lu.assertStrContains(credits.ziqiao_heg__shu002.proposals[1].label, "武圣")
  lu.assertEquals(Fk:translate("cv:ziqiao_heg__em_han003"), "凉辰")
  lu.assertEquals(credits.ziqiao_heg__em_han003.writers[1].author, "晓哲")
end

function Testziqiao_general_metadata:testTranscriptCoverage()
  local sources, lines, references, deaths, wingLines = {}, 0, 0, 0, 0
  for id, rows in pairs(voices) do
    lu.assertNotNil(credits[id], id)
    local indices = {}
    for _, line in ipairs(rows) do
      lines = lines + 1
      for source in line.source:gmatch("[^|]+") do
        lu.assertNil(sources[source], source)
        sources[source] = true
        references = references + 1
      end
      if line.skill then
        lu.assertNotNil(Fk.skill_skels[line.skill], line.skill)
        local key = "$" .. line.skill .. "_" .. id
        indices[key] = (indices[key] or 0) + 1
        lu.assertEquals(Fk:translate(key .. indices[key]), line.text)
      elseif line.kind == "阵亡" then
        deaths = deaths + 1
        lu.assertStrContains(Fk:translate("~" .. id), line.text)
      elseif line.kind == "翼从" then
        wingLines = wingLines + 1
        lu.assertNotNil(Commander.retinues[id])
      end
    end
  end
  lu.assertEquals({ lines, references, deaths, wingLines }, {
    666 + 34 * mx + 12 * ys, 670 + 34 * mx + 12 * ys, 104 + 7 * mx, 10,
  })
end

function Testziqiao_general_metadata:testSpecialCases()
  local liu = Meta.detail("ziqiao_heg__em_han003")
  local sima = Meta.detail("ziqiao_heg__em_am_wei002_jin009")
  lu.assertEquals(#liu.lines, 38)
  lu.assertEquals(#sima.lines, 31)
  local function count(group, kind)
    return #table.filter(group.lines, function(l) return l.kind == kind end)
  end
  lu.assertEquals(count(liu, "技能卡"), 16)
  lu.assertEquals(count(liu, "大旗"), 6)
  lu.assertEquals(count(sima, "大旗借用技能"), 12)
  lu.assertEquals(count(sima, "灭国"), 6)
  local zhou = Meta.detail("ziqiao_heg__wujin046")
  lu.assertEquals(count(zhou, "衍生技"), 4)
  lu.assertEquals(zhou.retinues[1].id, "ziqiao_heg__retinue_wunan_jun")
  lu.assertEquals(#zhou.retinues[1].lines, 2)
  local key = "$ziqiao__skill_wu003_2"
  lu.assertNotEquals(Fk:translate(key .. "_ziqiao_heg__wujin0461"), key .. "_ziqiao_heg__wujin0461")
  lu.assertEquals(Fk:translate(key .. "1"), key .. "1")
  lu.assertStrContains(Fk:translate("~ziqiao_heg__wei044"), "因发动脱先而死")
  lu.assertEquals(Fk:translate("$ziqiao_lord_ascension1"), "君主升变")
end

return { name = "ziqiao_general_metadata" }
