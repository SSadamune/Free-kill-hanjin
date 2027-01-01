-- QUN019 华雄 · 耀武
-- 锁定技，当你受到伤害时，若此伤害是红色牌造成的伤害，则你令来源摸一张牌，否则你摸一张牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun019_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.DamageInflicted, {
  anim_type = "masochism",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) then return false end
    if data.card ~= nil and data.card.color == Card.Red then
      return SP.present(data.from)
    end
    return SP.present(player)
  end,
  on_use = function(self, event, target, player, data)
    if data.card ~= nil and data.card.color == Card.Red then
      if SP.present(data.from) then
        data.from:drawCards(1, skill.name)
      end
    elseif SP.present(player) then
      player:drawCards(1, skill.name)
    end
  end,
})

return skill
