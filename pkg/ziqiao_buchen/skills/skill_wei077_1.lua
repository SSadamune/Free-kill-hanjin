local skill = fk.CreateSkill { name = "ziqiao__skill_wei077_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local mark = "ziqiao_dujin-phase"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, player, data)
    return data.phase == Player.Discard and player:hasSkill(skill.name) and B.same(target, player)
      and #player.room.logic:getActualDamageEvents(1, function(e) return e.data.from == target end, Player.HistoryTurn) == 0
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    room:addPlayerMark(target, mark, 1)
    target:drawCards(2, skill.name)
    if target.dead or player.dead then return end
    local card = Fk:cloneCard("ziqiao__slash")
    if target:prohibitUse(card) then return end
    local others = table.filter(room:getPresentPlayers(), function(p)
      return p ~= target and target:inMyAttackRange(p) and not target:isProhibited(p, card)
    end)
    local to = B.choose(player, others, skill.name, "#ziqiao_dujin-slash", true)
    if to then room:useVirtualCard(card.name, nil, target, to, skill.name, true) end
  end,
})
skill:addEffect(fk.EventPhaseEnd, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and data.phase == Player.Discard and player:getMark(mark) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    local lost = 0
    player.room.logic:getEventsOfScope(GameEvent.MoveCards, math.huge, function(e)
      for _, move in ipairs(e.data) do
        if move.from == player and move.moveReason == fk.ReasonDiscard then
          for _, info in ipairs(move.moveInfo) do
            local card = info.beforeCard or Fk:getCardById(info.cardId)
            if card.trueName == "slash" then lost = lost + 1 end
          end
        end
      end
      return false
    end, Player.HistoryPhase)
    local times = player:getMark(mark)
    player.room:setPlayerMark(player, mark, 0)
    for _ = 1, times do
      if lost > 0 and not player.dead then player.room:loseHp(player, lost, skill.name) end
    end
  end,
})
Fk:loadTranslationTable { ["#ziqiao_dujin-slash"] = "黩进：选择其攻击范围内的另一名角色，令其视为对所选角色使用【杀】" }

return skill
