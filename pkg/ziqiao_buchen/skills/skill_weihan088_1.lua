local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "ziqiao__skill_weihan088_1", attached_skill_name = "ziqiao__buchen_guixin&" }
skill.ziqiaoImplemented = true

skill:addEffect(fk.TargetSpecifying, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name)
      and data.firstTarget
      and (data.extra_data or {}).ziqiao_guixin_owner == p.id
      and table.contains(data.card.skillNames, skill.name)
  end,
  on_cost = function(self, event, target, p)
    return p.room:askToSkillInvoke(p, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_weihan088_1-invoke",
    })
  end,
  on_use = function(self, event, target, p, data)
    for _, to in ipairs(data:getAllTargets()) do
      data:cancelTarget(to)
    end
    local ids = Materials.current(p.room, data.card)
    if #ids > 0 and M.present(data.from) then
      p.room:obtainCard(data.from, ids, true, fk.ReasonJustMove, p, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_weihan088_1-invoke"] = "归信：是否取消此【远交近攻】的所有目标，并令使用者收回转化用的【杀】？",
}

return skill
