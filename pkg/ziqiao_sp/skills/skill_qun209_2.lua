-- QUN209 木鹿大王 · 凶铃
-- 出牌阶段开始时，你可以获得如下效果直到下回合开始：
-- 你受到火焰伤害+1；每张【南蛮入侵】首次造成伤害后，你与来源各摸一张牌。
local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun209_2",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player.phase == Player.Play
      and player:hasSkill(skill.name) and SP.present(player)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun209_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    PublicState.setPlayerMark(player.room, player, SP.XIONGLING_MARK, 1)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun209_2-invoke"] = "凶铃：直到下回合开始，你受火焰伤害+1且每张【南蛮入侵】首伤后你与来源各摸一张牌",
}

return skill
