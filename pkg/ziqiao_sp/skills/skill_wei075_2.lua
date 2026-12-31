-- WEI075 蒋干 · 戴罪
-- 当你造成伤害后，你可以复原“盗书”。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local DAOSHU = "ziqiao__skill_wei075_1"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei075_2",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.Damage, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
      and player:usedSkillTimes(DAOSHU, Player.HistoryRound) > 0
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei075_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    player:setSkillUseHistory(DAOSHU, 0, Player.HistoryRound)
    local skel = Fk.skill_skels[DAOSHU]
    for _, effName in ipairs(skel and skel.effect_names or {}) do
      player:setSkillUseHistory(effName, 0, Player.HistoryRound)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei075_2-invoke"] = "戴罪：你可以复原本轮的〖盗书〗",
}

return skill
