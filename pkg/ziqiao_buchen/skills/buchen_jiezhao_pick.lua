local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__buchen_jiezhao_pick" }
skill.ziqiaoImplemented = true

skill:addEffect("active", {
  card_num = 0,
  target_num = 1,
  card_filter = Util.FalseFunc,
  interaction = function(self)
    if self.trick_names and #self.trick_names > 0 then
      return UI.ComboBox { choices = self.trick_names, default = self.trick_names[1] }
    end
  end,
  target_filter = function(self, p, to, selected)
    local choices = self.legal_targets or {}
    return #selected == 0 and table.contains(choices[self.interaction.data] or {}, to.id)
  end,
  feasible = function(self, p, targets)
    return #targets == 1 and table.contains((self.legal_targets or {})[self.interaction.data] or {}, targets[1].id)
  end,
})
Fk:loadTranslationTable { [skill.name] = "截诏" }

return skill
