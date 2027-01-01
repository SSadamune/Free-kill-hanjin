local skill = fk.CreateSkill { name = "ziqiao__skill_jinwu055_1" }
skill.ziqiaoImplemented = true
skill:addEffect("active", {
  prompt = "#ziqiao_luyi-activate",
  card_num = 1, target_num = 2, max_phase_use_time = 1,
  can_use = function(self, p) return p:usedSkillTimes(skill.name, Player.HistoryPhase) == 0 and not p:isKongcheng() end,
  card_filter = function(self, p, id, selected) return #selected == 0 and table.contains(p:getCardIds("h"), id) and Fk:getCardById(id).type ~= Card.TypeBasic end,
  target_filter = function(self, p, to, selected)
    if to:isKongcheng() or (to == p and p:getHandcardNum() == 1) then return false end
    if #selected == 0 then return true end
    return #selected == 1 and selected[1]:canPindian(to)
  end,
  on_use = function(self, room, effect)
    local p, id = effect.from, effect.cards[1]
    local a, b = effect.tos[1], effect.tos[2]
    p:showCards({id})
    if a.dead or b.dead or not a:canPindian(b) then return end
    local initial
    if a == p or b == p then
      if b == p then a, b = b, a end
      local ids = table.filter(p:getCardIds("h"), function(i) return i ~= id end)
      if #ids == 0 then return end
      local cards = room:askToCards(p, {
        min_num = 1, max_num = 1, pattern = tostring(Exppattern{id = ids}), cancelable = false, skill_name = skill.name,
        prompt = "#ziqiao_luyi-pindian",
      })
      initial = Fk:getCardById(cards[1])
    end
    local duel = a:pindian({b}, skill.name, initial)
    local winner = duel.results[b] and duel.results[b].winner
    if winner and not winner.dead and table.contains(p:getCardIds("h"), id) then room:obtainCard(winner, id, true, fk.ReasonPrey, winner, skill.name) end
  end,
})

return skill
