local skill = fk.CreateSkill { name = "ziqiao__skill_qunhan030_2" }
skill.ziqiaoImplemented = true
local mark = "ziqiao_pianan_colors-turn"
local function converted(id)
  local c = Fk:cloneCard("ziqiao__jink")
  c:addSubcard(id)
  c.skillName = skill.name
  return c
end
for _, timing in ipairs({fk.AskForCardUse, fk.AskForCardResponse}) do
  skill:addEffect(timing, {
    can_trigger = function(self, event, target, p, data)
      return p == target and p:hasSkill(skill.name) and data.eventData and data.eventData.card and data.pattern
        and Exppattern:Parse(data.pattern):match(Fk:cloneCard("ziqiao__jink")) and not p:isNude()
    end,
    on_cost = function(self, event, target, p, data)
      local ids = table.filter(p:getCardIds("he"), function(id)
        local card = converted(id)
        if card.color == data.eventData.card.color or not Exppattern:Parse(data.pattern):match(card) then return false end
        return timing == fk.AskForCardUse and not p:prohibitUse(card) or timing == fk.AskForCardResponse and not p:prohibitResponse(card)
      end)
      if #ids == 0 then return false end
      local cards = p.room:askToCards(p, {
        min_num = 1, max_num = 1, include_equip = true, pattern = tostring(Exppattern{id = ids}), skill_name = skill.name, cancelable = true,
        prompt = "#ziqiao_pianan-jink",
      })
      if cards[1] then event:setCostData(self, {cards = cards}) return true end
    end,
    on_use = function(self, event, target, p, data)
      data.result = {from = p, card = converted(event:getCostData(self).cards[1]), tos = {}, responseToEvent = data.eventData}
    end,
  })
end
for _, timing in ipairs({fk.CardUseFinished, fk.CardRespondFinished}) do
  skill:addEffect(timing, {
    is_delay_effect = true,
    can_trigger = function(self, event, target, p, data)
      return target == p and data.responseToEvent and table.contains(data.card.skillNames, skill.name)
    end,
    on_cost = Util.TrueFunc,
    on_use = function(self, event, target, p, data)
      p.room:addTableMarkIfNeed(p, mark, data.card.color)
      local from = data.responseToEvent.from
      if from then p.room:addTableMarkIfNeed(from, mark, data.card.color) end
    end,
  })
end
local function blocked(self, p, card) return table.contains(p:getTableMark(mark), card.color) end
skill:addEffect("prohibit", {prohibit_use = blocked, prohibit_response = blocked})

return skill
