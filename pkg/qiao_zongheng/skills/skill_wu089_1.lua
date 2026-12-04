local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "qiao__skill_wu089_1" }

skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and p.hp > 0 and data.from ~= p and not data.from.dead
      and data.card.color == Card.Black and p:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
  end,
  on_use = function(self, event, target, p, data)
    local room, to = p.room, data.from
    room:loseHp(p, 1, skill.name)
    if p.dead or to.dead then return end
    local choices = {}
    if to.hp > p.hp then table.insert(choices, "qiao-yusui-hp") end
    if Discard.discardableCount(to, {include_equip = true, skill_name = skill.name}) > 0 then
      table.insert(choices, "qiao-yusui-discard")
    end
    if #choices == 0 then return end
    if room:askToChoice(p, { choices = choices, skill_name = skill.name }) == "qiao-yusui-hp" then
      room:loseHp(to, to.hp - p.hp, skill.name)
    else
      room:askToDiscard(to, {
        min_num = to.maxHp, max_num = to.maxHp, include_equip = true,
        cancelable = false, skill_name = skill.name,
        prompt = "#qiao_yusui-discard:::" .. to.maxHp,
      })
    end
  end,
})

return skill
