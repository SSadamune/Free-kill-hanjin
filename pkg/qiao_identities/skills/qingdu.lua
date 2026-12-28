local skill = fk.CreateSkill { name = "qiao__qingdu" }

local function targets(p)
  local card = Fk:cloneCard("qiao__fire__slash")
  card.skillName = skill.name
  return table.filter(p.room:getOtherPlayers(p), function(to)
    return p:inMyAttackRange(to) and p:canUseTo(card, to, {bypass_times = true, bypass_distances = true})
  end)
end

skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p, data)
    return target and p:hasSkill(skill.name) and not p:inMyAttackRange(target)
      and p:usedSkillTimes(skill.name, Player.HistoryRound) == 0 and #targets(p) > 0
  end,
  on_cost = function(self, event, target, p)
    local list = targets(p)
    local chosen = p.room:askToChoosePlayers(p, {targets = list, min_num = 1, max_num = #list,
      skill_name = skill.name, cancelable = true, prompt = "#qiao__qingdu-target"})
    if #chosen == 0 then return false end
    event:setCostData(self, {tos = chosen})
    return true
  end,
  on_use = function(self, event, target, p)
    local card = Fk:cloneCard("qiao__fire__slash")
    card.skillName = skill.name
    p.room:useCard {from = p, tos = event:getCostData(self).tos, card = card, extraUse = true}
  end,
})

-- The wounded player decides separately for each damage incident, including a
-- chain transfer caused by this Slash. This continuation survives skill loss.
skill:addEffect(fk.Damaged, {
  is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, p, data)
    return data.from == p and not p.dead and target and not target.dead and data.card
      and table.contains(data.card.skillNames, skill.name)
  end,
  on_cost = function(self, event, target, p)
    return p.room:askToSkillInvoke(target, {skill_name = skill.name, prompt = "#qiao__qingdu-benefit::" .. p.id})
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    local actors = {target, p}
    room:sortByAction(actors)
    for _, actor in ipairs(actors) do if not actor.dead then actor:drawCards(1, skill.name) end end
    if p.dead or target.dead then return end
    local state = room:askToChoice(target, {choices = {"qiao_face_down", "qiao_face_up"}, skill_name = skill.name})
    if p.faceup ~= (state == "qiao_face_up") then p:turnOver() end
  end,
})
return skill
