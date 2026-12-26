local skill = fk.CreateSkill {
  name = "qiao__black_chain_skill",
  attached_equip = "qiao__black_chain",
}

Fk:loadTranslationTable {
  ["qiao__black_chain_skill"] = "乌铁锁链",
}

local function canAffect(_, to, card)
  return card and card.trueName == "slash" and to ~= nil and not to.chained
end
skill.qiaoTargetPreview = canAffect

skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, player, data)
    return target == player and (self.qiao_borrowed or player:hasSkill(skill.name)) and canAffect(player, data.to, data.card)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data.to:setChainState(true)
  end,
})

return skill
