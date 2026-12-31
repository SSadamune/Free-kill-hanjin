local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.recommendations"
local skill = fk.CreateSkill { name = "ziqiao__skill_wei041_2" }
skill.ziqiaoImplemented = true

local function count(p)
  local n, suits, distinct = 0, {}, true
  M.events(p.room, GameEvent.MoveCards, Player.HistoryPhase, function(moves, event)
    if event.interrupted then return end
    for _, m in ipairs(moves) do
      if m.proposer == p and m.moveReason == fk.ReasonDiscard then
        for _, info in ipairs(m.moveInfo) do
          local suit = (info.beforeCard or Fk:getCardById(info.cardId)).suit
          if suits[suit] or suit == Card.NoSuit then
            distinct = false
          end
          suits[suit] = true
          n = n + 1
        end
      end
    end
  end)
  return distinct and n or 0
end
local function targets(p)
  local n = count(p)
  return table.filter(p.room:getPresentPlayers(), function(to)
    return n > 0 and to.hp == n
  end)
end
skill:addEffect(fk.EventPhaseEnd, {
  can_trigger = function(self, event, target, p)
    return p == target and p:hasSkill(skill.name) and p.phase == Player.Discard and #targets(p) > 0
  end,
  on_cost = function(self, event, target, p)
    local to = M.choose(p, targets(p), skill.name, "#ziqiao_shezhao-target")
    if to then
      event:setCostData(self, { tos = { to } })
      return true
    end
  end,
  on_use = function(self, event, target, p)
    local room, to = p.room, event:getCostData(self).tos[1]
    local pile = p:getTableMark(J.mark)
    local choices = table.filter(pile, function(name)
      return table.contains(J.kingdoms(room, name, to), to.kingdom)
    end)
    if
      not Exchange.isLordPosition(to, false)
      and #choices > 0
      and M.invoke(to, skill.name, "#ziqiao_shezhao-change:::" .. table.concat(choices, "+"))
    then
      local name = Change.chooseGeneral(room, to, false, choices, { skill_name = skill.name })
      if name and table.contains(choices, name) then
        room:removeTableMark(p, J.mark, name)
        if Change.changeTo(room, to, false, name, { skill_name = skill.name, from_pile = false }) then return end
        room:addTableMarkIfNeed(p, J.mark, name)
      end
    end
    room:loseHp(to, 1, skill.name)
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_shezhao-change"] = "摄诏：是否将主将变更为一张同势力的“荐”？",
}

return skill
