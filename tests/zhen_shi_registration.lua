-- 阵/势包新增翼从与统领来源的正式登记验收。
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"

local QINGZHOU = "ziqiao_heg__retinue_qingzhou_jingrui"
local LUJIANG = "ziqiao_heg__retinue_lujiang_shangjia"
local BAZHEN = "ziqiao_heg__retinue_bazhenbing"

Testziqiao_zhen_shi_registration = {
  setup = function() end,
  tearDown = function() end,
}

function Testziqiao_zhen_shi_registration:testRetinuesAndPackages()
  local prefix = {
    [QINGZHOU] = "ziqiao_prefix_shi",
    [LUJIANG] = "ziqiao_prefix_shi",
    [BAZHEN] = "ziqiao_prefix_zhen",
  }
  for _, id in ipairs({ QINGZHOU, LUJIANG, BAZHEN }) do
    local general = assert(Fk.generals[id], "missing retinue general: " .. id)
    lu.assertEquals(general.package.name, "ziqiao_zhenshi")
    lu.assertEquals(general.prefix, prefix[id])
    lu.assertEquals(Fk:translate(general.prefix), id == BAZHEN and "阵" or "势")
    lu.assertTrue(Commander.isRetinue(id))
    local skill = assert(S.skillFor(id), "missing instance-source mapping: " .. id)
    lu.assertTrue(Fk.skills[skill]:isPlayerSkill(), skill)
    lu.assertEquals(Fk:translate(skill), Fk:translate(id))
  end
  lu.assertEquals(S.skillFor(QINGZHOU), "ziqiao__retinue_skill_qingzhou_jingrui")
  lu.assertEquals(S.skillFor(LUJIANG), "ziqiao__retinue_skill_lujiang_shangjia")
  lu.assertEquals(S.skillFor(BAZHEN), "ziqiao__retinue_skill_bazhenbing")
end

function Testziqiao_zhen_shi_registration:testCommanders()
  for _, id in ipairs({
    "ziqiao_heg__wei023", "ziqiao_heg__wu023", "ziqiao_heg__shu012",
    "ziqiao_heg__jin023", "ziqiao_heg__em_qun010",
  }) do
    lu.assertTrue(Commander.isCommander(id), "missing commander source: " .. id)
  end
  lu.assertTrue(Commander.isSoldier(QINGZHOU))
  lu.assertTrue(Commander.isSoldier(LUJIANG))
  lu.assertTrue(Commander.isSoldier(BAZHEN))
end

