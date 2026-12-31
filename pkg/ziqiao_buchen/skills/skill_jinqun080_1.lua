local skill = fk.CreateSkill { name = "ziqiao__skill_jinqun080_1", tags = {Skill.Compulsory} }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
local mark = "ziqiao_youyou_targets-turn"
skill:addEffect(fk.TargetConfirmed, {
  can_refresh = function(self, event, target, p, data) return target == p and data.card.type == Card.TypeTrick end,
  on_refresh = function(self, event, target, p) p.room:addPlayerMark(p, mark, 1) end,
  can_trigger = function(self, event, target, p, data)
    return target == p and data.card.type == Card.TypeTrick and p.room.current ~= p and p:hasSkill(skill.name) and p:getMark(mark) == 2
  end,
  on_use = function(self, event, target, p, data)
    data.use.nullifiedTargets = data.use.nullifiedTargets or {}
    table.insertIfNeed(data.use.nullifiedTargets, p)
    p:drawCards(1, skill.name)
    if p.dead then return end
    local was = p:isRemoved()
    p.room:setPlayerMark(p, MarkEnum.PlayerRemoved .. "-turn", 1)
    p.room:setPlayerMark(p, "@@lure_tiger-turn", 1)
    if not was then p.room.logic:trigger(H.PlayerRemoved, p, {who = p}) end
  end,
})

return skill
