local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local skill = fk.CreateSkill {
  name = "qiao__double_swords_skill",
  attached_equip = "qiao__double_swords",
}

skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and data.card and data.card.trueName == "slash"
      and player:compareGenderWith(data.to, true)
  end,
  on_use = function(self, event, target, player, data)
    local params = {min_num = 1, max_num = 1, include_equip = false, cancelable = true,
      skill_name = skill.name, prompt = "#double_swords-invoke:" .. player.id}
    if Discard.discardableCount(data.to, params) > 0 and #player.room:askToDiscard(data.to, params) > 0 then return end
    player:drawCards(1, skill.name)
  end,
})

skill:addAI(Fk.Ltk.AI.newInvokeStrategy{think = Util.TrueFunc})
Fk:loadTranslationTable { [skill.name] = "雌雄双股剑" }
return skill
