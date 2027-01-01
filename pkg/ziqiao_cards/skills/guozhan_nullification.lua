local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "ziqiao__guozhan__nullification_skill" }

skill:addEffect("cardskill", {
  can_use = Util.FalseFunc,
  on_use = function(self, room, use)
    -- 复用国战的单人／同势力选择、提示及日志。
    Fk.skills["heg__nullification_skill"]:onUse(room, use)
  end,
  on_effect = function(self, room, effect)
    local response = effect.responseToEvent
    if not response then return end
    response.isCancellOut = true
    if not (effect.extra_data or {}).hegN_all or not response.to or not response.use then return end
    local use = response.use
    use.ziqiao_heg_cancel = use.ziqiao_heg_cancel or {}
    for _, to in ipairs(use.tos) do
      if to ~= response.to and H.compareKingdomWith(to, response.to) then
        use.ziqiao_heg_cancel[to.id] = true
      end
    end
  end,
})

-- 在下一目标询问【无懈可击】之前抵消，交给引擎触发 CardEffectCancelledOut。
skill:addEffect(fk.PreCardEffect, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and data.to and data.use and data.use.ziqiao_heg_cancel
      and data.use.ziqiao_heg_cancel[data.to.id]
  end,
  on_refresh = function(self, event, target, player, data)
    data.isCancellOut = true
  end,
})

skill:addAI(Fk.Ltk.AI.newCardSkillStrategy {
  keep_value = 4,
  use_value = 7.8,
})

Fk:loadTranslationTable { [skill.name] = "无懈可击·国" }
return skill
