local skill = fk.CreateSkill { name = "ziqiao__skill_jin039_2", tags = { Skill.Limited } }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local function canUseArchery(target)
  local card = Fk:cloneCard("ziqiao__archery_attack")
  card.skillName = skill.name
  card:addSubcards(target:getCardIds("h"))
  return #card:getAvailableTargets(target, {bypass_times = true, extraUse = true, skillName = skill.name}) > 0
end

skill:addEffect(fk.TurnEnd, {
  can_trigger = function(self, event, target, player)
    return target and not target.dead and not target:isRemoved() and not target:isKongcheng() and player:hasSkill(skill.name)
      and player:usedSkillTimes(skill.name, Player.HistoryGame) == 0
      and #player.room.logic:getActualDamageEvents(1, function(e)
        return not e.data.to.dead and B.same(player, e.data.to)
      end, Player.HistoryTurn) > 0
      and canUseArchery(target)
  end,
  on_use = function(self, event, target, player)
    player.room:askToUseVirtualCard(target, {name = "ziqiao__archery_attack", subcards = target:getCardIds("h"),
      prompt = "#ziqiao_tanpi-use", skill_name = skill.name, cancelable = false})
  end,
})
skill:addEffect(fk.Death, {
  can_refresh = function(self, event, target, player)
    return target ~= player and B.same(player, target) and player:usedSkillTimes(skill.name, Player.HistoryGame) > 0
  end,
  on_refresh = function(self, event, target, player) player:setSkillUseHistory(skill.name, 0, Player.HistoryGame) end,
})

return skill
