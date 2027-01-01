local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu015_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local NANMAN = "savage_assault"

Fk:loadTranslationTable {
  ["ziqiao__skill_shu015_1"] = "巨象",
  [":ziqiao__skill_shu015_1"] = "锁定技，【南蛮入侵】对你无效；当其他角色使用的【南蛮入侵】结算结束后，你获得之。",
}

skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and data.card ~= nil
      and data.card.trueName == NANMAN
  end,
  on_use = function(self, event, target, player, data)
    data:setNullified(player)
  end,
})

-- 只在该南蛮整张结算结束后拿一次；自身使用不获得；无实体/已不可取得则不凭空给牌。
skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and data.card ~= nil
      and data.card.trueName == NANMAN and data.from ~= player
      and MarkCards.canObtain(player.room, data.card)
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    MarkCards.obtain(room, player, data.card, { proposer = player, skillName = skill.name })
  end,
})

return skill
