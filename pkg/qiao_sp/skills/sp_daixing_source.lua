-- 崔琰〖代行〗动态授予〖奸雄〗使用的独立技能来源标记。
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = SP.DAIXING_SOURCE,
}

Fk:loadTranslationTable {
  [SP.DAIXING_SOURCE] = "代行",
}

return skill
