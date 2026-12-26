local Board = require "packages.qiao.pkg.qiao_generals.util.wei_phases"
local skill = fk.CreateSkill {name = "qiao__huocai", tags = {Skill.Compulsory}}
skill:addEffect(fk.TurnedOver, {
  can_trigger = function(self, event, target, p)
    return target == p and p.faceup and p:hasSkill(skill.name) and p.room:canMoveCardInBoard(nil, nil, {})
  end,
  on_use = function(self, event, target, p)
    Board.moveCardInBoard(p.room, p, skill.name, nil, nil, {cancelable = false})
  end,
})
return skill
