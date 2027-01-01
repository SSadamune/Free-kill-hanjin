local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_shuwei052_2" }
skill.ziqiaoImplemented = true

local function ready(p)
  local n = #p:getPile("ziqiao_buchen_shu")
  return n > 0 and n >= p.hp
end
skill:addEffect("viewas", {
  prompt = "#ziqiao_zhongqin-activate",
  pattern = "nullification",
  card_filter = Util.FalseFunc,
  view_as = function(self, p, ids)
    if ready(p) and #ids == 0 then
      return M.card("guozhan__nullification", skill.name, p:getPile("ziqiao_buchen_shu"))
    end
  end,
  enabled_at_play = Util.FalseFunc,
  enabled_at_response = function(self, p, response)
    return not response and ready(p)
  end,
})

return skill
