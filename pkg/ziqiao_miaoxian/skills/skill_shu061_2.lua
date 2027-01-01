local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu061_2" }

skill:addEffect(fk.TargetConfirming, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and data.from and data.from ~= player and player:hasSkill(skill.name)
      and player:getMark(SP.LOST_COUNT_MARK) > 0
  end,
  on_use = function(self, event, target, player, data)
    local judge = { who = player, reason = skill.name, pattern = ".|.|club" }
    player.room:judge(judge)
    if judge:matchPattern() then data:cancelTarget(player) end
  end,
})

return skill
