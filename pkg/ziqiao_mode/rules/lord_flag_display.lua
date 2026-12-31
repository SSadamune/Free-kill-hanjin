local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local Qun = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_qun"

local M = {}

-- 章武的交互入口授予蜀势力队友，旗的展示仍属于拥有章武的君主。
M.shuFlag = "ziqiao__skill_em_shu001_flag"
M.flags = {
  ziqiao__yunei_quhengquan = "ziqiao__skill_em_han003_1",
  ziqiao__jiupin_zhongzhenggao = "ziqiao__skill_em_wei014_1",
  ziqiao__xutong_fuchenzhao = "ziqiao__skill_em_shu013_1",
  ziqiao__jinglan_kaijiangzhao = "ziqiao__skill_em_wu010_1",
  ziqiao__bafang_taozexi = "ziqiao__skill_em_qun004_1",
  ziqiao__quanyu_zhilijie = "ziqiao__skill_em_jin040_1",
  ziqiao__tianxia_fenshilu = "ziqiao__tianxia_fenshilu",
  ziqiao__mojun_xijieling = "ziqiao__skill_em_qun006_1",
  [Wei.BANNER] = Wei.BANNER,
  [Wu.FLAG] = Wu.FLAG,
  [Qun.BANNER_SKILL] = Qun.BANNER_SKILL,
  [M.shuFlag] = "ziqiao__skill_em_shu001_1",
  ziqiao__skill_em_jin001_banner = "ziqiao__skill_em_jin001_banner",
}

function M.refresh(holder, flag)
  -- 天下纷势录用可打开技能列表的头像标记展示。
  if flag == "ziqiao__tianxia_fenshilu" then return end
  local mark = "@!!" .. flag
  local shown = holder:isAlive() and holder:hasShownSkill(M.flags[flag], true)
  -- The native picture mark renders its text overlay even without a mark asset.
  local value = shown and "旗" or 0
  if holder:getMark(mark) ~= value then holder.room:setPlayerMark(holder, mark, value) end
end

return M
