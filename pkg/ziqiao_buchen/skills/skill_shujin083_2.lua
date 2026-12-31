local skill = fk.CreateSkill { name = "ziqiao__skill_shujin083_2", tags = { Skill.Limited } }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
skill:addEffect(fk.Deathed, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name) and p:usedSkillTimes(skill.name, Player.HistoryGame) == 0
  end,
  on_use = function(self, event, target, p, data)
    local room, source = p.room, data.killer or (data.damage and data.damage.from)
    local allies = table.filter(room:getPresentPlayers(), function(to) return B.same(p, to) end)
    room:sortByAction(allies)
    for _, to in ipairs(allies) do
      if not to.dead and to:isWounded() then
        room:recover { who = to, num = 1, recoverBy = p, skillName = skill.name }
      end
      if not to.dead and source and not source.dead and source ~= to and not to:isNude() then
        local ids = room:askToCards(
          to,
          { min_num = 1, max_num = 1, include_equip = true, cancelable = false, skill_name = skill.name, prompt = "#ziqiao_jiguo-give::" .. source.id }
        )
        room:moveCardTo(ids, Card.PlayerHand, source, fk.ReasonGive, skill.name, nil, false, to)
      end
    end
  end,
})

return skill
