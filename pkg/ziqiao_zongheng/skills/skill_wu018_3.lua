local skill = fk.CreateSkill { name = "ziqiao__skill_wu018_3" }

local red = {
  can_trigger = function(self, event, target, p, data)
    return p == target and p.phase == Player.NotActive and p:hasSkill(skill.name) and data.card.color == Card.Red
  end,
  on_cost = function(self, event, target, p) return p.room:askToSkillInvoke(p, {
    skill_name = skill.name,
    prompt = "#ziqiao_mingzhe-draw",
  }) end,
  on_use = function(self, event, target, p) p:drawCards(1, skill.name) end,
}
skill:addEffect(fk.CardUsing, red)
skill:addEffect(fk.CardResponding, red)
skill:addEffect(fk.AfterCardsMove, {
  can_trigger = function(self, event, target, p, moves)
    if p.phase ~= Player.NotActive or not p:hasSkill(skill.name) then return false end
    return table.find(moves, function(move)
      return move.from == p and table.find(move.moveInfo, function(info)
        return info.fromArea == Card.PlayerEquip and Fk:getCardById(info.cardId, true).color == Card.Red
      end)
    end)
  end,
  on_cost = red.on_cost,
  on_use = red.on_use,
})

return skill
