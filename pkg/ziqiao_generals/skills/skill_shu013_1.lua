-- SHU013 刘禅 · 享乐
--
-- 规则基线：docs/rules/standard-generals.md 蜀区 SHU013。
-- 锁定技，当你成为【杀】的目标后，你令使用者选择一项：
--   1. 弃置一张基本牌；2. 此【杀】对你无效。
-- 由使用者选择并由其支付弃牌；没有可弃置的基本牌时只能选择第 2 项。
-- 无效只作用于当前目标，不取消其他目标。
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu013_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local OPT_DISCARD = "#ziqiao__skill_shu013_1-discard"
local OPT_NULLIFY = "#ziqiao__skill_shu013_1-nullify"

local payment = {include_equip = true, pattern = ".|.|.|.|.|basic", skill_name = skill.name}

skill:addEffect(fk.TargetConfirmed, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and not player.dead
      and data.card ~= nil and data.card.trueName == "slash"
      and data.from ~= nil and data.from ~= player and data.from:isAlive()
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local user = data.from
    if user == nil or user.dead then return end

    local canDiscard = Discard.discardableCount(user, payment) > 0
    local choice = Selection.askOption(room, user, {
      choices = canDiscard and { OPT_DISCARD, OPT_NULLIFY } or { OPT_NULLIFY },
      all_choices = { OPT_DISCARD, OPT_NULLIFY },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu013_1-choice:" .. player.id,
      cancelable = false,
    })

    if choice == OPT_DISCARD then
      local ids = room:askToDiscard(user, {
        min_num = 1,
        max_num = 1,
        include_equip = true,
        pattern = payment.pattern,
        skip = true,
        skill_name = skill.name,
        prompt = "#ziqiao__skill_shu013_1-card",
        cancelable = false,
      })
      if ids and #ids == 1 and Discard.payDiscardCost(user, ids, payment) then
        return
      end
    end

    data:setNullified(player)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_shu013_1"] = "享乐",
  [":ziqiao__skill_shu013_1"] = "锁定技，当你成为【杀】的目标后，你令使用者选择一项：1.弃置一张基本牌；2.此【杀】对你无效。",
  ["#ziqiao__skill_shu013_1-choice"] = "享乐：弃置一张基本牌，或令此【杀】对其无效",
  ["#ziqiao__skill_shu013_1-card"] = "享乐：选择一张基本牌弃置",
  [OPT_DISCARD] = "弃置一张基本牌",
  [OPT_NULLIFY] = "此【杀】对其无效",
}

return skill
