local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "qiao__skill_weijin069_1" }
skill.qiaoImplemented = true

local function choices()
  return table.filter({ "slash", "jink" }, function(name)
    local pattern = Fk.currentResponsePattern
    return not pattern and name == "slash" or pattern and Fk:cloneCard("qiao__" .. name):matchVSPattern(pattern)
  end)
end
local function ready(p)
  return not p:isKongcheng() and p:getMark(skill.name .. "-round") == 0
end
skill:addEffect("viewas", {
  prompt = "#qiao_weijing-activate",
  pattern = "slash,jink",
  interaction = function(self, p)
    local list = choices()
    if #list > 0 then
      return UI.ComboBox { choices = list, default = list[1] }
    end
  end,
  card_filter = Util.FalseFunc,
  view_as = function(self, p, ids)
    local name = self.interaction.data
    if #ids == 0 and ready(p) and table.contains(choices(), name) then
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
