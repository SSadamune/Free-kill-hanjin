local skill = fk.CreateSkill { name = "ziqiao__skill_qun050_1", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local mark = "ziqiao_zhidao-turn"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target == p and p.phase == Player.Play and p:hasSkill(skill.name) and #p.room:getOtherPlayers(p) > 0
  end,
  on_use = function(self, event, target, p)
    local candidates = table.filter(p.room:getPresentPlayers(), function(to) return to ~= p end)
    local to = B.choose(p, candidates, skill.name, "#ziqiao_zhidao-target", true)
    if to then p.room:setPlayerMark(p, mark, to.id) end
  end,
})
skill:addEffect("distance", {
  fixed_func = function(self, from, to)
    if from:getMark(mark) == to.id or to:getMark(mark) == from.id then return 1 end
  end,
})
skill:addEffect("prohibit", {
  is_prohibited = function(self, from, to)
    return from and from:getMark(mark) ~= 0 and to ~= from and from:getMark(mark) ~= to.id
  end,
})
skill:addEffect(fk.AfterCardTargetDeclared, {
  is_delay_effect = true,
  mute = true,
  can_refresh = function(self, event, target, p, data) return target == p and p:getMark(mark) ~= 0 end,
  on_refresh = function(self, event, target, p, data)
    local others = table.filter(data.tos or {}, function(to) return to ~= p and p:getMark(mark) ~= to.id end)
    if #others > 0 then data:removeTarget(others) end
  end,
})
skill:addEffect(fk.Damage, {
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, p, data)
    return target == p
      and not p.dead
      and p:getMark(mark) == data.to.id
      and not data.to.dead
      and not data.to:isNude()
  end,
  on_use = function(self, event, target, p, data) B.take(p, data.to, skill.name) end,
})
Fk:loadTranslationTable { ["#ziqiao_zhidao-target"] = "雉盜：选择一名其他角色。本回合你与其距离为1，只能对自己和其用牌，每次对其造成伤害后获得其一张牌" }

return skill
