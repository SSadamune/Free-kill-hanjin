-- WU015B 张纮 · 说善
-- 出牌阶段限一次，你可以与一名角色拼点：没赢的角色摸牌至与赢的角色相同（至多摸至五张），
-- 若摸牌数为0则改为回复1点体力。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu015b_1",
}
skill.ziqiaoImplemented = true

skill:addEffect("active", {
  anim_type = "support",
  prompt = "#ziqiao__skill_wu015b_1-prompt",
  max_phase_use_time = 1,
  card_num = 0,
  target_num = 1,
  card_filter = Util.FalseFunc,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and to_select ~= player
      and to_select:isAlive() and not to_select:isRemoved()
      and player:canPindian(to_select)
  end,
  can_use = function(self, player)
    local room = Fk:currentRoom()
    if room == nil or player:isKongcheng() or player:usedSkillTimes(skill.name, Player.HistoryPhase) > 0 then
      return false
    end
    return table.find(room:getPresentPlayers(), function(other)
      return other ~= player and player:canPindian(other)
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
      if not SP.present(loser) then return end
      local cap = math.min(5, winner:getHandcardNum())
      local drawNum = math.max(0, cap - loser:getHandcardNum())
      if drawNum > 0 then
        loser:drawCards(drawNum, skill.name)
      elseif loser:isWounded() then
        room:recover {
          who = loser,
          num = 1,
          recoverBy = player,
          skillName = skill.name,
        }
      end
    else
      -- 双方平点：双方均为没赢者且应摸 0 张，按行动顺序各回复 1 点体力。
      local both = { player, target }
      room:sortByAction(both)
      for _, who in ipairs(both) do
        if SP.present(who) and who:isWounded() then
          room:recover {
            who = who,
            num = 1,
            recoverBy = player,
            skillName = skill.name,
          }
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu015b_1-prompt"] = "说善：与一名角色拼点，没赢者摸牌至与赢家相同（至多五张），摸0张则回1体力",
}

return skill
