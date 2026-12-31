-- HAN015 卢植 · 修体
--
-- 副将技。结束阶段，令至多X名角色摸牌至各自体力上限；X为本回合不同明置
-- 武将牌数。以明置事件中实际的将牌名按回合去重，同一张牌重复明置不增加X。
local H = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_history"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han015_3",
  tags = { Skill.DeputyPlace },
}
skill.ziqiaoImplemented = true

local function revealedCount(room)
  return H.count(room)
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return target == player and not player.dead and player:hasSkill(skill.name)
      and data ~= nil and data.phase == Player.Finish and revealedCount(player.room) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local x = revealedCount(room)
    local targets = table.filter(room:getPresentPlayers(), function(p)
      return p:isAlive() and not p:isRemoved()
    end)
    if #targets == 0 or x <= 0 then return false end
    local max = math.min(x, #targets)
    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = max,
      targets = targets,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han015_3-target:::" .. max,
      cancelable = true,
    })
    if not chosen or #chosen == 0 or #chosen > max then return false end
    local seen = {}
    for _, to in ipairs(chosen) do
      if seen[to] or not table.contains(targets, to) then return false end
      seen[to] = true
    end
    event:setCostData(self, { tos = chosen })
    return true
  end,
  on_use = function(self, event, target, player, data)
    for _, to in ipairs(event:getCostData(self).tos) do
      if to:isAlive() and not to:isRemoved() then
        local need = to.maxHp - #to:getCardIds(Player.Hand)
        if need > 0 then to:drawCards(need, skill.name) end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_han015_3"] = "修体",
  [":ziqiao__skill_han015_3"] = "副将技，结束阶段，你可以令至多X名角色摸牌至体力上限（X为本回合明置的武将牌数）。",
  ["#ziqiao__skill_han015_3-target"] = "修体：选择至多 %arg 名角色",
}

return skill
