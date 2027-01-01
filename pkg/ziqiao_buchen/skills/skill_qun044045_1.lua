local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local Cancel = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.cancel_source"
local skill = fk.CreateSkill { name = "ziqiao__skill_qun044045_1", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true

skill:addEffect(fk.CardUsing, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.card.color ~= Card.Red
  end,
  on_use = function(self, event, target, p, data)
    data.extra_data = data.extra_data or {}
    data.extra_data.ziqiao_damage_type = fk.FireDamage
  end,
})
skill:addEffect(fk.CardEffectCancelledOut, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return data.from == p and data.card and data.card.color ~= Card.Black and data.use ~= nil
  end,
  on_refresh = function(self, event, target, p, data)
    local use = data.use
    local extra = use.extra_data or {}
    use.extra_data = extra
    extra.ziqiao_guifa_canceled = extra.ziqiao_guifa_canceled or {}
    local who = Cancel.canceller(p.room, data)
    if who then
      table.insertIfNeed(extra.ziqiao_guifa_canceled, who.id)
    end
  end,
})
skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, p, data)
    local canceled = (data.extra_data or {}).ziqiao_guifa_canceled
    return p == target
      and p:hasSkill(skill.name)
      and data.card.color ~= Card.Black
      and canceled
      and table.find(p.room:getOtherPlayers(p), function(to)
        return not table.contains(canceled, to.id)
      end)
  end,
  on_use = function(self, event, target, p, data)
    local canceled = data.extra_data.ziqiao_guifa_canceled
    local to = M.choose(
      p,
      table.filter(p.room:getOtherPlayers(p), function(other)
        return not table.contains(canceled, other.id)
      end),
      skill.name,
      "#ziqiao_guifa-damage",
      true
    )
    if to then
      p.room:damage { from = p, to = to, damage = 1, damageType = fk.ThunderDamage, skillName = skill.name }
    end
  end,
})

return skill
