-- 限制指定角色弃置某牌。actor 为 nil 时该牌对所有执行者禁弃。
return function(room, actor, id)
  local skel = fk.CreateSkill { name = "#ziqiao_test_prohibit_discard_" .. id }
  skel:addEffect("prohibit", {
    prohibit_discard = function(_, player, card)
      return (not actor or player == actor) and card.id == id
    end,
  })
  local skill = skel:createSkill()
  Fk.skills[skill.name] = skill
  FkTest.runInRoom(function() room:addSkill(skill) end)
  lu.assertTrue((actor or room.players[1]):prohibitDiscard(id))
end
