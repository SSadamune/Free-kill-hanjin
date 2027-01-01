-- JIN019 荀顗 · 虚仪
-- 锁定技，每轮首次有与你势力相同的角色受到伤害后，若该角色不为你，你回复1点体力。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin019_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.Damaged, {
  global = true,
  anim_type = "recover",
  can_trigger = function(self, event, target, player, data)
    if player == nil or not player:hasSkill(skill.name) or not SP.present(player) then return false end
    if target == nil or target == player or not H.compareKingdomWith(player, target) then return false end
    if not player:isWounded() then return false end
    local dmgEvent = player.room.logic:getCurrentEvent():findParent(GameEvent.Damage, true)
    local eventId = dmgEvent and dmgEvent.id
    return eventId ~= nil and player:getMark("ziqiao_sp_ally_damaged-round") == eventId
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    player.room:recover {
      who = player,
      num = 1,
      recoverBy = player,
      skillName = skill.name,
    }
  end,
})

return skill
