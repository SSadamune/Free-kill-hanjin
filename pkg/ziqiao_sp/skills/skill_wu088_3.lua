-- WU088 周夷 · 兴火
-- 你死亡时，你可以令一名其他角色本局造成的火焰伤害+1。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu088_3",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.Death, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not player:hasSkill(skill.name, false, true) then return false end
    return table.find(player.room:getPresentPlayers(), function(other)
      return other ~= player
    end) ~= nil
  end,
  on_cost = function(self, event, target, player, data)
    local targets = table.filter(player.room:getPresentPlayers(), function(other)
      return other ~= player
    end)
    local chosen = player.room:askToChoosePlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_wu088_3-choose",
    })
    local to = chosen and chosen[1]
    if not to then return false end
    event:setCostData(self, { tos = { to } })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local to = (event:getCostData(self) or {}).tos and event:getCostData(self).tos[1]
    if to and SP.present(to) then
      player.room:addPlayerMark(to, SP.XINGHUO_MARK, 1)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu088_3-choose"] = "兴火：你可以令一名其他角色本局造成的火焰伤害+1",
}

return skill
