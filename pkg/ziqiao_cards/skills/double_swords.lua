local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill {
  name = "ziqiao__double_swords_skill",
  attached_equip = "ziqiao__double_swords",
}

skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, player, data)
    return target == player and (self.ziqiao_borrowed or player:hasSkill(skill.name)) and data.card and data.card.trueName == "slash"
      and player:compareGenderWith(data.to, true)
  end,
  on_use = function(self, event, target, player, data)
    local params = {min_num = 1, max_num = 1, discard_mode = "cost", include_equip = false, cancelable = true,
      skill_name = skill.name, prompt = "#double_swords-invoke:" .. player.id}
    if Discard.check(data.to, params).executable and #player.room:askToDiscard(data.to, params) > 0 then return end
    player:drawCards(1, skill.name)
  end,
})

skill:addAI(Fk.Ltk.AI.newInvokeStrategy{think = Util.TrueFunc})
Fk:loadTranslationTable { [skill.name] = "雌雄双股剑" }
return skill
