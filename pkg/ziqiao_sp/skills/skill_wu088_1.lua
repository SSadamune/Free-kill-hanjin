-- WU088 周夷 · 逐寇
-- 当你每回合首次造成伤害后，你可以摸X张牌（X为本回合你使用过的牌数，至多为5）。
local History = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_history"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu088_1",
}
skill.ziqiaoImplemented = true

local function usedCardCountThisTurn(player)
  local byMark = player:getMark(History.USE_COUNT) or 0
  local byEvents = #player.room.logic:getEventsOfScope(GameEvent.UseCard, 999, function(e)
    return not e.interrupted and e.data ~= nil and e.data.from == player
  end, Player.HistoryTurn)
  return math.max(byMark, byEvents)
end

skill:addEffect(fk.Damage, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    if not (target == player and player:hasSkill(skill.name) and SP.present(player)
      and data ~= nil and (data.damage or 0) > 0
      and player:getMark(SP.ZHUKOU_DONE) == 0) then
      return false
    end
    local damages = player.room.logic:getEventsOfScope(GameEvent.Damage, 2, function(e)
      return e.data ~= nil and e.data.from == player and (e.data.damage or 0) > 0
    end, Player.HistoryTurn)
    return #damages <= 1
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local n = math.min(5, usedCardCountThisTurn(player))
    -- 无论放弃还是摸牌，本回合首次伤害机会均已结算，同步隐藏计数标记。
    room:setPlayerMark(player, SP.ZHUKOU_DRAW, n)
    room:setPlayerMark(player, SP.ZHUKOU_DONE, 1)
    if n <= 0 then return false end
    if room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wu088_1-invoke:::" .. n,
    }) then
      event:setCostData(self, { n = n })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local n = (event:getCostData(self) or {}).n or math.min(5, usedCardCountThisTurn(player))
    if n > 0 and SP.present(player) then
      player:drawCards(n, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu088_1-invoke"] = "逐寇：你可以摸 %arg 张牌",
}

return skill
