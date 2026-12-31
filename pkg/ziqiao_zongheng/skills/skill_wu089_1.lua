local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_wu089_1" }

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
    if to.hp > p.hp then table.insert(choices, "ziqiao-yusui-hp") end
    local payment = {min_num = to.maxHp, max_num = to.maxHp, discard_mode = "cost", include_equip = true,
      cancelable = false, skill_name = skill.name, prompt = "#ziqiao_yusui-discard:::" .. to.maxHp}
    if Discard.check(to, payment).executable then
      table.insert(choices, "ziqiao-yusui-discard")
    end
    if #choices == 0 then return end
    local choice = room:askToChoice(p, {choices = choices, skill_name = skill.name})
    if not table.contains(choices, choice) then return end
    if choice == "ziqiao-yusui-hp" then
      room:loseHp(to, to.hp - p.hp, skill.name)
    else
      room:askToDiscard(to, payment)
    end
  end,
})

return skill
