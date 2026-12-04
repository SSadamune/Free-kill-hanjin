local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "qiao__skill_jinqun079_1" }
skill.qiaoImplemented = true

skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name) and M.same(p, target)
  end,
  on_use = function(self, event, target, p)
    p:drawCards(1, skill.name)
    local x = math.max(1, p:usedSkillTimes(skill.name, Player.HistoryTurn))
    local available = Discard.discardableCount(p, {include_equip = true, skill_name = skill.name, discard_mode = "effect"})
    M.discard(p, skill.name, "#qiao_xingshen-discard:::" .. x, "effect", x, math.max(x, available))
  end,
})

return skill
