local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_weijin069_1" }
skill.ziqiaoImplemented = true

local function choices()
  return table.filter({ "slash", "jink" }, function(name)
    local pattern = Fk.currentResponsePattern
    return not pattern and name == "slash" or pattern and Fk:cloneCard("ziqiao__" .. name):matchVSPattern(pattern)
  end)
end
local function ready(p)
  return not p:isKongcheng() and p:getMark(skill.name .. "-round") == 0
end
skill:addEffect("viewas", {
  prompt = "#ziqiao_weijing-activate",
  pattern = "slash,jink",
  interaction = function(self, p)
    local list = choices()
    if #list > 0 then
      return UI.ComboBox { choices = list, default = list[1] }
    end
  end,
  card_filter = Util.FalseFunc,
  view_as = function(self, p, ids)
    local name = self.interaction and self.interaction.data
    -- 求闪/求杀回复在服务端重建时，请求 pattern 已清除；此时交互框带回的
    -- “闪”不能再用已清除 pattern 重新过滤成“杀”，否则响应会落空且不记轮次。
    if Fk.currentResponsePattern then
      local valid = choices()
      if name == nil or not table.contains(valid, name) then name = valid[1] end
    elseif name == nil then
      name = "slash"
    end
    if #ids == 0 and ready(p) and (name == "slash" or name == "jink") then
      return M.card(name, skill.name)
    end
  end,
  before_use = function(self, p, use)
    if not ready(p) then
      return skill.name
    end
    p.room:setPlayerMark(p, skill.name .. "-round", 1)
  end,
  enabled_at_play = function(self, p)
    return ready(p)
  end,
  enabled_at_response = function(self, p, response)
    return not response and ready(p) and #choices() > 0
  end,
})

return skill
