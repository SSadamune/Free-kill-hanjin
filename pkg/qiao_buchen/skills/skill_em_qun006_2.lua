local skill = fk.CreateSkill { name = "qiao__skill_em_qun006_2", tags = { Skill.Limited } }
skill.qiaoImplemented = true
local active, count = "qiao_luanchang_active", "qiao_luanchang_count-turn"
local function restricted(room)
  return table.find(room.players, function(p) return p:getMark(active) > 0 end)
end
local function peachWine(card) return card and (card.trueName == "peach" or card.trueName == "analeptic") end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target == p
      and p.phase == Player.Start
      and p:hasSkill(skill.name)
      and p:usedSkillTimes(skill.name, Player.HistoryGame) == 0
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    room:setPlayerMark(p, active, 1)
    local name = "qiao__xuehai_mowangzun"
    local function find(ids)
      return table.find(ids, function(id) return Fk:getCardById(id, true).name == name end)
    end
    local id = find(room.discard_pile)
    if not id then
      for _, other in ipairs(room:getPresentPlayers()) do
        id = find(other:getCardIds("ej"))
        if id then break end
      end
    end
    if id and not table.contains(p:getCardIds("e"), id) and p:canMoveCardIntoEquip(id, true) then
      room:moveCardIntoEquip(p, id, skill.name, true, p)
    end
  end,
})
skill:addEffect(fk.TurnStart, {
  global = true,
  can_refresh = function(self, event, target, p) return p == target and p:getMark(active) > 0 end,
  on_refresh = function(self, event, target, p)
    p.room:setPlayerMark(p, active, 0)
  end,
})
skill:addEffect(fk.CardUsing, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return p == target and peachWine(data.card) and p.room.current
  end,
  on_refresh = function(self, event, target, p)
    local room = p.room
    -- 本回合已用的桃/酒总数；状态面板按 3 - count 显示剩余次数。
    room:addPlayerMark(room.current, count, 1)
  end,
})
skill:addEffect("prohibit", {
  prohibit_use = function(self, p, card)
    local room = Fk:currentRoom()
    return peachWine(card) and room.current and room.current:getMark(count) >= 3 and restricted(room) ~= nil
  end,
})
skill:addEffect("targetmod", {
  bypass_times = function(self, p, cardSkill, scope, card)
    return card
      and card.trueName == "analeptic"
      and scope == Player.HistoryTurn
      and restricted(Fk:currentRoom()) ~= nil
  end,
})

return skill
