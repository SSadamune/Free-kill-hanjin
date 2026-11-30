local skill = fk.CreateSkill { name = "qiao__skill_shujin096_1", tags = {Skill.Compulsory} }
skill.qiaoImplemented = true
skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p) return target == p and p:hasSkill(skill.name) and (p.chained or not p.faceup) end,
  on_use = function(self, event, target, p, data)
    local cards = {}
    if not p:isNude() then cards = p.room:askToDiscard(p, {min_num = 1, max_num = #p:getCardIds("he"), include_equip = true, cancelable = false, skill_name = skill.name}) end
    if #cards > 0 then data:changeDamage(-math.min(data.damage, #cards)) end
    if not p.dead and (p:isKongcheng() or p.hp == 1) then
      if p.chained then p:setChainState(false) end
      if not p.faceup then p:turnOver() end
    end
  end,
})

return skill
