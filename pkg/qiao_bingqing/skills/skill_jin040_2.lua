local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local skill = fk.CreateSkill {
  name = "qiao__skill_jin040_2",
  attached_skill_name = "qiao__lingduo_other&",
}
skill.qiaoImplemented = true

-- 司马衷可以在造成伤害后才明置或换入。此事实跟随出牌角色，阶段结束清零。
skill:addEffect(fk.Damage, {
  global = true, mute = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and data.from == player and player.phase == Player.Play
      and player.room.current == player and player:getMark("qiao_lingduo_damage-phase") == 0
      and Modes.inRoom(player.room)
  end,
  on_refresh = function(self, event, target, player)
    player.room:setPlayerMark(player, "qiao_lingduo_damage-phase", 1)
  end,
})

return skill
