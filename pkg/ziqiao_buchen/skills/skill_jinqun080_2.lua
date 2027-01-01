local skill = fk.CreateSkill { name = "ziqiao__skill_jinqun080_2", tags = {Skill.Limited} }
skill.ziqiaoImplemented = true
local key = "ziqiao_huhu_removed"
local function available(room, holder)
  return table.filter(holder:getTableMark(key), function(id) return room:getCardArea(id) == Card.Void end)
end
skill:addEffect(fk.EnterDying, {
  can_trigger = function(self, event, target, p)
    return target == p and p:hasSkill(skill.name) and p:usedSkillTimes(skill.name, Player.HistoryGame) == 0 and not p:isNude()
  end,
  on_use = function(self, event, target, p)
    local room, ids = p.room, p:getCardIds("he")
    room:moveCardTo(ids, Card.Void, nil, fk.ReasonJustMove, skill.name, nil, true)
    room:setPlayerMark(p, key, table.filter(ids, function(id) return room:getCardArea(id) == Card.Void end))
  end,
})
skill:addEffect(fk.AskForCardUse, {
  global = true, is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    return target and target.dying and not data.result and #available(p.room, p) > 0 and data.pattern
      and Exppattern:Parse(data.pattern):match(Fk:cloneCard("ziqiao__analeptic"))
  end,
  on_cost = function(self, event, target, p)
    local ids = available(p.room, p)
    local cards = p.room:askToCards(target, {
      min_num = 1, max_num = 1, expand_pile = ids, pattern = tostring(Exppattern{id = ids}), cancelable = true, skill_name = skill.name,
      prompt = "#ziqiao_huhu-wine",
    })
    if cards[1] then event:setCostData(self, {cards = cards}) return true end
  end,
  on_use = function(self, event, target, p, data)
    local c = Fk:cloneCard("ziqiao__analeptic")
    c.skillName = skill.name
    c:addSubcard(event:getCostData(self).cards[1])
    if not target:prohibitUse(c) and not target:isProhibited(target, c) then data.result = {from = target, tos = {target}, card = c} end
  end,
})
skill:addEffect(fk.TurnEnd, {
  global = true, late_refresh = true, priority = -2,
  can_refresh = function(self, event, target, p) return p:getMark(key) ~= 0 end,
  on_refresh = function(self, event, target, p)
    local room = p.room
    local function restore()
      local ids = available(room, p)
      room:setPlayerMark(p, key, 0)
      if #ids == 0 then return end
      if p.dead then room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, skill.name)
      else room:obtainCard(p, ids, false, fk.ReasonJustMove, p, skill.name) end
    end
    local turn = room.logic:getCurrentEvent():findParent(GameEvent.Turn, true)
    if turn then turn:addExitFunc(restore) else restore() end
  end,
})

return skill
