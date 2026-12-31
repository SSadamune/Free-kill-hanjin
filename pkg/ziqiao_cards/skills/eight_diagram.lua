local skill = fk.CreateSkill {
  name = "ziqiao__eight_diagram_skill",
  attached_equip = "ziqiao__eight_diagram",
}

local function provideJink(self, event, target, player, data)
  local room = player.room
  local judgeData = {
    who = player,
    reason = skill.name,
    pattern = ".|.|red",
  }
  room:judge(judgeData)
  if judgeData:matchPattern() then
    local newCard = Fk:cloneCard("ziqiao__jink")
    newCard.skillName = "ziqiao__eight_diagram_skill"
    local result = { from = player, card = newCard }
    if event:isInstanceOf(fk.AskForCardUse) then result.tos = {} end
    data.result = result
    return true
  end
end

skill:addEffect(fk.AskForCardUse, {
  can_trigger = function(self, event, target, player, data)
    return target == player and (self.ziqiao_borrowed or player:hasSkill(skill.name))
      and Exppattern:Parse(data.pattern):matchExp("jink|0|nosuit|none")
      and not player:prohibitUse(Fk:cloneCard("ziqiao__jink"))
      and (data.extraData == {} or data.extraData.not_passive ~= true)
  end,
  on_use = provideJink,
})

skill:addEffect(fk.AskForCardResponse, {
  can_trigger = function(self, event, target, player, data)
    return target == player and (self.ziqiao_borrowed or player:hasSkill(skill.name))
      and Exppattern:Parse(data.pattern):matchExp("jink|0|nosuit|none")
      and not player:prohibitResponse(Fk:cloneCard("ziqiao__jink"))
  end,
  on_use = provideJink,
})

Fk:loadTranslationTable {
  ["ziqiao__eight_diagram_skill"] = "八卦阵",
}

return skill
