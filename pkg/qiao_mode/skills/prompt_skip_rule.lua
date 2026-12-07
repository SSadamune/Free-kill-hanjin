-- 通用「跳过询问」私密标记的静默生命周期清理。
-- 仅通过 PrivateMarks 向操作者本人清零，不向其他玩家广播。
local PromptSkip = require "packages.qiao.pkg.qiao_mode.rules.prompt_skip"

local skill = fk.CreateSkill {
  name = "#qiao_prompt_skip_rule",
}

skill:addEffect(fk.EventPhaseEnd, {
  can_refresh = function(self, event, target, player, data)
    return target ~= nil and PromptSkip.hasStoredForScope(target, "phase", data and data.phase)
  end,
  on_refresh = function(self, event, target, player, data)
    PromptSkip.clearForScope(player.room, target, "phase", data and data.phase)
  end,
})

skill:addEffect(fk.TurnEnd, {
  can_refresh = function(self, event, target, player, data)
    return target ~= nil and PromptSkip.hasStoredForScope(target, "turn")
  end,
  on_refresh = function(self, event, target, player, data)
    PromptSkip.clearForScope(player.room, target, "turn")
  end,
})

skill:addEffect(fk.Death, {
  can_refresh = function(self, event, target, player, data)
    return target ~= nil and PromptSkip.hasAnyStored(target)
  end,
  on_refresh = function(self, event, target, player, data)
    PromptSkip.clearForScope(player.room, target, "all")
  end,
})

skill:addEffect(fk.GeneralHidden, {
  can_refresh = function(self, event, target, player, data)
    return target ~= nil and PromptSkip.hasAnyStored(target)
  end,
  on_refresh = function(self, event, target, player, data)
    PromptSkip.clearLostSkills(player.room, target, true)
  end,
})

skill:addEffect(fk.EventLoseSkill, {
  can_refresh = function(self, event, target, player, data)
    return target ~= nil and PromptSkip.hasAnyStored(target)
  end,
  on_refresh = function(self, event, target, player, data)
    PromptSkip.clearLostSkills(player.room, target, false)
  end,
})

return skill
