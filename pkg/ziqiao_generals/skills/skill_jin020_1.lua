-- JIN020 荀勖 · 应政
-- 与你势力相同的角色回合内限一次，当其使用应变牌后，其可以令你获得此牌，
-- 然后若此牌触发应变，你可以令其变更副将（限一次）。
local H = require "packages.hegemony.util"
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local RemovedTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin020_1",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.CardUseFinished, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    if target == nil or target ~= player.room.current then return false end
    if player.dead or player:isRemoved() or not player:hasSkill(skill.name) then return false end
    if target ~= player and not player:hasShownSkill(skill.name) then return false end
    if player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then return false end
    if not H.compareKingdomWith(target, player) then return false end
    if data == nil or not A.isAdaptationCard(data.card, data) then return false end
    return MarkCards.canObtain(player.room, data.card)
  end,
  on_cost = function(self, event, target, player, data)
    if not player.room:askToSkillInvoke(target, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin020_1-invoke:" .. player.id .. "::" .. data.card:toLogString(),
    }) then return false end
    event:setCostData(self, { ziqiaoInvoker = target.id })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local obtained = MarkCards.obtain(room, player, data.card, { proposer = target, skillName = skill.name })
    if not obtained then return end

    local result = A.getResult(data)
    if result ~= nil and result.triggered == true
      and RemovedTargets.isPresent(player) and RemovedTargets.isPresent(target)
      and Change.canUseSkillChange(room, player, skill.name)
      and #Change.candidates(room, target, true) > 0 then
      if room:askToSkillInvoke(player, {
        skill_name = skill.name,
        prompt = "#ziqiao__skill_jin020_1-change::" .. target.id,
      }) then
        Change.performSkillChangeDeputy(room, target, player, skill.name)
      end
    end
  end,
})

Fk:loadTranslationTable {
  [skill.name] = "应政",
  [":" .. skill.name] = "与你势力相同的角色回合内限一次，当其使用应变牌后，其可以令你获得此牌，然后若此牌触发应变，你可以令其变更副将（限一次）。",
  ["#ziqiao__skill_jin020_1-invoke"] = "应政：是否令 %src 获得 %arg",
  ["#ziqiao__skill_jin020_1-change"] = "应政：此牌触发了应变，是否令 %dest 变更副将",
}

return skill
