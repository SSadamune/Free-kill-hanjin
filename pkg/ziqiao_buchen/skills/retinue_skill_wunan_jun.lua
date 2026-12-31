local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local skill = fk.CreateSkill { name = "ziqiao__retinue_skill_wunan_jun" }
skill.ziqiaoImplemented = true

local used = "ziqiao_wunan_instances-turn"
local function available(p, instance)
  return not table.contains(p:getTableMark(used), instance and instance.id or "skill")
end
skill:addEffect(fk.CardUsing, {
  can_trigger = function(self, event, target, p, data)
    if
      not target
      or not p:hasSkill(skill.name)
      or not target:hasSkill(skill.name)
      or not J.isDamageCard(data.card)
    then
      return false
    end
    local instances = R.instancesForSkill(p, skill.name)
    return (
      #instances == 0 and available(p) or table.find(instances, function(i)
        return available(p, i)
      end)
    )
      and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) >= math.max(2, #data.tos)
  end,
  on_trigger = function(self, event, target, p, data)
    if #R.instancesForSkill(p, skill.name) == 0 then
      return self:doCost(event, target, p, data)
    end
    return R.triggerEach(self, event, target, p, data, function(i)
      return available(p, i)
    end)
  end,
  on_cost = function(self, event, target, p, data)
    local n = math.max(2, #data.tos)
    local ids = M.discard(p, skill.name, "#ziqiao_wunan-discard:::" .. n, "cost", n, n, true, true)
    if #ids == n then
      event:setCostData(self, { cards = ids })
      return true
    end
  end,
  on_use = function(self, event, target, p, data)
    local cards = event:getCostData(self).cards
    if not Discard.canPay(p, cards, {include_equip = true, skill_name = skill.name}) then return end
    local instance = R.currentForEvent(self, event)
    p.room:addTableMarkIfNeed(p, used, instance and instance.id or "skill")
    if instance then
      R.recordUse(instance)
    end
    p.room:throwCard(cards, skill.name, p, p)
    data.disresponsiveList = data.disresponsiveList or {}
    table.insertTableIfNeed(data.disresponsiveList, p.room:getPresentPlayers())
  end,
})
Fk:loadTranslationTable {
  [skill.name] = "无难军",
  [":" .. skill.name] = "每回合限一次，拥有无难军的角色使用伤害牌时，你可以弃置X张牌（X为此牌目标数，至少为2），然后此牌不可被响应。",
}

return skill
