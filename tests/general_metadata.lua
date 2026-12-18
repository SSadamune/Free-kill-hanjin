-- 直接读取当前扩展和引擎翻译，不依赖本地专栏或采集工具。
local Meta = require "packages.qiao.pkg.qiao_mode.general_metadata"
local credits = require "packages.qiao.pkg.qiao_mode.data.general_credits"
local voices = require "packages.qiao.pkg.qiao_mode.data.general_voice_lines"
local Commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"

Testqiao_general_metadata = {}

function Testqiao_general_metadata:testRosterAndIllustrations()
  local generals, wings, guestArt, registered, artists, designers = 0, 0, 0, 0, 0, 0
  for id, info in pairs(credits) do
    local general = Fk.generals[id]
    lu.assertNotNil(general, id)
    lu.assertEquals(general.package.extensionName, "qiao")
    if Commander.retinues[id] then
      wings = wings + 1
      lu.assertNil(info.normal)
      lu.assertNil(info.guest)
      lu.assertEquals(Fk:translate("illustrator:" .. id), "illustrator:" .. id)
    else
      generals = generals + 1
      lu.assertNotNil(info.normal.title)
      if info.designer then designers = designers + 1 end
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
  lu.assertEquals({ generals, wings, guestArt, registered, artists, designers }, {332, 27, 140, 135, 457, 4})
  lu.assertNil(Meta.detail("caocao"))
  lu.assertNil(Meta.detail("qiao_heg__qun073"))
end

function Testqiao_general_metadata:testScopesAndGuestFallback()
  local id = "qiao_heg__wu052"
  local info = Meta.detail(id).credits
  lu.assertEquals(info.normal.title, "志存补益")
  lu.assertEquals(info.guest.title, "子皮之诚")
  lu.assertEquals(Fk:translate("illustrator:" .. id), "YanBai")
  lu.assertEquals(info.guest.illustrator, "zoo")
  lu.assertNil(Guest.guests.qiao_heg__han014)
  lu.assertEquals(credits.qiao_heg__han014.guest.illustrator, "黯荧岛")
  lu.assertEquals(Fk:translate("#qiao_heg__han001"), "幽宫饲龙")
  lu.assertEquals(credits.qiao_heg__han001.normal.title, "遥日瞬熄")
  lu.assertStrContains(Fk:translate("designer:qiao_heg__han070"), "拉普拉斯")
  lu.assertNil(credits.qiao_heg__shu002.designer)
  lu.assertStrContains(credits.qiao_heg__shu002.proposals[1].label, "武圣")
  lu.assertEquals(Fk:translate("cv:qiao_heg__em_han003"), "凉辰")
  lu.assertEquals(credits.qiao_heg__em_han003.writers[1].author, "晓哲")
end

function Testqiao_general_metadata:testTranscriptCoverage()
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
  lu.assertEquals({ lines, references, deaths, wingLines }, {666, 670, 104, 10})
end

function Testqiao_general_metadata:testSpecialCases()
  local liu = Meta.detail("qiao_heg__em_han003")
  local sima = Meta.detail("qiao_heg__em_am_wei002_jin009")
  lu.assertEquals(#liu.lines, 38)
  lu.assertEquals(#sima.lines, 31)
  local function count(group, kind)
    return #table.filter(group.lines, function(l) return l.kind == kind end)
  end
  lu.assertEquals(count(liu, "技能卡"), 16)
  lu.assertEquals(count(liu, "大旗"), 6)
  lu.assertEquals(count(sima, "大旗借用技能"), 12)
  lu.assertEquals(count(sima, "灭国"), 6)
  local zhou = Meta.detail("qiao_heg__wujin046")
  lu.assertEquals(count(zhou, "衍生技"), 4)
  lu.assertEquals(zhou.retinues[1].id, "qiao_heg__retinue_wunan_jun")
  lu.assertEquals(#zhou.retinues[1].lines, 2)
  local key = "$qiao__skill_wu003_2"
  lu.assertNotEquals(Fk:translate(key .. "_qiao_heg__wujin0461"), key .. "_qiao_heg__wujin0461")
  lu.assertEquals(Fk:translate(key .. "1"), key .. "1")
  lu.assertStrContains(Fk:translate("~qiao_heg__wei044"), "因发动脱先而死")
  lu.assertEquals(Fk:translate("$qiao_lord_ascension1"), "君主升变")
end

return { name = "qiao_general_metadata" }
