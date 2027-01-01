local skill = fk.CreateSkill { name = "ziqiao__skill_wushu050_1" }
skill.ziqiaoImplemented = true
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local L = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.lower.util"
local function suit(room, target)
  local count, common = 0, nil
  room.logic:getEventsOfScope(GameEvent.UseCard, math.huge, function(e)
    if e.data.from == target then
      local s = e.data.card.suit
      if common == nil then common = s elseif common ~= s then common = false end
      count = count + 1
    end
    return false
  end, Player.HistoryPhase)
  return count > 1 and common
end
skill:addEffect(fk.EventPhaseEnd, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name) and target.phase == Player.Play and p:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
      and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0 and suit(p.room, target)
  end,
  on_cost = function(self, event, target, p) return L.costDiscard(self, event, p, "#ziqiao_guanwei-cost::" .. target.id) end,
  on_use = function(self, event, target, p)
    local room, ids = p.room, event:getCostData(self).cards
    local both = Fk:getCardById(ids[1]).suit == suit(room, target)
    local count = Discard.discardAndCount(p, ids, skill.name)
    if target.dead then return end
    if both and count > 0 then
      target:gainAnExtraPhase(Player.Draw, skill.name, false)
      if not target.dead then target:gainAnExtraPhase(Player.Play, skill.name, false) end
    else
      local choice = room:askToChoice(p, {choices = {"phase_draw","phase_play"}, skill_name = skill.name, prompt = "#ziqiao_guanwei-phase::" .. target.id})
      target:gainAnExtraPhase(choice == "phase_draw" and Player.Draw or Player.Play, skill.name, false)
    end
  end,
})

return skill
