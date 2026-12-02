local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "qiao__skill_shuhan053_2", tags = { Skill.Compulsory } }
skill.qiaoImplemented = true

local function options(p, source)
  local tos = { p }
  if M.present(source) and source ~= p then
    table.insert(tos, source)
  end
  local choices, slots = {}, {}
  for _, to in ipairs(tos) do
    for _, d in ipairs({ false, true }) do
      if M.canReveal(to, d) then
        local label = (to == p and "qiao_jingde_self_" or "qiao_jingde_source_") .. (d and "deputy" or "main")
        table.insert(choices, label)
        slots[label] = { to = to, deputy = d }
      end
    end
  end
  return choices, slots
end
skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and #options(p, data.from) > 0
  end,
  on_cost = function(self, event, target, p, data)
    local choices, slots = options(p, data.from)
    local choice = p.room:askToChoice(p, { choices = choices, skill_name = skill.name, prompt = "#qiao_jingde-reveal" })
    event:setCostData(self, slots[choice])
    return slots[choice] ~= nil
  end,
  on_use = function(self, event, target, p, data)
    local slot = event:getCostData(self)
    if M.canReveal(slot.to, slot.deputy) then
      slot.to:revealGeneral(slot.deputy)
    end
    if (slot.deputy and slot.to.deputyGeneral or slot.to.general) ~= "anjiang" then
      data:changeDamage(-1)
    end
  end,
})
Fk:loadTranslationTable {
  qiao_jingde_self_main = "自己·主将",
  qiao_jingde_self_deputy = "自己·副将",
  qiao_jingde_source_main = "伤害来源·主将",
  qiao_jingde_source_deputy = "伤害来源·副将",
}

return skill
