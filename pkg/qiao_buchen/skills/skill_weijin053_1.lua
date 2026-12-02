local skill = fk.CreateSkill { name = "qiao__skill_weijin053_1" }
skill.qiaoImplemented = true
local B = require "packages.qiao.pkg.qiao_buchen.util"
local function candidates(p, data)
  return table.filter(p.room:getPresentPlayers(), function(to)
    return not to:isNude()
      and not table.contains(data:getAllTargets(), to)
      and (to ~= p or table.find(p:getCardIds("he"), function(id) return not p:prohibitDiscard(id) end))
  end)
end
skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, p, data)
    return p == target
      and p:hasSkill(skill.name)
      and data.firstTarget
      and data.card.type ~= Card.TypeEquip
      and p:usedSkillTimes(skill.name, Player.HistoryTurn) < 1 + p:getMark("qiao_jinqu-turn")
      and #candidates(p, data) > 0
  end,
  on_cost = function(self, event, target, p, data)
    return B.chooseCost(self, event, p, candidates(p, data), "#qiao_qizhi-target")
  end,
  on_use = function(self, event, target, p)
    local to = event:getCostData(self).tos[1]
    if to == p then
      p.room:askToDiscard(
        p,
        { min_num = 1, max_num = 1, include_equip = true, cancelable = false, skill_name = skill.name, prompt = "#qiao_qizhi-self" }
      )
    else
      local id = p.room:askToChooseCard(p, {
        target = to, flag = "he", skill_name = skill.name,
        prompt = "#qiao_qizhi-card::" .. to.id .. ":" .. skill.name,
      })
      p.room:throwCard(id, skill.name, to, p)
    end
    if not to.dead then to:drawCards(1, skill.name) end
  end,
})
Fk:loadTranslationTable {
  ["#qiao_qizhi-target"] = "奇制：弃置一名非此牌目标的角色一张牌，然后其摸一张牌",
}

return skill
