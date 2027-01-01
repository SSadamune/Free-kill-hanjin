local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local Names = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.virtual_names"
local skill = fk.CreateSkill { name = "ziqiao__skill_jin038_1" }
skill.ziqiaoImplemented = true

local function options(use)
  local names, targets = {}, {}
  if not M.present(use.from) then
    return names, targets
  end
  for _, name in ipairs(Names.singleTricks(use.from)) do
    local card = Fk:cloneCard(name)
    if card.trueName ~= use.card.trueName then
      local ids = {}
      for _, to in ipairs(use.tos) do
        if
          M.present(to)
          and use.from:canUseTo(card, to, { bypass_times = true })
          and card.skill:feasible(use.from, { to }, {}, card, { bypass_times = true })
        then
          table.insert(ids, to.id)
        end
      end
      if #ids > 0 then
        table.insert(names, name)
        targets[name] = ids
      end
    end
  end
  return names, targets
end
skill:addEffect(A.SupportFinished, {
  can_trigger = function(self, event, target, p, data)
    local s = data.entry.support
    return p:hasSkill(skill.name)
      and s
      and s.player == p.id
      and data.use.card.type == Card.TypeTrick
      and #options(data.use) > 0
  end,
  on_cost = function(self, event, target, p, data)
    local names, targets = options(data.use)
    local ok, result = p.room:askToUseActiveSkill(
      p,
      {
        skill_name = "ziqiao__buchen_jiezhao_pick",
        prompt = "#ziqiao_jiezhao-pick",
        cancelable = true,
        skip = true,
        extra_data = { skillName = skill.name, trick_names = names, legal_targets = targets },
      }
    )
    if ok and #result.targets == 1 and table.contains(targets[result.interaction] or {}, result.targets[1].id) then
      event:setCostData(self, { to = result.targets[1], name = result.interaction })
      return true
    end
  end,
  on_use = function(self, event, target, p, data)
    local cost, use = event:getCostData(self), data.use
    local _, targets = options(use)
    if not table.contains(targets[cost.name] or {}, cost.to.id) then
      return
    end
    use:removeTarget(table.simpleClone(use.tos))
    local card = Fk:cloneCard(cost.name)
    card.skillName = skill.name
    p.room:useCard { from = use.from, tos = { cost.to }, card = card, extraUse = true }
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_jiezhao-pick"] = "截诏：取消原牌的所有目标，令原使用者视为对所选的一名原目标使用你选择的另一种单目标普通锦囊牌",
}

return skill
