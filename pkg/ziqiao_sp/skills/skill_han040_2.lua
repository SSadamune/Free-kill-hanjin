-- HAN040 何皇后 · 戚乱
-- 每回合结束时，你可以摸等同本回合死亡角色数的牌，其中每有一名角色是你杀死的，你多摸两张牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han040_2",
}
skill.ziqiaoImplemented = true

local function qiluanDrawNum(player)
  local count = 0
  player.room.logic:getEventsOfScope(GameEvent.Death, 999, function(e)
    if not e.interrupted and e.data then
      count = count + 1
      if e.data.killer == player then
        count = count + 2
      end
    end
    return false
  end, Player.HistoryTurn)
  return count
end

skill:addEffect(fk.TurnEnd, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and qiluanDrawNum(player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local n = qiluanDrawNum(player)
    if n <= 0 then return false end
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han040_2-invoke:::" .. n,
    })
  end,
  on_use = function(self, event, target, player, data)
    local n = qiluanDrawNum(player)
    if n > 0 and SP.present(player) then
      player:drawCards(n, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han040_2-invoke"] = "戚乱：你可以摸 %arg 张牌",
}

return skill
