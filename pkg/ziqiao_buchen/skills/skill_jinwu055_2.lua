local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"
local skill = fk.CreateSkill { name = "ziqiao__skill_jinwu055_2" }
skill.ziqiaoImplemented = true
local names = {jink = "ziqiao__nullification", nullification = "ziqiao__jink"}
skill:addEffect("viewas", {
  card_num = 1,
  prompt = "#ziqiao_pofu-activate",
  pattern = "jink,nullification", include_equip = true, handly_pile = true,
  card_filter = function(self, p, id, selected)
    local name = names[Fk:getCardById(id).trueName]
    return #selected == 0 and name and Fk.currentResponsePattern and Exppattern:Parse(Fk.currentResponsePattern):match(Fk:cloneCard(name))
  end,
  view_as = function(self, p, cards)
    if #cards ~= 1 then return end
    local name = names[Fk:getCardById(cards[1]).trueName]
    if not name then return end
    local card = Fk:cloneCard(name)
    card:addSubcard(cards[1])
    card.skillName = skill.name
    return card
  end,
  enabled_at_play = Util.FalseFunc, enabled_at_response = function(self, p, response) return not response end,
})
local function followupChoices(room, card)
  local choices = {}
  if MarkCards.canObtain(room, card) then table.insert(choices, "prey") end
  if room.current and not room.current.dead then table.insert(choices, "damage1") end
  return choices
end

skill:addEffect(fk.CardUseFinished, {
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    local against = data.responseToEvent
    return target == p and table.contains(data.card.skillNames, skill.name) and against and against.card
      and against.tos and #against.tos == 1 and against.tos[1] == p
      and #followupChoices(p.room, against.card) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    local room, current = p.room, p.room.current
    local card = data.responseToEvent.card
    local choices = followupChoices(room, card)
    if #choices == 0 then return end
    local choice = #choices == 1 and choices[1] or room:askToChoice(p, {choices = choices, skill_name = skill.name, prompt = "#ziqiao_pofu-choice::" .. current.id})
    if choice == "prey" then MarkCards.obtain(room, p, card, { reason = fk.ReasonPrey, proposer = p, skillName = skill.name })
    else room:damage {from = p, to = current, damage = 1, skillName = skill.name} end
  end,
})

return skill
