local skill = fk.CreateSkill { name = "qiao__skill_weijin053_2" }
skill.qiaoImplemented = true
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return p == target and p.phase == Player.Start and p:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, p)
    p:drawCards(2, skill.name)
    local n = p:getHandcardNum() - p.maxHp
    if p:isKongcheng() or p.dead then return end
    local ids = p.room:askToDiscard(
      p,
      {
        min_num = math.max(1, n),
        max_num = p:getHandcardNum(),
        include_equip = false,
        cancelable = n <= 0,
        skill_name = skill.name,
      }
    )
    p.room:addPlayerMark(p, "qiao_jinqu-turn", #ids)
  end,
})
skill:addEffect("maxcards", {
  correct_func = function(self, p) return p:getMark("qiao_jinqu-turn") end,
})

return skill
