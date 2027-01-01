-- SHU050 孙乾 · 谦雅
-- 限定技，当你成为【杀】或锦囊牌的目标后，你可以令【杀】和锦囊牌对你无效，直到你下回合开始。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu050_2",
  tags = { Skill.Limited },
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.TargetConfirmed, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
      and player:usedSkillTimes(skill.name, Player.HistoryGame) == 0
      and data ~= nil and data.card ~= nil
      and (data.card.trueName == "slash" or data.card.type == Card.TypeTrick)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu050_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    room:setPlayerMark(player, SP.QIANYA_MARK, 1)
    if data.use then
      data.use.nullifiedTargets = data.use.nullifiedTargets or {}
      table.insertIfNeed(data.use.nullifiedTargets, player)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu050_2-invoke"] = "谦雅：你可以令【杀】和锦囊牌对你无效，直到你下回合开始",
}

return skill