function Testziqiao_zhen_shi_registration:testLureTigerDependencyIsAvailable()
  local card = assert(Fk.all_card_types["ziqiao__lure_tiger"])
  -- 锁定上游的 lure_tiger_skill 已真实注册（非 inert 空壳）；八阵兵入口可复用。
  local skill = assert(Fk.skills[card.skill.name])
  lu.assertTrue(#skill:getSkeleton().effects > 0)
  lu.assertNotNil(Fk.skills["ziqiao__retinue_skill_bazhenbing"])
end

function Testziqiao_zhen_shi_registration:testAllReviewedGeneralsRegistered()
  local expected={
    "ziqiao_heg__em_shu001",
    "ziqiao_heg__em_qun010",
    "ziqiao_heg__em_wu001",
    "ziqiao_heg__em_wei001",
    "ziqiao_heg__han014",
    "ziqiao_heg__han015",
    "ziqiao_heg__han019",
    "ziqiao_heg__han022",
    "ziqiao_heg__jin006",
    "ziqiao_heg__jin017",
    "ziqiao_heg__jin022b",
    "ziqiao_heg__jin023",
    "ziqiao_heg__qun006",
    "ziqiao_heg__qun011",
    "ziqiao_heg__qun024",
    "ziqiao_heg__qun081",
    "ziqiao_heg__shu012",
    "ziqiao_heg__shu018b",
    "ziqiao_heg__shu019",
    "ziqiao_heg__shu021",
    "ziqiao_heg__wei017",
    "ziqiao_heg__wei018",
    "ziqiao_heg__wei023",
    "ziqiao_heg__wei032",
    "ziqiao_heg__wu010",
    "ziqiao_heg__wu017",
    "ziqiao_heg__wu020",
    "ziqiao_heg__wu023",
  }
  lu.assertEquals(#expected,28)
  local zhen = {
    "ziqiao_heg__han014", "ziqiao_heg__han015", "ziqiao_heg__wei018", "ziqiao_heg__wei032",
    "ziqiao_heg__shu012", "ziqiao_heg__shu018b", "ziqiao_heg__wu017", "ziqiao_heg__wu020",
    "ziqiao_heg__qun011", "ziqiao_heg__qun081", "ziqiao_heg__jin006", "ziqiao_heg__jin023",
    "ziqiao_heg__em_shu001",
  }
  local shi = {
    "ziqiao_heg__han019", "ziqiao_heg__han022", "ziqiao_heg__wei017", "ziqiao_heg__wei023",
    "ziqiao_heg__shu019", "ziqiao_heg__shu021", "ziqiao_heg__wu010", "ziqiao_heg__wu023",
    "ziqiao_heg__qun006", "ziqiao_heg__qun024", "ziqiao_heg__jin017", "ziqiao_heg__jin022b",
    "ziqiao_heg__em_qun010",
  }
  lu.assertEquals(#zhen + #shi, 26)
  local bian = { "ziqiao_heg__em_wu001" }
  local quan = { "ziqiao_heg__em_wei001" }
  local prefix = {}
  for _, id in ipairs(zhen) do prefix[id] = "ziqiao_prefix_zhen" end
  for _, id in ipairs(shi) do prefix[id] = "ziqiao_prefix_shi" end
  for _, id in ipairs(bian) do prefix[id] = "ziqiao_prefix_bian" end
  for _, id in ipairs(quan) do prefix[id] = "ziqiao_prefix_quan" end
  local prefixText = { ziqiao_prefix_zhen = "阵", ziqiao_prefix_shi = "势",
    ziqiao_prefix_bian = "变", ziqiao_prefix_quan = "权" }
  local ClientUtil = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client_util"
  for _,id in ipairs(expected) do
    local general=assert(Fk.generals[id],"missing reviewed general: "..id)
    local want=assert(prefix[id],"missing prefix expectation: "..id)
    lu.assertEquals(general.package.name,"ziqiao_zhenshi")
    lu.assertEquals(general.prefix, want)
    lu.assertEquals(Fk:translate(general.prefix), prefixText[want])
    lu.assertEquals(ClientUtil:getGeneralData(id).prefix, want)
  end
  local Versions=require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_versions"
  lu.assertTrue(Fk.generals["ziqiao_heg__em_shu001"].hidden)
  lu.assertTrue(Fk.generals["ziqiao_heg__em_qun010"].hidden)
  lu.assertTrue(Fk.generals["ziqiao_heg__em_wu001"].hidden)
  lu.assertTrue(Fk.generals["ziqiao_heg__em_wei001"].hidden)
  lu.assertNotNil(Versions.lords["ziqiao_heg__em_shu001"])
  lu.assertNotNil(Versions.lords["ziqiao_heg__em_qun010"])
  lu.assertNotNil(Versions.lords["ziqiao_heg__em_wu001"])
  lu.assertNotNil(Versions.lords["ziqiao_heg__em_wei001"])

  local lords = {
    { lord = "ziqiao_heg__em_shu001", normal = "ziqiao_heg__shu001", display = "君刘备", name = "刘备" },
    { lord = "ziqiao_heg__em_qun010", normal = "ziqiao_heg__qun010", display = "君张角", name = "张角" },
    { lord = "ziqiao_heg__em_wu001", normal = "ziqiao_heg__wu001", display = "君孙权", name = "孙权" },
    { lord = "ziqiao_heg__em_wei001", normal = "ziqiao_heg__wei001", display = "君曹操", name = "曹操" },
  }
  for _, entry in ipairs(lords) do
    local text = Fk:translate(entry.lord)
    local visible = text:gsub("<[^>]+>", "")
    lu.assertEquals(Fk.generals[entry.lord].trueName, entry.name)
    lu.assertEquals(text, '<font color="#FFFF00">君</font>' .. entry.name)
    lu.assertEquals(visible, entry.display)
    lu.assertEquals(Fk:translate(entry.normal), entry.name)
  end
end

return { name = "ziqiao_zhen_shi_registration" }
