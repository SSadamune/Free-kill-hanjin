local Scry = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.scry"
local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.delayed"
local skill = fk.CreateSkill { name = "ziqiao__skill_wei059_2" }

local function trick(id)
  local card = Fk:getCardById(id)
  if card.sub_type == Card.SubtypeDelayedTrick then return card.trueName, true end
  if card.color == Card.Black then return "supply_shortage" end
  if card.color == Card.Red then return "indulgence" end
end

local function candidates(player)
  return table.filter(player:getCardIds("he"), function(id)
    local name = trick(id)
    return name and Delayed.canPlace(player, name)
  end)
end

skill:addEffect(Scry.Before, {
  can_trigger = function(self, event, target, player)
    return target == player and player:hasSkill(skill.name) and #candidates(player) > 0
  end,
  on_cost = function(self, event, target, player)
    local ids = player.room:askToCards(player, {
      min_num = 1, max_num = 1, include_equip = true, cancelable = true, skill_name = skill.name,
      pattern = tostring(Exppattern { id = candidates(player) }), prompt = "#ziqiao-mingjie",
    })
    if #ids ~= 1 then return false end
    event:setCostData(self, { cards = ids })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room, id = player.room, event:getCostData(self).cards[1]
    if not table.contains(candidates(player), id) then return end
    local name, natural = trick(id)
    if natural then
      room:moveCardTo(id, Card.PlayerJudge, player, fk.ReasonPut, skill.name, nil, true, player)
    else
      Delayed.place(room, player, player, id, name, skill.name)
    end
    if room:getCardOwner(id) == player and room:getCardArea(id) == Card.PlayerJudge then
      data.n = data.n + 3
    end
  end,
})

Fk:loadTranslationTable { ["#ziqiao-mingjie"] = "命诫：你可以将一张牌置入判定区，令此次卜算牌数+3" }
return skill
