local skill = fk.CreateSkill {
  name = "ziqiao__black_chain_skill",
  attached_equip = "ziqiao__black_chain",
}

Fk:loadTranslationTable {
  ["ziqiao__black_chain_skill"] = "乌铁锁链",
}

local function canAffect(_, to, card)
  return card and card.trueName == "slash" and to ~= nil and not to.chained
end
skill.ziqiaoTargetPreview = canAffect

skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, player, data)
    return target == player and (self.ziqiao_borrowed or player:hasSkill(skill.name)) and canAffect(player, data.to, data.card)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    data.to:setChainState(true)
  end,
})

return skill
