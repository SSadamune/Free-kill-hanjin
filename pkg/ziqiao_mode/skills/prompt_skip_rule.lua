-- 通用「跳过询问」私密标记的静默生命周期清理。
-- 仅通过 PrivateMarks 向操作者本人清零，不向其他玩家广播。
local PromptSkip = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prompt_skip"

local skill = fk.CreateSkill {
  name = "#ziqiao_prompt_skip_rule",
}

skill:addEffect(fk.EventPhaseEnd, {
  late_refresh = true,
  can_refresh = function(self, event, target, player, data)
    return player ~= nil and PromptSkip.hasAnyStoredForScope(player.room, "phase", data and data.phase, target)
  end,
  on_refresh = function(self, event, target, player, data)
    PromptSkip.clearAllForScope(player.room, "phase", data and data.phase, target)
  end,
})

skill:addEffect(fk.TurnEnd, {
  late_refresh = true,
  can_refresh = function(self, event, target, player, data)
    return player ~= nil and PromptSkip.hasAnyStoredForScope(player.room, "turn")
  end,
  on_refresh = function(self, event, target, player, data)
    PromptSkip.clearAllForScope(player.room, "turn")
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
