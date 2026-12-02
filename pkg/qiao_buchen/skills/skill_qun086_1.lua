local skill = fk.CreateSkill { name = "qiao__skill_qun086_1" }
skill.qiaoImplemented = true
local L = require "packages.qiao.pkg.qiao_buchen.lower.util"
local Change = require "packages.qiao.pkg.qiao_mode.rules.general_change"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target ~= p and target.phase == Player.Start and p:hasSkill(skill.name) and #p:getCardIds("e") > 0
  end,
  on_cost = function(self, event, target, p) return L.costDiscard(self, event, p, ".|.|.|equip") end,
  on_use = function(self, event, target, p)
    local room, cards = p.room, event:getCostData(self).cards
    while cards[1] and not p.dead and not target.dead do
      room:throwCard(cards, skill.name, p, p)
      if p.dead or target.dead then return end
      L.slash(room, p, target, skill.name, {qiao_xishe_no_response = target.hp < p.hp})
      if p.dead or target.dead or #p:getCardIds("e") == 0 then break end
      cards = room:askToDiscard(p, {min_num = 1, max_num = 1, include_equip = true, pattern = ".|.|.|equip", skill_name = skill.name, cancelable = true, skip = true})
    end
  end,
})
skill:addEffect(fk.CardUsing, {
  can_refresh = function(self, event, target, p, data) return p == target and (data.extra_data or {}).qiao_xishe_no_response end,
  on_refresh = function(self, event, target, p, data) data.disresponsiveList = table.simpleClone(p.room.alive_players) end,
})
skill:addEffect(fk.Death, {
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    local d = data.damage
    return d and d.from == p and not p.dead and d.card and table.contains(d.card.skillNames, skill.name)
      and Change.canUseSkillChange(p.room, p, skill.name)
      and #Change.candidates(p.room, p, true, {}) > 0
  end,
  on_cost = function(self, event, target, p)
    return p.room:askToSkillInvoke(p, { skill_name = skill.name })
  end,
  on_use = function(self, event, target, p)
    Change.performSkillChangeDeputy(p.room, p, p, skill.name, {hidden = true})
  end,
})

return skill
