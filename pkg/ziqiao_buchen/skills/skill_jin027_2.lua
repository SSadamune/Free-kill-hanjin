local skill = fk.CreateSkill { name = "ziqiao__skill_jin027_2", tags = {Skill.Compulsory} }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
local E = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local pile = "ziqiao_yang_huo"
skill:addEffect(fk.TargetConfirming, {
  can_trigger = function(self, event, target, p, data) return target == p and p:hasSkill(skill.name) and data.card.trueName == "slash" and not p:isNude() end,
  on_use = function(self, event, target, p, data)
    local ids = p.room:askToCards(p, {
      min_num = 1, max_num = 1, include_equip = true, cancelable = false, skill_name = skill.name,
      prompt = "#ziqiao_huomai-place",
    })
    if ids[1] then p:addToPile(pile, ids, true, skill.name) data:cancelTarget(p) end
  end,
})
for _, timing in ipairs({fk.Damage, fk.HpRecover}) do
  skill:addEffect(timing, {
    can_trigger = function(self, event, target, p) return p == target and p:hasSkill(skill.name) and #p:getPile(pile) > 0 end,
    on_use = function(self, event, target, p)
      local ids = p:getPile(pile)
      local card = p.room:askToCards(p, {
        min_num = 1, max_num = 1, expand_pile = pile, pattern = tostring(Exppattern{id = ids}), cancelable = false, skill_name = skill.name,
        prompt = "#ziqiao_huomai-remove",
      })
      if card[1] then p.room:moveCardTo(card, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, skill.name) end
    end,
  })
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return p == target and p.phase == Player.Finish and p:hasSkill(skill.name) and #p:getPile(pile) > p:getHandcardNum()
  end,
  on_use = function(self, event, target, p)
    for _, deputy in ipairs({false,true}) do
      if E.cardProvidesSkill(p.room, E.actualGeneral(p, deputy), skill.name) then H.removeGeneral(p, deputy) return end
    end
  end,
})
Fk:loadTranslationTable {ziqiao_yang_huo = "祸"}

return skill
