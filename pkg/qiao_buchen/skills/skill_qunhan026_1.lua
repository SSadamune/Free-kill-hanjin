local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"
local skill = fk.CreateSkill { name = "qiao__skill_qunhan026_1" }
skill.qiaoImplemented = true

local function adjacent(p, to)
  local card = M.card("slash", skill.name)
  local list = {}
  for _, other in ipairs({ to:getNextAlive(), to:getLastAlive() }) do
    if other ~= p and not p:prohibitUse(card) and not p:isProhibited(other, card) then
      table.insertIfNeed(list, other)
    end
  end
  return list
end
skill:addEffect(fk.Damage, {
  can_trigger = function(self, event, target, p, data)
    if
      target ~= p
      or not p:hasSkill(skill.name)
      or not M.present(data.to)
      or not data.card
      or data.card.trueName ~= "slash"
      or data.chain
    then
      return false
    end
    local use = p.room.logic:getCurrentEvent():findParent(GameEvent.UseCard)
    return use
      and use.data.from == p
      and use.data.card == data.card
      and use.data:isOnlyTarget(data.to)
      and (not data.to:isNude() or #adjacent(p, data.to) > 0)
  end,
  on_use = function(self, event, target, p, data)
    local to = data.to
    local choices = {}
    local list = adjacent(p, to)
    if not to:isNude() then
      table.insert(choices, "qiao_zhusai_take")
    end
    if #list > 0 then
      table.insert(choices, "qiao_zhusai_attack")
    end
    local choice = #choices == 1 and choices[1] or p.room:askToChoice(
      to,
      { choices = choices, skill_name = skill.name }
    )
    if choice == "qiao_zhusai_take" then
      require("packages.qiao.pkg.qiao_buchen.util").take(p, to, skill.name)
    else
      local victim = M.choose(p, list, skill.name, "#qiao_zhusai-target", true)
      if victim then
        C.useVirtualCard(p.room, p, "qiao__slash", nil, { victim }, skill.name, true, nil, C.explicit({}))
      end
    end
  end,
})
Fk:loadTranslationTable {
  qiao_zhusai_take = "令其获得你一张牌",
  qiao_zhusai_attack = "令其对与你相邻的角色使用【杀】",
}

return skill
