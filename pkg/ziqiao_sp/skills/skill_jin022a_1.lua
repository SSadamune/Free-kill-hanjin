-- JIN022A 胡烈 · 弭乱
-- 每回合限一次，当你使用牌指定其他角色为唯一目标时，你可以多指定至多X个目标
-- （X为你与其之中有被满足的应变条件数）。
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin022a_1",
}
skill.ziqiaoImplemented = true

local ROLE_CONDITIONS = { "fujia", "kongchao", "canqu", "gujun" }

local function satisfiedCount(room, from, to)
  local n = 0
  for _, cond in ipairs(ROLE_CONDITIONS) do
    if Adaptation.conditionSatisfied(room, from, cond)
      or Adaptation.conditionSatisfied(room, to, cond) then
      n = n + 1
    end
  end
  return n
end

skill:addEffect(fk.AfterCardTargetDeclared, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name) or not SP.present(player) then
      return false
    end
    if player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then
      return false
    end
    if data == nil or not ExtraTargets.isRoleTargetUse(data) then
      return false
    end
    if not data.tos or #data.tos ~= 1 or data.tos[1] == player then
      return false
    end
    local room = player.room
    return satisfiedCount(room, player, data.tos[1]) > 0
      and #ExtraTargets.candidates(room, data) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local maxAdd = satisfiedCount(room, player, data.tos[1])
    local candidates = ExtraTargets.candidates(room, data)
    if maxAdd <= 0 or #candidates == 0 then return false end

    local rule = ExtraTargets.ruleFor(data.card)
    if rule ~= nil and rule.sub_candidates ~= nil then
      if room:askToSkillInvoke(player, {
        skill_name = skill.name,
        prompt = "#ziqiao__skill_jin022a_1-invoke:::" .. maxAdd,
      }) then
        event:setCostData(self, { maxAdd = maxAdd, stepByStep = true })
        return true
      end
      return false
    end

    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = math.min(maxAdd, #candidates),
      targets = candidates,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_jin022a_1-choose:::" .. maxAdd,
    })
    if chosen and #chosen > 0 then
      room:sortByAction(chosen)
      event:setCostData(self, { tos = chosen })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    if cost.stepByStep then
      for _ = 1, (cost.maxAdd or 0) do
        if not ExtraTargets.addTarget(room, data, {
          skill_name = skill.name,
          prompt = "#ziqiao__skill_jin022a_1-choose:::1",
        }) then
          break
        end
      end
      return
    end
    for _, to in ipairs(cost.tos or {}) do
      if ExtraTargets.isCandidate(room, data, to) then
        data:addTarget(to)
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin022a_1-invoke"] = "弭乱：你可以为这张牌多指定至多 %arg 个目标",
  ["#ziqiao__skill_jin022a_1-choose"] = "弭乱：选择至多 %arg 名额外目标",
}

return skill
