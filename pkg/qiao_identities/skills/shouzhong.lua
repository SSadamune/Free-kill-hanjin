local skill = fk.CreateSkill {name = "qiao__shouzhong", tags = {Skill.Compulsory}}
skill:addEffect("targetmod", {
  bypass_distances = function(self, p, card_skill, card, to)
    return to ~= nil and not to.chained and p:hasSkill(skill.name)
  end,
  bypass_times = function(self, p, card_skill, scope, card, to)
    return to ~= nil and not to.chained and p:hasSkill(skill.name)
  end,
})
skill:addEffect(fk.Damage, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.to ~= p and not data.to.dead
      and not data.to.chained and data.damageType == fk.NormalDamage
  end,
  on_use = function(self, event, target, p, data)
    local other = data.to
    if not p.room:askToSkillInvoke(other, {skill_name = skill.name, prompt = "#qiao__shouzhong-chain::" .. p.id}) then return end
    other:setChainState(true)
    local actors = {p, other}
    p.room:sortByAction(actors)
    for _, actor in ipairs(actors) do if not actor.dead then actor:drawCards(1, skill.name) end end
  end,
})
return skill
