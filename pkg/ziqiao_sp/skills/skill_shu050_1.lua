-- SHU050 孙乾 · 说盟
-- 出牌阶段限一次，你可以与一名与你势力不同的角色拼点：
-- 赢的角色视为对没赢的角色使用一张【远交近攻】。
local H = require "packages.hegemony.util"
local CardUseTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu050_1",
}
skill.ziqiaoImplemented = true

skill:addEffect("active", {
  anim_type = "control",
  prompt = "#ziqiao__skill_shu050_1-prompt",
  max_phase_use_time = 1,
  card_num = 0,
  target_num = 1,
  card_filter = Util.FalseFunc,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and to_select ~= player
      and to_select:isAlive() and not to_select:isRemoved()
      and H.compareKingdomWith(player, to_select, true)
      and player:canPindian(to_select)
  end,
  can_use = function(self, player)
    local room = Fk:currentRoom()
    if room == nil or player:isKongcheng() or player:usedSkillTimes(skill.name, Player.HistoryPhase) > 0 then
      return false
    end
    return table.find(room:getPresentPlayers(), function(other)
      return other ~= player and H.compareKingdomWith(player, other, true) and player:canPindian(other)
    end) ~= nil
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local target = effect.tos and effect.tos[1]
    if not SP.present(player) or not SP.present(target) or not player:canPindian(target) then return end
    local pindian = player:pindian({ target }, skill.name)
    local result = pindian and pindian.results and pindian.results[target]
    local winner = result and result.winner
    if winner == player or winner == target then
      local loser = winner == player and target or player
      if SP.present(winner) and SP.present(loser) then
        CardUseTargets.useVirtualCard(room, winner, "ziqiao__befriend_attacking", nil, { loser }, skill.name, true)
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu050_1-prompt"] = "说盟：与一名势力不同的角色拼点，赢家视为对没赢者使用【远交近攻】",
}

return skill
