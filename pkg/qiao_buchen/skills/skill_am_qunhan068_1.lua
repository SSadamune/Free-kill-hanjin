local skill = fk.CreateSkill { name = "qiao__skill_am_qunhan068_1" }
skill.qiaoImplemented = true
local E = require "packages.qiao.pkg.qiao_mode.rules.extra_targets"
local S = require "packages.qiao.pkg.qiao_mode.rules.trigger_selection"
local B = require "packages.qiao.pkg.qiao_buchen.util"
local function near(player, list)
  return table.filter(list, function(to) return to ~= player and player:distanceTo(to) <= 1 end)
end
skill:addEffect(fk.AfterCardTargetDeclared, {
  can_trigger = function(self, event, target, player, data)
    return player == target and player:hasSkill(skill.name) and #data.tos > 0
      and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local add = near(player, E.candidates(room, data))
    local remove = near(player, data.tos)
    local choices = {}
    if #add > 0 then table.insert(choices, "qiao_jianmu_add") end
    if #remove > 0 then table.insert(choices, "qiao_jianmu_remove") end
    local choice = S.askOption(room, player, { choices = choices, all_choices = {"qiao_jianmu_add", "qiao_jianmu_remove"},
      buttons = true, skill_name = skill.name })
    if not choice then return false end
    local targets = choice == "qiao_jianmu_add" and add or remove
    local tos = room:askToChoosePlayers(player, {
      targets = targets, min_num = 1, max_num = #targets,
      skill_name = skill.name, cancelable = true,
      prompt = choice == "qiao_jianmu_add" and "#qiao_jianmu-add" or "#qiao_jianmu-remove",
    })
    if #tos == 0 then return false end
    event:setCostData(self, { choice = choice, tos = tos })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local cost, room = event:getCostData(self), player.room
    for _, to in ipairs(cost.tos) do
      if cost.choice == "qiao_jianmu_remove" then
        if data:removeTarget(to) then B.take(player, to, skill.name) end
      elseif E.isCandidate(room, data, to) then
        local rule = E.ruleFor(data.card)
        local subs = rule and rule.sub_candidates and E.subCandidates(room, data, to)
        if subs and #subs > 0 then
          local sub = E.askSubTarget(room, player, data.card, to, {
            targets = subs, skill_name = skill.name, cancelable = false, prompt = "#qiao_jianmu-sub::" .. to.id,
          })
          if sub then data:addTarget(to, {sub}) end
        elseif not subs or rule.allow_no_sub then
          data:addTarget(to)
        end
      end
    end
  end,
})
Fk:loadTranslationTable { qiao_jianmu_add = "追加目标", qiao_jianmu_remove = "取消目标并获得牌" }

return skill
