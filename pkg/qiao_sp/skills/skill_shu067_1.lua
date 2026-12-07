-- SHU067 陈到 · 往烈
-- 你每回合使用第一张牌无距离限制。当你于出牌阶段使用【杀】或普通锦囊牌时，
-- 你可以令此牌不能被响应且你此阶段不能再使用手牌。
local PublicState = require "packages.qiao.pkg.qiao_mode.rules.public_state"
local PromptSkip = require "packages.qiao.pkg.qiao_mode.rules.prompt_skip"
local TriggerSelection = require "packages.qiao.pkg.qiao_mode.rules.trigger_selection"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = "qiao__skill_shu067_1",
}
skill.qiaoImplemented = true

PromptSkip.register({
  id = skill.name,
  skill_name = skill.name,
  scope = "phase",
  phase = Player.Play,
  skip_label = "#qiao_prompt_skip_phase",
  resume_title = "#qiao__skill_shu067_1-resume",
  resume_description = "#qiao__skill_shu067_1-resume-desc",
  can_skip = function(player)
    return player ~= nil and player.phase == Player.Play
      and PromptSkip.hasPublicShownSkill(player, skill.name)
      and SP.present(player)
  end,
})

skill:addEffect("targetmod", {
  bypass_distances = function(self, player, card_skill, card, to)
    if player == nil or not player:hasSkill(skill.name) then return false end
    return (player:getMark(SP.TURN_USE_COUNT) or 0) == 0
  end,
})

skill:addEffect(fk.CardUsing, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or player.phase ~= Player.Play or not player:hasSkill(skill.name) then
      return false
    end
    if not SP.present(player) or data == nil or data.card == nil then return false end
    if player:hasShownSkill(skill.name) and PromptSkip.isSkipped(player, skill.name) then
      return false
    end
    return data.card.trueName == "slash" or data.card:isCommonTrick()
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local accepted = room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#qiao__skill_shu067_1-invoke:::" .. data.card:toLogString(),
    })
    if accepted and not player:hasShownSkill(skill.name) then
      TriggerSelection.confirm(room, player)
    end
    return accepted
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    data.disresponsiveList = table.simpleClone(room.players)
    PublicState.setPlayerMark(room, player, SP.WANGLIE_BAN_MARK, 1)
  end,
})

Fk:loadTranslationTable {
  ["#qiao__skill_shu067_1-invoke"] = "往烈：你可以令此 %arg 不能被响应，且你本出牌阶段不能再使用手牌",
  ["#qiao__skill_shu067_1-resume"] = "恢复往烈提示",
  ["#qiao__skill_shu067_1-resume-desc"] = "本阶段已暂停〖往烈〗询问，点击恢复提示。",
}

return skill
