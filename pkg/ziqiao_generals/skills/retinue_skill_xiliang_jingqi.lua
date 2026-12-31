local skill = fk.CreateSkill {
  name = "ziqiao__retinue_skill_xiliang_jingqi",
}
skill.ziqiaoImplemented = true

local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local payment = {min_num = 1, max_num = 1, discard_mode = "cost", include_equip = true,
  skill_name = skill.name, cancelable = false}

local function triggerEach(self, event, target, player, data)
  if #R.instancesForSkill(player, skill.name) == 0 then
    return self:doCost(event, target, player, data)
  end
  return R.triggerEach(self, event, target, player, data)
end

Fk:loadTranslationTable {
  ["ziqiao__retinue_skill_xiliang_jingqi"] = "西凉精骑",
  [":ziqiao__retinue_skill_xiliang_jingqi"] = "结束阶段，你可以使用一张【杀】；当你使用【杀】指定攻击范围内没有你的角色为目标后，你可以令其弃置一张牌。",
  ["#ziqiao__retinue_skill_xiliang_jingqi-use"] = "西凉精骑：选择一张【杀】及其目标",
  ["#ziqiao__retinue_skill_xiliang_jingqi-discard"] = "西凉精骑：令%src弃置一张牌",
}

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "offensive",
  on_trigger = triggerEach,
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and player.phase == Player.Finish
  end,
  on_cost = function(self, event, target, player, data)
    local use = C.askToUseCard(player.room, player, {
      names = C.concreteNames("slash"),
      pattern = "slash",
      skill_name = skill.name,
      prompt = "#ziqiao__retinue_skill_xiliang_jingqi-use",
      cancelable = true,
      extra_data = { ziqiao_trigger_use = true },
    })
    if use == nil or use.card == nil then return false end
    event:setCostData(self, { use = use })
    return true
  end,
  on_use = function(self, event, target, player, data)
    C.useCard(player.room, player, event:getCostData(self).use)
  end,
})

local function canAffect(player, to, card)
  return card ~= nil and card.trueName == "slash" and to ~= nil and to ~= player and not to:inMyAttackRange(player)
end
skill.ziqiaoTargetPreview = canAffect

skill:addEffect(fk.TargetSpecified, {
  on_trigger = triggerEach,
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and canAffect(player, data.to, data.card) and Discard.check(data.to, payment).executable
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__retinue_skill_xiliang_jingqi-discard:" .. data.to.id,
    })
  end,
  on_use = function(self, event, target, player, data)
    local to = data.to
    if to == nil or to.dead then return end
    local request = table.simpleClone(payment)
    request.prompt = "#ziqiao__retinue_skill_xiliang_jingqi-discard:" .. player.id
    player.room:askToDiscard(to, request)
  end,
})

return skill
