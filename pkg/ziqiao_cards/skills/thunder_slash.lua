local slashSkill = Fk.skills.slash_skill
local skill = fk.CreateSkill { name = "ziqiao__thunder_slash_skill" }

skill:addEffect("cardskill", {
  prompt = function(self, player, selected_cards)
    local card = Fk:cloneCard("ziqiao__thunder__slash")
    card:addSubcards(selected_cards)
    local max_num = self:getMaxTargetNum(player, card)
    if max_num > 1 then
      local num = #table.filter(Fk:currentRoom():getPresentPlayers(), function(p)
        return p ~= player and not player:isProhibited(p, card)
      end)
      max_num = math.min(num, max_num)
    end
    return max_num > 1 and "#ziqiao__thunder_slash_skill_multi:::" .. max_num
      or "#ziqiao__thunder_slash_skill"
  end,
  max_phase_use_time = 1,
  target_num = 1,
  can_use = slashSkill.canUse,
  mod_target_filter = slashSkill.modTargetFilter,
  target_filter = slashSkill.targetFilter,
  on_effect = function(self, room, effect)
    if not effect.to.dead then
      room:damage({
        from = effect.from,
        to = effect.to,
        card = effect.card,
        damage = 1,
        damageType = fk.ThunderDamage,
        skillName = skill.name,
      })
    end
  end,
})

skill:addAI(Fk.Ltk.AI.newCardSkillStrategy {
  keep_value = 3.66,
  use_value = 4.55,
  use_priority = 2.5,
  on_effect = function(self, logic, effect)
    logic:damage({
      from = effect.from,
      to = effect.to,
      card = effect.card,
      damage = 1,
      damageType = fk.ThunderDamage,
      skillName = skill.name,
    })
  end,
})

return skill
