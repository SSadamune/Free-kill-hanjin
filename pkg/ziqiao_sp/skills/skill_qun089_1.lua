-- QUN089 吕玲绮 · 戟舞
-- 你使用【杀】可以多指定至多两个目标。若如此做，目标角色需要使用【闪】响应时，
-- 其可以令其余目标选择是否打出一张【闪】（视为由其使用之）。
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun089_1",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.AfterCardTargetDeclared, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and SP.present(player) and player:hasSkill(skill.name)
      and data ~= nil and data.card ~= nil and data.card.trueName == "slash"
      and #ExtraTargets.candidates(player.room, data) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local candidates = ExtraTargets.candidates(room, data)
    if #candidates == 0 then return false end
    local chosen = room:askToChoosePlayers(player, {
      targets = candidates,
      min_num = 1,
      max_num = math.min(2, #candidates),
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_qun089_1-extra",
    })
    if chosen and #chosen > 0 then
      room:sortByAction(chosen)
      event:setCostData(self, { tos = chosen })
      return true
    end
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local added = false
    for _, to in ipairs(cost.tos or {}) do
      if ExtraTargets.isCandidate(room, data, to) then
        data:addTarget(to)
        added = true
      end
    end
    if added then
      data.extra_data = data.extra_data or {}
      data.extra_data.ziqiao_jiwu_active = true
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun089_1-extra"] = "戟舞：你可以为此【杀】多指定至多两个目标",
  ["#ziqiao__skill_qun089_1-help"] = "戟舞：是否令此【杀】其余目标依次选择是否为你打出一张【闪】？",
  ["#ziqiao__skill_qun089_1-jink"] = "戟舞：你可以打出一张【闪】，视为由 %src 使用",
}

return skill
