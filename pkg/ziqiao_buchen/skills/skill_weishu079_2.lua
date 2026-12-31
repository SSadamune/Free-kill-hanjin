local skill = fk.CreateSkill { name = "ziqiao__skill_weishu079_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local CardMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.card_marks"
local mark = CardMarks.LIANGFAN_SOURCE

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and data.phase == Player.Start and #player:getPile("ziqiao_mengda_letter") > 0
  end,
  on_use = function(self, event, target, player)
    local room, cards = player.room, table.simpleClone(player:getPile("ziqiao_mengda_letter"))
    room:obtainCard(player, cards, true, fk.ReasonJustMove, player, skill.name)
    for _, id in ipairs(cards) do
      if table.contains(player:getCardIds("h"), id) then CardMarks.trackTurnCard(room, player, mark, id) end
    end
    if not player.dead then room:loseHp(player, 1, skill.name) end
  end,
})
skill:addEffect(fk.Damage, {
  anim_type = "control",
  is_delay_effect = true,
  can_trigger = function(self, event, target, player, data)
    return target == player and not player.dead and data.card and data.to and not data.to.dead
      and CardMarks.hasTurnCard(player.room, player, mark, data.card.id) and not data.to:isNude()
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data) B.take(player, data.to, skill.name) end,
})

return skill
