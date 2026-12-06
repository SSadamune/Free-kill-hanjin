-- WEI001 曹操 · 奸雄
--
-- 当你受到伤害后，你可以摸一张牌，然后你可以弃置一张牌，获得造成此伤害的牌。
-- 先摸后弃：摸一张是发动后的固定步骤；获得伤害牌是第二个可选项，须实际弃足
-- 一张合法牌（手牌或装备区，不含判定区），且伤害牌或其国战标记仍可取得。
local MarkCards = require "packages.qiao.pkg.qiao_mode.rules.heg_mark_cards"
local obtainOptions = { requireAll = true, skillName = "qiao__skill_wei001_1" }
local skill = fk.CreateSkill {
  name = "qiao__skill_wei001_1",
}
skill.qiaoImplemented = true

skill:addEffect(fk.Damaged, {
  anim_type = "masochism",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#qiao__skill_wei001_1-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    player:drawCards(1, skill.name)
    if player.dead or not MarkCards.canObtain(room, data.card, obtainOptions) then return end

    -- 第二次“可以”：足额弃一张牌是取得伤害牌的可选消耗。
    local cards = room:askToDiscard(player, {
      min_num = 1,
      max_num = 1,
      include_equip = true,
      skill_name = skill.name,
      prompt = "#qiao__skill_wei001_1-discard",
      cancelable = true,
    })
    if #cards == 0 then return end
    MarkCards.obtain(room, player, data.card, obtainOptions)
  end,
})

Fk:loadTranslationTable {
  ["#qiao__skill_wei001_1-invoke"] = "奸雄：你可以摸一张牌，然后弃置一张牌获得造成此伤害的牌",
  ["#qiao__skill_wei001_1-discard"] = "奸雄：弃置一张牌，获得造成此伤害的牌",
}

return skill
