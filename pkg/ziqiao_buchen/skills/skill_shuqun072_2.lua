local skill = fk.CreateSkill { name = "ziqiao__skill_shuqun072_2" }
skill.ziqiaoImplemented = true
local E = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local quota = "ziqiao_jincai_colors-turn"
skill:addEffect(fk.AfterCardTargetDeclared, {
  can_trigger = function(self, event, target, p, use)
    return p == target and p:hasSkill(skill.name) and use.card:isCommonTrick() and #use.tos == 1
      and not table.contains(p:getTableMark(quota), use.card.color) and #E.candidates(p.room, use) > 0
  end,
  on_cost = function(self, event, target, p, use)
    local prev = table.simpleClone(use.tos)
    if E.addTarget(p.room, use, {
      skill_name = skill.name,
      prompt = "#ziqiao_jincai-add-target",
      sub_prompt = "#ziqiao_jincai-add-target",
    }) then
      local to = table.find(use.tos, function(other) return not table.contains(prev, other) end)
      event:setCostData(self, {tos = {to}})
      return true
    end
  end,
  on_use = function(self, event, target, p, use)
    local room, to = p.room, event:getCostData(self).tos[1]
    room:addTableMarkIfNeed(p, quota, use.card.color)
    local ids = to:getCardIds("h")
    if #ids == 0 or table.find(ids, function(id) return to:prohibitDiscard(Fk:getCardById(id)) end) then return end
    if room:askToSkillInvoke(to, {skill_name = skill.name, prompt = "#ziqiao_jincai-discard"}) then
      room:throwCard(ids, skill.name, to, to)
      use:removeTarget(to)
      if not p.dead then room:loseHp(p, 1, skill.name) end
    end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_jincai-add-target"] = "矜才：是否额外指定一名目标？该目标可以弃置所有手牌，然后取消此牌对其的目标并令你失去1点体力。",
  ["#ziqiao_jincai-discard"] = "矜才：是否弃置所有手牌，取消自己作为目标并令彭羕失去1点体力？",
}

return skill
