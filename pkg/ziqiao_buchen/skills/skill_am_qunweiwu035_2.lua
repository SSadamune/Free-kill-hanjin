local skill = fk.CreateSkill { name = "ziqiao__skill_am_qunweiwu035_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local G = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.gongsunyuan"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, player, data)
    return target == player and data.phase == Player.Finish and player:hasSkill(skill.name)
      and #player:getTableMark(G.pile) > 0
  end,
  on_use = function(self, event, target, player)
    local count = #player:getTableMark(G.pile)
    if count > player.maxHp then player.room:killPlayer { who = player }
    else player:drawCards(count, skill.name) end
  end,
})

return skill
