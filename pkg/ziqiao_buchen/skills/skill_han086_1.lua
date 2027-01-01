local skill = fk.CreateSkill { name = "ziqiao__skill_han086_1" }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local order = "ziqiao_bingjie_command"
local used = "ziqiao_bingjie_checked-turn"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p) return p == target and p.phase == Player.Finish and p:hasSkill(skill.name) end,
  on_use = function(self, event, target, p)
    local command = H.askToStartCommand(p, {skill_name = skill.name})
    if H.Command {from = p, tos = {p}, command = command, skillName = skill.name} and not p.dead then p.room:setPlayerMark(p, order, command) end
  end,
})
skill:addEffect(fk.TargetConfirming, {
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    return p == target and p:getMark(order) ~= 0 and p:getMark(used) == 0 and data.from ~= p and J.isDamageCard(data.card)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    p.room:setPlayerMark(p, used, 1)
    if not data.from.dead and not H.Command {from = p, tos = {data.from}, command = p:getMark(order), skillName = skill.name} then data:cancelTarget(p) end
  end,
})
skill:addEffect(fk.TurnStart, {
  can_refresh = function(self, event, target, p) return target == p and p:getMark(order) ~= 0 end,
  on_refresh = function(self, event, target, p) p.room:setPlayerMark(p, order, 0) end,
})

return skill
