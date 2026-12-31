local skill = fk.CreateSkill { name = "ziqiao__skill_wuqun070_1" }
skill.ziqiaoImplemented = true
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local L = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.lower.util"
local function overlaps(room, p, data)
  local here = room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
  if not here then return false end
  local previous
  room.logic:getEventsOfScope(GameEvent.UseCard, math.huge, function(e)
    if e.id < here.id and e.data.from == p and e.data.card.type ~= Card.TypeEquip and (not previous or e.id > previous.id) then previous = e end
    return false
  end, Player.HistoryTurn)
  return previous and table.find(previous.data.tos or {}, function(to) return table.contains(data.use.tos, to) end)
end
skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name) and target == p.room.current and data.firstTarget and data.card.type ~= Card.TypeEquip
      and p:usedSkillTimes(skill.name, Player.HistoryTurn) < 3
      and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0
      and overlaps(p.room, target, data)
  end,
  on_cost = function(self, event, target, p) return L.costDiscard(self, event, p, "#ziqiao_shujian-cost::" .. target.id) end,
  on_use = function(self, event, target, p)
    local room = p.room
    room:throwCard(event:getCostData(self).cards, skill.name, p, p)
    if target.dead then return end
    target:drawCards(1, skill.name)
    if p:usedSkillTimes(skill.name, Player.HistoryTurn) ~= 3 or p == target or #target:getCardIds("he") < 3 or p.dead then return end
    local cards = room:askToCards(target, {
      min_num = 3, max_num = 3, include_equip = true, cancelable = true, skill_name = skill.name,
      prompt = "#ziqiao_shujian-give::" .. p.id,
    })
    if #cards == 3 then
      room:moveCardTo(cards, Card.PlayerHand, p, fk.ReasonGive, skill.name, nil, false, target)
      if not p.dead and p:isWounded() then room:recover {who = p, num = 1, recoverBy = target, skillName = skill.name} end
    end
  end,
})

return skill
