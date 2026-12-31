-- WU013 周泰 · 奋激
--
-- 每回合结束时，可以令一名本回合失去过所有手牌的角色摸两张牌，然后周泰失去
-- 1 点体力。是否“失去过所有手牌”由本回合真实的手牌移动历史记录：手牌因使用、
-- 打出、弃置、交给等离开后变为 0 才标记；本来就没有手牌不算。
local Invoke = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.invoke_targets"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu013_2",
}
skill.ziqiaoImplemented = true

local History = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wu_history"

local function candidates(player)
  return table.filter(player.room:getPresentPlayers(), function(p)
    return p:isAlive() and not p:isRemoved() and p:getMark(History.LOST_HAND) > 0
  end)
end

skill:addEffect(fk.TurnEnd, {
  anim_type = "support",
  global = true,
  can_trigger = function(self, event, target, player, data)
    return player ~= nil and not player.dead and player:hasSkill(skill.name)
      and #candidates(player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local tos = candidates(player)
    if #tos == 0 then return false end
    local chosen = Invoke.ask(room, player, {
      targets = tos,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu013_2-target",
      invoke_prompt = "#ziqiao__skill_wu013_2-invoke",
    })
    if #chosen == 0 then return false end
    event:setCostData(self, { tos = chosen })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local chosen = event:getCostData(self).tos
    local to = chosen and chosen[1]
    if to == nil or to.dead or to:isRemoved() then return end
    to:drawCards(2, skill.name)
    if not player.dead then
      room:loseHp(player, 1, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wu013_2"] = "奋激",
  [":ziqiao__skill_wu013_2"] = "每回合结束时，你可以令一名本回合失去过所有手牌的角色摸两张牌，然后你失去1点体力。",
  ["#ziqiao__skill_wu013_2-invoke"] = "奋激：你可以令一名本回合失去过所有手牌的角色摸两张牌",
  ["#ziqiao__skill_wu013_2-target"] = "奋激：选择一名本回合失去过所有手牌的角色",
}

return skill
