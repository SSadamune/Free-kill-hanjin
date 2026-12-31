local skill = fk.CreateSkill { name = "ziqiao__skill_qun086_1" }
skill.ziqiaoImplemented = true
local L = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.lower.util"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local sourceMark = "ziqiao_xishe_source"
local payment = {include_equip = true, pattern = ".|.|.|equip", skill_name = skill.name}
local function canPay(p)
  return Discard.check(p, payment).executable
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target ~= p and target.phase == Player.Start and p:hasSkill(skill.name) and canPay(p)
  end,
  on_cost = function(self, event, target, p) return L.costDiscard(self, event, p, "#ziqiao_xishe-slash::" .. target.id, payment.pattern) end,
  on_use = function(self, event, target, p)
    local room, cards = p.room, event:getCostData(self).cards
    local sourceKey = Change.skillChangeSourceKey(room, p, skill.name)
    while cards[1] and not p.dead and not target.dead do
      room:throwCard(cards, skill.name, p, p)
      if p.dead or target.dead then return end
      L.slash(room, p, target, skill.name, {ziqiao_xishe_no_response = target.hp < p.hp, [sourceMark] = sourceKey})
      if p.dead or target.dead or not canPay(p) then break end
      cards = room:askToDiscard(p, {
        min_num = 1, max_num = 1, include_equip = true, pattern = payment.pattern, skill_name = skill.name, cancelable = true, skip = true,
        prompt = "#ziqiao_xishe-slash::" .. target.id,
      })
    end
  end,
})
skill:addEffect(fk.CardUsing, {
  can_refresh = function(self, event, target, p, data) return p == target and (data.extra_data or {})[sourceMark] ~= nil end,
  on_refresh = function(self, event, target, p, data)
    data.card:setMark(sourceMark, data.extra_data[sourceMark])
    if data.extra_data.ziqiao_xishe_no_response then data.disresponsiveList = table.simpleClone(p.room.alive_players) end
  end,
})
skill:addEffect(fk.Death, {
  is_delay_effect = true,
  can_refresh = function(self, event, target, p, data)
    local d = data.damage
    return d and d.from == p and data.killer == p and d.card and table.contains(d.card.skillNames, skill.name)
      and d.card:getMark(sourceMark) ~= 0
  end,
  on_refresh = function(self, event, target, p, data)
    -- 只记录本次击杀对应的黄祖武将牌，候选和变更次数到死亡后再查。
    data.ziqiao_xishe_source = data.damage.card:getMark(sourceMark)
  end,
})
skill:addEffect(fk.Deathed, {
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    return data.killer == p and data.ziqiao_xishe_source and not p.dead and not p:isRemoved()
      and not p.room:getTag(data.ziqiao_xishe_source)
      and #Change.candidates(p.room, p, true, {}) > 0
  end,
  on_cost = function(self, event, target, p)
    return p.room:askToSkillInvoke(p, { skill_name = skill.name, prompt = "#ziqiao_xishe-deputy" })
  end,
  on_use = function(self, event, target, p, data)
    Change.performSkillChangeDeputy(p.room, p, p, skill.name, {hidden = true}, data.ziqiao_xishe_source)
  end,
})

return skill
