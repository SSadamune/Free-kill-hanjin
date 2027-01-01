local skill = fk.CreateSkill { name = "ziqiao__skill_qunwei048_1" }
skill.ziqiaoImplemented = true
skill:addEffect("active", {
  prompt = "#ziqiao_mijiao-activate",
  card_num = 0,
  target_num = 1,
  max_phase_use_time = 1,
  target_filter = function(self, p, to, selected)
    return #selected == 0 and to ~= p and math.abs(p:getHandcardNum() - to:getHandcardNum()) <= 2
  end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    local diff = p:getHandcardNum() - to:getHandcardNum()
    if diff > 0 then
      local ids = to:drawCards(diff, skill.name)
      if
        #ids > 0
        and not to.dead
        and not p.dead
        and room:askToSkillInvoke(p, { skill_name = skill.name, prompt = "#ziqiao_mijiao-damage::" .. to.id })
      then
        room:damage { from = p, to = to, damage = 1, damageType = fk.ThunderDamage, skillName = skill.name }
      end
    elseif diff < 0 then
      local ids =
        room:askToDiscard(to, {
          min_num = -diff, max_num = -diff, discard_mode = "effect", cancelable = false, skill_name = skill.name,
          prompt = "#ziqiao_mijiao-discard::" .. p.id .. ":" .. (-diff),
        })
      if
        #ids > 0
        and not to.dead
        and not p.dead
        and to:isWounded()
        and room:askToSkillInvoke(p, { skill_name = skill.name, prompt = "#ziqiao_mijiao-recover::" .. to.id })
      then
        room:recover { who = to, num = 1, recoverBy = p, skillName = skill.name }
      end
    end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_mijiao-damage"] = "米教：是否对 %dest 造成1点雷电伤害？",
  ["#ziqiao_mijiao-recover"] = "米教：是否令 %dest 回复1点体力？",
}

return skill
