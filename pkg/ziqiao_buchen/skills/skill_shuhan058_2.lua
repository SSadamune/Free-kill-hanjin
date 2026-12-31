local skill = fk.CreateSkill { name = "ziqiao__skill_shuhan058_2" }
skill.ziqiaoImplemented = true
local pile = "ziqiao_zilei_assets"
skill:addEffect("active", {
  prompt = "#ziqiao_yixie-activate",
  card_num = 1,
  target_num = 1,
  expand_pile = pile,
  max_phase_use_time = 1,
  card_filter = function(self, p, id, selected) return #selected == 0 and table.contains(p:getPile(pile), id) end,
  target_filter = function(self, p, to, selected) return #selected == 0 and to ~= p end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    room:moveCardTo(effect.cards, Card.PlayerHand, to, fk.ReasonGive, skill.name, nil, true, p)
    if p.dead or to.dead or #to:getCardIds("e") == 0 then return end
    local id = room:askToChooseCard(p, {
      target = to, flag = "e", skill_name = skill.name,
      prompt = "#ziqiao_yixie-gain::" .. to.id .. ":" .. skill.name,
    })
    room:obtainCard(p, id, true, fk.ReasonPrey, p, skill.name)
  end,
})

return skill
