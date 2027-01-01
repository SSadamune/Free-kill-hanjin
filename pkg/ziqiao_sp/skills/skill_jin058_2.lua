local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill { name = "ziqiao__skill_jin058_2" }

local function hasLimengPair(room)
  local present = room:getPresentPlayers()
  for i = 1, #present do
    for j = i + 1, #present do
      if SP.areLimengPair(room, present[i], present[j]) then
        return true
      end
    end
  end
  return false
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or player.phase ~= Player.Finish
      or not SP.present(player) or not player:hasSkill(skill.name) then
      return false
    end
    return hasLimengPair(player.room)
      and (not player:isKongcheng() or SharedDiscard.check(player, SP.LIMENG_COST).executable)
  end,
  on_cost = function(self, event, target, player, data)
    local ok, dat = player.room:askToUseActiveSkill(player, {
      skill_name = "#ziqiao__skill_jin058_2_select",
      prompt = "#ziqiao__skill_jin058_2-ask",
      cancelable = true,
      extra_data = { skillName = skill.name },
    })
    if ok and dat and #(dat.cards or {}) == 1 and #(dat.targets or {}) == 2
      and SharedDiscard.canPay(player, dat.cards, SP.LIMENG_COST)
      and SP.areLimengPair(player.room, dat.targets[1], dat.targets[2]) then
      event:setCostData(self, { cards = dat.cards, tos = dat.targets })
      return true
    end
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local cards = cost.cards or {}
    local tos = cost.tos or {}
    if #tos ~= 2 or not SP.areLimengPair(room, tos[1], tos[2]) then return end
    if not SharedDiscard.payDiscardCost(player, cards, SP.LIMENG_COST) then return end
    local t1, t2 = tos[1], tos[2]
    if SP.present(t1) and SP.present(t2) then
      room:damage {
        from = t1,
        to = t2,
        damage = 1,
        skillName = skill.name,
      }
    end
    if SP.present(t1) and SP.present(t2) then
      room:damage {
        from = t2,
        to = t1,
        damage = 1,
        skillName = skill.name,
      }
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin058_2-ask"] = "离梦：弃置一张非基本牌并选择同势力两名拥有相互珠联璧合武将牌的角色，令其依次互伤",
}

return skill
