local skill = fk.CreateSkill { name = "ziqiao__skill_han086_2" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local function discarded(room, target)
  local ids = {}
  room.logic:getEventsOfScope(GameEvent.MoveCards, math.huge, function(e)
    table.insertTableIfNeed(ids, B.discarded(room, e.data, target))
    return false
  end, Player.HistoryPhase)
  return ids
end
skill:addEffect(fk.EventPhaseEnd, {
  can_trigger = function(self, event, target, p)
    return target.phase == Player.Discard and p:hasSkill(skill.name) and #discarded(p.room, target) > 0
  end,
  on_cost = function(self, event, target, p)
    local ids = discarded(p.room, target)
    local cards = p.room:askToCards(p, {
      min_num = 1, max_num = 1, expand_pile = ids, pattern = tostring(Exppattern{ id = ids }), skill_name = skill.name, cancelable = true,
      prompt = "#ziqiao_xuchuan-card::" .. target.id,
    })
    if cards[1] then event:setCostData(self, {cards = cards}) return true end
  end,
  on_use = function(self, event, target, p)
    local ids = event:getCostData(self).cards
    p.room:askToUseRealCard(target, {
      pattern = ids, expand_pile = ids, skill_name = skill.name, cancelable = true,
      prompt = "#ziqiao_xuchuan-use",
    })
  end,
})

return skill
