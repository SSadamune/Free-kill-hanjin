local skill = fk.CreateSkill {
  name = "ziqiao__retinue_skill_xiangbing",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"

local function triggerEach(self, event, target, player, data)
  if #R.instancesForSkill(player, skill.name) == 0 then
    return self:doCost(event, target, player, data)
  end
  -- 前一份翼从结算后，原目标可能已经死亡或移出游戏。
  return R.triggerEach(self, event, target, player, data, function()
    return self:triggerable(event, target, player, data)
  end)
end

Fk:loadTranslationTable {
  ["ziqiao__retinue_skill_xiangbing"] = "象兵",
  [":ziqiao__retinue_skill_xiangbing"] = "锁定技，当你使用【杀】后，你视为对受到此【杀】伤害的目标角色使用一张【南蛮入侵】；当你受到火焰伤害后，你视为对所有相邻角色使用一张【杀】。",
}

-- 两种视为使用均由技能指定目标，不套用普通【杀】的攻击范围。
local function targets(player, name, data)
  if player.dead or player:isRemoved() then return {} end
  local card = Fk:cloneCard(name)
  card.skillName = skill.name
  if player:prohibitUse(card) then return {} end
  local tos = {}
  local function add(to)
    if to ~= player and to:isAlive() and not to:isRemoved() and not player:isProhibited(to, card) then
      table.insertIfNeed(tos, to)
    end
  end
  if name == "ziqiao__savage_assault" then
    for _, to in ipairs(data.tos or {}) do
      if (data.damageDealt[to] or 0) > 0 then add(to) end
    end
  else
    add(player:getLastAlive())
    add(player:getNextAlive())
  end
  return tos
end

local function useOnTargets(player, name, data, extra)
  local tos = targets(player, name, data)
  if #tos == 0 then return end
  C.useVirtualCard(player.room, player, name, nil, tos, skill.name, extra, nil,
    C.explicit({ other_roles = true }, { names = { name }, min_targets = #tos, max_targets = #tos }))
end

skill:addEffect(fk.CardUseFinished, {
  on_trigger = triggerEach,
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) then return false end
    return data.card ~= nil and data.card.trueName == "slash" and data.damageDealt ~= nil
      and #targets(player, "ziqiao__savage_assault", data) > 0
  end,
  on_use = function(self, event, target, player, data)
    useOnTargets(player, "ziqiao__savage_assault", data, true)
  end,
})

-- 受到火焰伤害后，按座次取相邻合法角色，一次多目标视为杀，不因攻击范围丢目标。
skill:addEffect(fk.Damaged, {
  on_trigger = triggerEach,
  can_trigger = function(self, event, target, player, data)
    return data.to == player and data.damageType == fk.FireDamage and player:hasSkill(skill.name)
      and #targets(player, "ziqiao__slash", data) > 0
  end,
  on_use = function(self, event, target, player, data)
    useOnTargets(player, "ziqiao__slash", data)
  end,
})

return skill
