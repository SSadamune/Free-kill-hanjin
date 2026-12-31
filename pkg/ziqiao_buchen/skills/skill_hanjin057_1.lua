local skill = fk.CreateSkill { name = "ziqiao__skill_hanjin057_1" }
skill.ziqiaoImplemented = true
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
skill:addEffect(fk.AfterCardUseDeclared, {
  can_trigger = function(self, event, target, p, data)
    return p == target and p:hasSkill(skill.name) and A.isAdaptationCard(data.card, data)
  end,
  on_use = function(self, event, target, p, data)
    A.grantIgnore(data, skill.name)
    data.extra_data = data.extra_data or {}
    data.extra_data.ziqiao_yueyuan = p.id
  end,
})
skill:addEffect(fk.CardUseFinished, {
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, p, data)
    return target == p and not p.dead and (data.extra_data or {}).ziqiao_yueyuan == p.id and #(data.tos or {}) > 0
  end,
  on_use = function(self, event, target, p, data)
    local n = #data.tos
    local card = Fk:cloneCard("ziqiao__lure_tiger")
    local policy = C.default { min_targets = n, max_targets = n }
    local candidates = C.effectCandidates(p.room, p, card, policy)
    if #candidates < n then return end
    local tos = p.room:askToChoosePlayers(
      p,
      {
        targets = candidates,
        min_num = n,
        max_num = n,
        cancelable = false,
        skill_name = skill.name,
        prompt = "#ziqiao_yueyuan-targets:::" .. n,
      }
    )
    if #tos == n then C.useVirtualCard(p.room, p, card.name, {}, tos, skill.name, true, nil, policy) end
  end,
})
skill:addEffect("targetmod", {
  extra_target_func = function(self, p, cardSkill, card)
    if card and table.contains(card.skillNames, skill.name) and card.trueName == "lure_tiger" then
      local policy = C.activePolicy(Fk:currentRoom(), p, card)
      return policy and policy.max_targets or 0
    end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_yueyuan-targets"] = "跃渊：选择 %arg 名其他角色，视为对其使用【调虎离山】",
}

return skill
