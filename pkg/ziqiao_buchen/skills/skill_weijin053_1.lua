local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_weijin053_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local function candidates(p, data)
  return table.filter(p.room:getPresentPlayers(), function(to)
    if table.contains(data:getAllTargets(), to) then return false end
    if to == p then return Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0 end
    return not to:isNude()
  end)
end
skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, p, data)
    return p == target
      and p:hasSkill(skill.name)
      and data.firstTarget
      and data.card.type ~= Card.TypeEquip
      and p:usedSkillTimes(skill.name, Player.HistoryTurn) < 1 + p:getMark("ziqiao_jinqu-turn")
      and #candidates(p, data) > 0
  end,
  on_cost = function(self, event, target, p, data)
    return B.chooseCost(self, event, p, candidates(p, data), "#ziqiao_qizhi-target")
  end,
  on_use = function(self, event, target, p)
    local to = event:getCostData(self).tos[1]
    if to == p then
      p.room:askToDiscard(
        p,
        { min_num = 1, max_num = 1, include_equip = true, cancelable = false, skill_name = skill.name, prompt = "#ziqiao_qizhi-self" }
      )
    else
      local id = p.room:askToChooseCard(p, {
        target = to, flag = "he", skill_name = skill.name,
        prompt = "#ziqiao_qizhi-card::" .. to.id .. ":" .. skill.name,
      })
      p.room:throwCard(id, skill.name, to, p)
    end
    if not to.dead then to:drawCards(1, skill.name) end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_qizhi-target"] = "奇制：弃置一名非此牌目标的角色一张牌，然后其摸一张牌",
}

return skill
