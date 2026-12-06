local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "qiao__skill_jinhan092_2" }
skill.qiaoImplemented = true
skill.qiaoCanPrelight = false

local function recipients(p)
  local list = p:getTableMark("qiao_peach_recipients")
  return table.filter(p.room:getOtherPlayers(p), function(to)
    return table.contains(list, to.id)
  end)
end
skill:addEffect(fk.TargetConfirmed, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return target == p and data.from ~= p and data.card.trueName == "peach"
  end,
  on_refresh = function(self, event, target, p, data)
    p.room:addTableMarkIfNeed(data.from, "qiao_peach_recipients", p.id)
  end,
})
skill:addEffect(fk.EnterDying, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasShownSkill(skill.name) and #recipients(p) > 0
  end,
  on_cost = function(self, event, target, p, data)
    local list = recipients(p)
    p.room:sortByAction(list)
    for _, to in ipairs(list) do
      if M.invoke(to, skill.name, "#qiao_jiecao-aid:" .. p.id) then
        event:setCostData(self, { tos = { to } })
        return true
      end
    end
  end,
  on_use = function(self, event, target, p, data)
    M.dyingAid(event:getCostData(self).tos[1], p, "qiao__skill_jinhan092_1")
  end,
})
Fk:loadTranslationTable { ["#qiao_jiecao-aid"] = "结草：是否对 %src 发动〖躬亲〗？你摸四张再弃四张，若四种花色俱全，视为对其使用【桃】" }

return skill
