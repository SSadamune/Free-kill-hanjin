local PublicState = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_state"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill { name = "ziqiao__skill_wu078_1" }

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return target == player and player.phase == Player.Start
      and SP.present(player) and player:hasSkill(skill.name)
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local targets = room:getPresentPlayers()
    if #targets == 0 then return false end
    local tos = room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu078_1-choose",
      cancelable = true,
    })
    if tos and #tos > 0 then
      event:setCostData(self, { tos = tos })
      return true
    end
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local to = (event:getCostData(self) or {}).tos and event:getCostData(self).tos[1]
    if not to or not SP.present(to) then return end
    SP.clearRunweiFromOwner(room, player)
    local owners = table.simpleClone(to:getTableMark(SP.RUNWEI_OWNERS))
    table.insertIfNeed(owners, player.id)
    PublicState.setPlayerMark(room, to, SP.RUNWEI_OWNERS, owners)
    SP.syncRunwei(room)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu078_1-choose"] = "润微：你可以选择一名角色，直到你下回合开始其可动用你的国战标记",
}

return skill
