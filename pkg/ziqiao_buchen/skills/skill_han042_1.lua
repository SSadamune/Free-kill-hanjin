local skill = fk.CreateSkill { name = "ziqiao__skill_han042_1" }
skill.ziqiaoImplemented = true
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p, data)
    return p == target
      and p:hasSkill(skill.name)
      and data.card
      and data.card.trueName == "slash"
      and data.from
      and not data.from.dead
      and not p:isKongcheng()
  end,
  on_use = function(self, event, target, p, data)
    local room = p.room
    local id = room:askToChooseCard(data.from, {
      target = p, flag = "h", skill_name = skill.name,
      prompt = "#ziqiao_rangjie-reveal::" .. p.id .. ":" .. skill.name,
    })
    p:showCards(id)
    if p.dead then return end
    if Fk:getCardById(id).suit == Card.Heart then
      Change.changeDeputy(room, p, { skill_name = skill.name })
    elseif not p:isKongcheng() then
      local top = room:askToCards(p, {
        min_num = 1, max_num = 1, cancelable = false, skill_name = skill.name,
        prompt = "#ziqiao_rangjie-top",
      })
      room:moveCardTo(top, Card.DrawPile, nil, fk.ReasonPut, skill.name, nil, false, p)
      if not p.dead and p:isWounded() then
        room:recover { who = p, num = 1, recoverBy = p, skillName = skill.name }
      end
    end
  end,
})

return skill
