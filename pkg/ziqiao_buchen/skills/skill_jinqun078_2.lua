local skill = fk.CreateSkill { name = "ziqiao__skill_jinqun078_2", tags = { Skill.Limited } }
skill.ziqiaoImplemented = true
skill:addEffect("active", {
  prompt = "#ziqiao_youhua-activate",
  card_num = 4,
  target_num = 1,
  can_use = function(self, p) return p:usedSkillTimes(skill.name, Player.HistoryGame) == 0 end,
  card_filter = function(self, p, id, selected)
    local suit = Fk:getCardById(id).suit
    return #selected < 4
      and suit ~= Card.NoSuit
      and table.contains(p:getCardIds("he"), id)
      and not p:prohibitDiscard(id)
      and not table.find(selected, function(other) return Fk:getCardById(other).suit == suit end)
  end,
  target_filter = function(self, p, to, selected) return #selected == 0 and to:isWounded() end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    room:throwCard(effect.cards, skill.name, p, p)
    if not to.dead and to:isWounded() then
      room:recover { who = to, num = to.maxHp - to.hp, recoverBy = p, skillName = skill.name }
    end
  end,
})

return skill
