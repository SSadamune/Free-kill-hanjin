-- JIN015 石苞 · 前驱
--
-- 规则基线：docs/rules/generals/jin015-shibao.md、docs/rules/adaptation.md、
-- rulebook/terms/description-terms/and.md。
-- 与你势力相同的角色（含自己）准备阶段，你可以使用一张无距离限制的【杀】。
-- 真实发动走 TriggerSkill 的 on_cost/on_use 与 room:useSkill；取消选择不产生
-- Slash 使用事件，也不以 refresh 代替技能来源。用牌入口允许合法转化，不凭空
-- 生成杀；本次使用附加〈助战→弃置目标角色装备区里的一张牌〉。完整用牌结束后
-- 若此【杀】真实造成伤害，“当前回合角色获得此杀并摸一张牌”按“并”处理：只有
-- 仍能取得实体材料时才执行获得并摸牌，不能凭空创建材料或单方面摸牌。
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_basic"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin015_1",
}
skill.ziqiaoImplemented = true

local MARK = "ziqiao_skill_jin015_1"
local ENTRY_ID = "ziqiao__skill_jin015_1_support"
local function hasPossibleUser(player)
  if player == nil or player.dead then return false end
  if #player:getCardIds("he") == 0 then return false end
  return table.find(player.room:getPresentPlayers(), function(p)
    return p ~= player and not p.dead and not p:isRemoved()
  end) ~= nil
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "offensive",
  global = true,
  can_trigger = function(self, event, target, player, data)
    return target ~= nil and target.phase == Player.Start
      and not player.dead and player:hasSkill(skill.name)
      and not target.dead and B.sameKingdom(target, player)
      and hasPossibleUser(player)
  end,
  on_cost = function(self, event, target, player, data)
    local use = C.askToUseCard(player.room, player, {
      names = C.concreteNames("slash"),
      pattern = "slash",
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin015_1-use",
      cancelable = true,
      extra_data = { ziqiao_trigger_use = true },
      policy = C.bypassDistance(),
    })
    if use == nil then return false end
    event:setCostData(self, { use = use })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local use = event:getCostData(self).use
    A.addEntry(use, {
      id = ENTRY_ID,
      condition = "zhuzhan",
      effect = "discard_target_equip",
    })
    use.extra_data[MARK] = true
    C.useCard(player.room, player, use, C.bypassDistance())
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_jin015_1"] = "前驱",
  ["#ziqiao__skill_jin015_1-use"] = "前驱：选择一张【杀】及其目标（无距离限制）",
}

return skill
