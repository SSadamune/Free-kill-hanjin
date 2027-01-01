local StateToggle = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.state_toggle"

local skill = fk.CreateSkill { name = "ziqiao__iron_chain_skill" }

skill:addEffect("cardskill", {
  prompt = "#iron_chain_skill",
  min_target_num = 1,
  max_target_num = 2,
  mod_target_filter = Util.TrueFunc,
  target_filter = Util.CardTargetFilter,
  on_effect = function(self, room, effect)
    StateToggle.chain(effect.to)
  end,
})

skill:addAI(Fk.Ltk.AI.newCardSkillStrategy {
  keep_value = 3.34,
  use_value = 5.4,
  use_priority = 9.1,
  on_effect = function(self, logic, effect)
    logic:setPlayerProperty(effect.to, "chained", not effect.to.chained)
  end,
})

Fk:loadTranslationTable { ["ziqiao__iron_chain_skill"] = "铁索连环" }

return skill
