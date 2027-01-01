-- QUN019 华雄 · 势斩
-- 出牌阶段限两次，你可以令一名其他角色视为对你使用一张【决斗】。
local CardUseTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun019_1",
}
skill.ziqiaoImplemented = true

local function virtualDuel()
  local card = Fk:cloneCard("ziqiao__duel")
  card.skillName = skill.name
  return card
end

local function canTarget(player, to)
  if to == nil or to == player or not to:isAlive() or to:isRemoved() then return false end
  return to:canUseTo(virtualDuel(), player)
end

skill:addEffect("active", {
  anim_type = "offensive",
  prompt = "#ziqiao__skill_qun019_1-prompt",
  card_num = 0,
  target_num = 1,
  max_phase_use_time = 2,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and canTarget(player, to_select)
  end,
  can_use = function(self, player)
    if not self:withinTimesLimit(player, Player.HistoryPhase) then return false end
    local room = Fk:currentRoom()
    if room == nil then return false end
    return table.find(room:getPresentPlayers(), function(other)
      return canTarget(player, other)
    end) ~= nil
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local target = effect.tos and effect.tos[1]
    if not SP.present(player) or not SP.present(target) or target == player then return end
    CardUseTargets.useVirtualCard(room, target, "ziqiao__duel", nil, { player }, skill.name, true)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun019_1-prompt"] = "势斩：令一名其他角色视为对你使用一张【决斗】",
}

return skill
