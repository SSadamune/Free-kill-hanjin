local skill = fk.CreateSkill { name = "ziqiao__skill_wu045_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true

-- 在埋葬清理武将技能前保存死者的仇海。只有击杀者实际摸奖励牌才调整奖励数。
skill:addEffect(fk.Death, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return target == p and data.killer and p ~= data.killer and p:hasShownSkill(skill.name, false, true)
  end,
  on_refresh = function(self, event, target, p, data) data.ziqiao_chouhai_victim = true end,
})
skill:addEffect(fk.BeforeDrawCard, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    if p ~= target or data.skillName ~= "kill" or data.num <= 0 then return false end
    local death = p.room.logic:getCurrentEvent():findParent(GameEvent.Death, true)
    return death and death.data.killer == p and death.data.who ~= p
      and (p:hasShownSkill(skill.name) or death.data.ziqiao_chouhai_victim)
  end,
  on_refresh = function(self, event, target, p, data)
    local death = p.room.logic:getCurrentEvent():findParent(GameEvent.Death, true)
    data.num = data.num + (p:hasShownSkill(skill.name) and 1 or 0) + (death.data.ziqiao_chouhai_victim and 1 or 0)
  end,
})
return skill
