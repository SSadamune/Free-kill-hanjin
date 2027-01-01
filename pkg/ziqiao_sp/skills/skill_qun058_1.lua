-- QUN058 卑弥呼 · 远域
-- 锁定技，当你受到伤害时，若你不在来源的攻击范围内，此伤害-1。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun058_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.DamageInflicted, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or not SP.present(player) then
      return false
    end
    if data == nil or data.from == nil or (data.damage or 0) <= 0 then
      return false
    end
    return not data.from:inMyAttackRange(player)
  end,
  on_use = function(self, event, target, player, data)
    data:changeDamage(-1)
  end,
})

return skill
