local skill = fk.CreateSkill { name = "ziqiao__skill_wu018_2" }

skill:addEffect(fk.AfterCardsMove, {
  can_trigger = function(self, event, target, p, moves)
    if p.phase == Player.NotActive or not p:hasSkill(skill.name) or p:isKongcheng() then return false end
    local count = 0
    for _, move in ipairs(moves) do
      if move.to == p and move.toArea == Card.PlayerHand then
        for _, info in ipairs(move.moveInfo) do
          if move.from ~= p or info.fromArea ~= Card.PlayerHand then count = count + 1 end
        end
      end
    end
    return count >= 2
  end,
  on_cost = function(self, event, target, p)
    local ids = p.room:askToCards(p, { min_num = 1, max_num = 1, include_equip = false, cancelable = true,
      skill_name = skill.name, prompt = "#ziqiao-dunmu" })
    if #ids == 0 then return false end
    event:setCostData(self, { cards = ids })
    return true
  end,
  on_use = function(self, event, target, p)
    local ids = event:getCostData(self).cards
    p.room:showCards(ids, p)
    p.room:setCardMark(Fk:getCardById(ids[1]), "@@alliance-turn", 1)
  end,
})

Fk:loadTranslationTable {
  ["@@alliance-turn"] = "合纵（本回合）",
}

return skill
