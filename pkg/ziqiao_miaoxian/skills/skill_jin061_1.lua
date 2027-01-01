local skill = fk.CreateSkill { name = "ziqiao__skill_jin061_1", tags = { Skill.Compulsory } }

skill:addEffect("maxcards", {
  correct_func = function(self, player)
    if not player:hasSkill(skill.name) then return 0 end
    local n = 0
    for _, id in ipairs(Fk:currentRoom().discard_pile) do
      if Fk:getCardById(id, true):getMark("ziqiao_shangqing-turn") > 0 then n = n + 1 end
    end
    return n
  end,
})

skill:addEffect(fk.EventPhaseEnd, {
  anim_type = "support",
  can_trigger = function(self, event, target, player)
    return target == player and player.phase == Player.Discard and player:hasSkill(skill.name)
      and player:getMark("ziqiao_shangqing-phase") > 0
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    local to = room:askToChoosePlayers(player, {
      targets = room:getPresentPlayers(), min_num = 1, max_num = 1,
      skill_name = skill.name, prompt = "#ziqiao-shangqing", cancelable = false,
    })[1]
    if to then to:drawCards(1, skill.name) end
  end,
})

Fk:loadTranslationTable { ["#ziqiao-shangqing"] = "上清：选择一名角色摸一张牌" }
return skill
