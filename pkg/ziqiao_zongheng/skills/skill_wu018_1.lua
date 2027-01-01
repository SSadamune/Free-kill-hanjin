local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu018_1" }

local function candidates(p)
  return table.filter(table.connect(p:getCardIds("e"), p:getHandlyIds()), function(id)
    return not p:prohibitResponse(Fk:getCardById(id))
  end)
end

skill:addEffect(fk.AskForRetrial, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name) and H.compareKingdomWith(p, data.who) and #candidates(p) > 0
  end,
  on_cost = function(self, event, target, p)
    local ids = p.room:askToCards(p, { min_num = 1, max_num = 1, include_equip = true, cancelable = true,
      pattern = tostring(Exppattern { id = candidates(p) }), expand_pile = p:getHandlyIds(false),
      skill_name = skill.name, prompt = "#ziqiao-honghuan" })
    if #ids == 0 then return false end
    event:setCostData(self, { cards = ids })
    return true
  end,
  on_use = function(self, event, target, p, data)
    local id = event:getCostData(self).cards[1]
    local replacement = Fk:getCardById(id)
    p.room:responseCard { from = p, card = replacement, skipDrop = true }
    if p.room:getCardArea(id) ~= Card.Processing then return end
    p.room:changeJudge { card = replacement,
      player = p, data = data, skillName = skill.name, response = true }
  end,
})

return skill
