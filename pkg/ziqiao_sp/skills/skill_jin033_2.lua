-- JIN033 司马伷 · 宿望
-- 锁定技，其他角色的回合结束时，若你本回合成为过牌的目标且未受到过伤害，你摸一张牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin033_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.TurnEnd, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    if target == nil or target == player or not SP.present(player) or not player:hasSkill(skill.name) then
      return false
    end
    if player:getMark(SP.WAS_TARGETED_TURN) == 0 then return false end
    if player:getMark(SP.WAS_DAMAGED_TURN) > 0 then return false end
    local damaged = #player.room.logic:getActualDamageEvents(1, function(e)
      return e.data ~= nil and e.data.to == player and (e.data.damage or 0) > 0
    end, Player.HistoryTurn)
    return damaged == 0
  end,
  on_use = function(self, event, target, player, data)
    player:drawCards(1, skill.name)
  end,
})

return skill
