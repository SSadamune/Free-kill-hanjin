local H = require "packages.hegemony.util"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local skill = fk.CreateSkill { name = "ziqiao__skill_han045_1" }

skill:addEffect(fk.EventPhaseEnd, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or data.phase ~= Player.Play or not player:hasSkill(skill.name) then return false end
    local last = player.room.logic:getEventsByRule(GameEvent.UseCard, 1, function(e)
      return e.data.from == player
    end, nil, Player.HistoryPhase)[1]
    local targets = last and last.data.ziqiao_kentun_targets
    return targets and #targets > 0 and table.every(targets, function(to)
      return H.compareKingdomWith(player, to)
    end)
  end,
  on_use = function(self, event, target, player, data)
    player:drawCards(2, skill.name)
  end,
})

-- 后续取消目标会改写 use.tos，保留每个确实经过指定时机的目标。
skill:addEffect(fk.TargetSpecifying, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and player.phase == Player.Play and Modes.inRoom(player.room)
  end,
  on_refresh = function(self, event, target, player, data)
    local use = data.use
    use.ziqiao_kentun_targets = use.ziqiao_kentun_targets or {}
    table.insertIfNeed(use.ziqiao_kentun_targets, data.to)
  end,
})

Fk:loadTranslationTable {
  [skill.name] = "垦屯",
  [":" .. skill.name] = "出牌阶段结束时，若你此阶段使用的最后一张牌仅指定与你势力相同的角色为目标，你可以摸两张牌。",
}
return skill
