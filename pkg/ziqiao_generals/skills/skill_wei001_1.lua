-- WEI001 曹操 · 奸雄
--
-- 当你受到伤害后，你可以摸一张牌，然后你可以弃置一张牌，获得造成此伤害的牌。
-- 摸牌后可弃一张牌。弃置后再检查伤害牌或国战标记是否仍可取得。
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"
local obtainOptions = { skillName = "ziqiao__skill_wei001_1" }
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei001_1",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.Damaged, {
  anim_type = "masochism",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei001_1-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    player:drawCards(1, skill.name)
    if player.dead then return end

    local cards = room:askToDiscard(player, {
      min_num = 1,
      max_num = 1,
      include_equip = true,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei001_1-discard",
      cancelable = true,
    })
    if #cards == 0 then return end
    MarkCards.obtain(room, player, data.card, obtainOptions)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei001_1-invoke"] = "奸雄：你可以摸一张牌，然后你可以弃置一张牌，获得造成此伤害的牌",
  ["#ziqiao__skill_wei001_1-discard"] = "奸雄：你可以弃置一张牌，即使无法获得造成此伤害的牌",
}

return skill
