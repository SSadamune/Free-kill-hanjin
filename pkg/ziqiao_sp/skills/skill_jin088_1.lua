-- JIN088 司马萱 · 齐眉
-- 准备阶段，你可以选择一名其他角色，直到下回合开始：
-- 每回合各限一次，你与其手牌数/体力值变化至与对方相同后，令对方摸一张牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin088_1",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or data == nil or data.phase ~= Player.Start then return false end
    if not player:hasSkill(skill.name) or not SP.present(player) then return false end
    return table.find(player.room:getPresentPlayers(), function(other) return other ~= player end) ~= nil
  end,
  on_cost = function(self, event, target, player, data)
    local targets = table.filter(player.room:getPresentPlayers(), function(other) return other ~= player end)
    local chosen = player.room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_jin088_1-choose",
    })
    local to = chosen and chosen[1]
    if not to then return false end
    event:setCostData(self, { tos = { to } })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local to = (event:getCostData(self) or {}).tos and event:getCostData(self).tos[1]
    if not SP.present(player) or not SP.present(to) then return end
    local oldId = player:getMark(SP.QIMEI_PARTNER)
    if oldId and oldId ~= 0 then
      local old = room:getPlayerById(oldId)
      if old and old:getMark(SP.QIMEI_OWNER) == player.id then
        room:setPlayerMark(old, SP.QIMEI_OWNER, 0)
      end
    end
    room:setPlayerMark(player, SP.QIMEI_PARTNER, to.id)
    room:setPlayerMark(to, SP.QIMEI_OWNER, player.id)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin088_1-choose"] = "齐眉：选择一名其他角色，直到你下回合开始",
}

return skill
