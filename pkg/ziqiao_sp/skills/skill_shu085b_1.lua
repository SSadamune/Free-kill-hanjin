local H = require "packages.hegemony.util"
local BattleRoyal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu085b_1",
  tags = { Skill.Compulsory },
}

local function hasRemovableDeputy(player)
  local dep = Exchange.actualGeneral(player, true)
  return dep ~= nil and dep ~= ""
    and not Exchange.isSoldier(dep)
    and not Exchange.isLordPosition(player, true)
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player.phase == Player.Finish
      and SP.present(player) and player:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local drawNum = math.min(5, player.maxHp) - player:getHandcardNum()
    if drawNum > 0 then
      player:drawCards(drawNum, skill.name)
    end
    if not SP.present(player) then return end

    if not BattleRoyal.inBattleRoyal(room, player) then
      BattleRoyal.syncPersonal(room, player, SP.JUETU_BR_KEY, true)
    elseif hasRemovableDeputy(player) then
      H.removeGeneral(player, true)
    else
      local duel = Fk:cloneCard("ziqiao__duel")
      duel.skillName = skill.name
      if player:prohibitUse(duel) then return end
      local legal = table.filter(room:getOtherPlayers(player), function(p)
        return SP.present(p) and player:canUseTo(duel, p, { bypass_times = true })
      end)
      if #legal == 0 then return end
      local tos = room:askToChoosePlayers(player, {
        targets = legal,
        min_num = 1,
        max_num = 1,
        skill_name = skill.name,
        prompt = "#ziqiao__skill_shu085b_1-duel",
        cancelable = false,
      })
      local to = (tos and tos[1]) or legal[1]
      room:useCard {
        from = player,
        tos = { to },
        card = duel,
        extraUse = true,
      }
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu085b_1-duel"] = "绝途：选择一名其他角色，视为对其使用【决斗】",
}

return skill
