local skill = fk.CreateSkill { name = "ziqiao__skill_jin027_1" }
skill.ziqiaoImplemented = true
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p) return p == target and p.phase == Player.Start and p:hasSkill(skill.name) end,
  on_use = function(self, event, target, p)
    local room = p.room
    p:drawCards(2, skill.name)
    if p.dead then return end
    local use = C.selectVirtualCard(room, p, {name = "ziqiao__chasing_near", skill_name = skill.name, prompt = "#ziqiao_fuji-targets", cancelable = false})
    if use then
      A.addEntry(use, {condition = "zhuzhan", effect = "add_target"})
      C.useCard(room, p, use)
    end
    room:addPlayerMark(p, MarkEnum.MinusMaxCards, 1)
  end,
})

return skill
