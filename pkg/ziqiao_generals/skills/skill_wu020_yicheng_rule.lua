-- WU020 徐盛·疑城的回合末独立弃牌记录。
local skill = fk.CreateSkill { name = "ziqiao__wu020_yicheng_rule" }
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local PENDING = "ziqiao_wu020_yicheng_pending"

local payment = {
  min_num = 1, max_num = 1, include_equip = true, discard_mode = "effect",
  skill_name = skill.name, cancelable = false,
  prompt = "#ziqiao__skill_wu020_1-discard",
}

local function turnId(room)
  local current = room.logic:getCurrentEvent()
  local turn = current and current:findParent(GameEvent.Turn, true)
  return turn and turn.id or 0
end

local function pendingFor(player)
  local room = player.room
  local turn = turnId(room)
  return table.filter(room:getTag(PENDING) or {}, function(entry)
    return entry.turn == turn and entry.target == player.id
  end)
end

skill:addEffect(fk.TurnEnd, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, player)
    return player:isAlive() and not player:isRemoved() and #pendingFor(player) > 0
      and Discard.discardableCount(player, payment) > 0
  end,
  trigger_times = function(self, event, target, player)
    return #pendingFor(player) + (event.invoked_times[self.name] or 0)
  end,
  on_trigger = function(self, event, target, player)
    local room = player.room
    local list = room:getTag(PENDING)
    table.removeOne(list, pendingFor(player)[1])
    room:setTag(PENDING, list)
    room:removePlayerMark(player, "ziqiao_yicheng_pending-turn", 1)
    room:askToDiscard(player, table.simpleClone(payment))
  end,
})

skill:addEffect(fk.TurnEnd, {
  global = true,
  late_refresh = true,
  can_refresh = function(self, event, target, player)
    return target == player and #(player.room:getTag(PENDING) or {}) > 0
  end,
  on_refresh = function(self, event, target, player)
    local room = player.room
    local turn = turnId(room)
    room:setTag(PENDING, table.filter(room:getTag(PENDING), function(entry)
      return entry.turn ~= turn
    end))
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__wu020_yicheng_rule"] = "疑城：弃牌",
  ["#ziqiao__skill_wu020_1-discard"] = "疑城：回合结束弃置一张牌",
}

return skill
