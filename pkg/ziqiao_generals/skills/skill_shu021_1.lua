-- SHU021 糜夫人 · 闺秀
-- 锁定技：糜夫人将牌明置后摸2；结束阶段若未受伤（体力等于上限）摸2。
-- 明置分支不要求未受伤；只认糜夫人这张将牌的明置，不认其他将/换将。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu021_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local Reveal = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.mifuren_reveal"
skill:addEffect(fk.GeneralRevealed, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, player)
    return target == player and Reveal.available(player)
  end,
  on_trigger = function(self, event, target, player)
    if Reveal.take(player) then player:drawCards(2, skill.name) end
  end,
})

skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, player, data)
    return target == player and not player.dead and player:hasShownSkill(skill.name)
      and data ~= nil and data.phase == Player.Finish and player.hp == player.maxHp
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    if not player.dead then player:drawCards(2, skill.name) end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_shu021_1"] = "闺秀",
  [":ziqiao__skill_shu021_1"] = "锁定技，此武将牌明置后，或结束阶段若你未受伤，你摸两张牌。",
}

return skill
