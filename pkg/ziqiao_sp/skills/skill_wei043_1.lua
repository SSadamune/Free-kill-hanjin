-- WEI043 陈琳 · 臧否
-- 其他角色使用伤害牌后，若你于此牌结算中失去过手牌或受到过伤害，
-- 你可以令一名没有手牌的角色摸两张牌或失去1点体力。
local JinAdapt = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei043_1",
}
skill.ziqiaoImplemented = true

local function lostHandDuringUse(room, player)
  local useEvent = room.logic:getCurrentEvent():findParent(GameEvent.UseCard, true)
  if not useEvent then return false end
  local found = useEvent:searchEvents(GameEvent.MoveCards, 1, function(e)
    for _, move in ipairs(e.data or {}) do
      if move.from == player then
        local stayInHand = move.to == player and move.toArea == Card.PlayerHand
        if not stayInHand then
          for _, info in ipairs(move.moveInfo or {}) do
            if info.fromArea == Card.PlayerHand then
              return true
            end
          end
        end
      end
    end
    return false
  end)
  return found ~= nil and #found > 0
end

local function zeroHandTargets(room)
  return table.filter(room:getPresentPlayers(), function(p)
    return p:isKongcheng()
  end)
end

skill:addEffect(fk.CardUseFinished, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if target == player or not player:hasSkill(skill.name) or not SP.present(player) then
      return false
    end
    if data == nil or not JinAdapt.isDamageCard(data.card) then return false end
    local damaged = data.damageDealt ~= nil and (data.damageDealt[player] or 0) > 0
    if not damaged and not lostHandDuringUse(player.room, player) then
      return false
    end
    return #zeroHandTargets(player.room) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local targets = zeroHandTargets(room)
    if #targets == 0 then return false end
    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = 1,
      targets = targets,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_wei043_1-choose",
    })
    if chosen and #chosen == 1 then
      event:setCostData(self, { to = chosen[1] })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local to = (event:getCostData(self) or {}).to
    if not to or not SP.present(to) then return end
    local choice = room:askToChoice(player, {
      choices = { "ziqiao_sp_zangpi_draw", "ziqiao_sp_zangpi_losehp" },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei043_1-mode:" .. to.id,
    })
    if choice == "ziqiao_sp_zangpi_draw" then
      to:drawCards(2, skill.name)
    elseif choice == "ziqiao_sp_zangpi_losehp" then
      room:loseHp(to, 1, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei043_1-choose"] = "臧否：你可以选择一名没有手牌的角色，令其摸两张牌或失去1点体力",
  ["#ziqiao__skill_wei043_1-mode"] = "臧否：选择令 %src 执行的效果",
  ["ziqiao_sp_zangpi_draw"] = "摸两张牌",
  ["ziqiao_sp_zangpi_losehp"] = "失去1点体力",
}

return skill
