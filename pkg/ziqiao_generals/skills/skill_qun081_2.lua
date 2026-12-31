-- QUN081 徐荣 · 杀绝
--
-- 任意角色进入濒死且体力<0时，可以获得造成此次濒死的伤害牌。直接读取本次
-- DyingData.damage 的牌，不查询“最近一次伤害”。
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun081_2",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.EnterDying, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and not player.dead
      and target ~= nil and target.hp < 0
      and data ~= nil and data.damage ~= nil
      and MarkCards.canObtain(player.room, data.damage.card)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun081_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    MarkCards.obtain(room, player, data.damage.card, {
      reason = fk.ReasonPrey, proposer = data.damage.from or player, skillName = skill.name,
    })
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_qun081_2"] = "杀绝",
  [":ziqiao__skill_qun081_2"] = "有角色进入濒死状态时，若其体力小于0，你可以获得造成此伤害的牌。",
  ["#ziqiao__skill_qun081_2-invoke"] = "杀绝：你可以获得造成此伤害的牌",
}

return skill
