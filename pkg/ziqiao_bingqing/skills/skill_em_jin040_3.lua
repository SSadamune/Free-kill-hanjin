local J = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_jin040"
local skill = fk.CreateSkill { name = J.lijie, tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local draw, consecutive = "ziqiao_lijie_draw-turn", "ziqiao_lijie_uses-turn"
local function actorFor(lord)
  local actor = lord.room.current
  if lord:hasShownSkill(skill.name) and actor and actor ~= lord and not actor.dead and not actor:isRemoved()
    and actor.kingdom == "jin" and actor.phase ~= Player.NotActive then return actor end
end
-- 在使用时按真实用牌顺序配对。外层牌结算中使用的响应牌可能先结束，
-- 若等到 CardUseFinished 才计数，会把已经被外层牌打断的两张错算为一对。
skill:addEffect(fk.CardUsing, {
  can_refresh = function(self, event, target, lord, data)
    return target == data.from and target == actorFor(lord)
  end,
  on_refresh = function(self, event, actor, lord, data)
    local n = data:hasTarget(lord) and (actor:getMark(consecutive) + 1) or 0
    lord.room:setPlayerMark(actor, consecutive, n % 2)
    if n == 2 then
      data.extra_data = data.extra_data or {}
      data.extra_data.ziqiao_lijie_owner = lord.id
    end
  end,
})
skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, lord, data)
    return (data.extra_data or {}).ziqiao_lijie_owner == lord.id and target == actorFor(lord)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, actor, lord) J.resolve(lord.room, lord, actor) end,
})
skill:addEffect(fk.AfterCardsMove, {
  can_refresh = function(self, event, target, lord) return actorFor(lord) ~= nil end,
  on_refresh = function(self, event, target, lord, data)
    local actor = actorFor(lord)
    local n = 0
    for _, move in ipairs(data) do
      if move.to == actor and move.toArea == Card.PlayerHand and move.moveReason == fk.ReasonDraw then
        n = n + #move.moveInfo
      end
    end
    if n == 0 then return end
    n = n + actor:getMark(draw)
    lord.room:setPlayerMark(actor, draw, n % 5)
    if n >= 5 then event.ziqiaoLijie = { actor = actor, lord = lord, times = n // 5 } end
  end,
  can_trigger = function(self, event, target, lord)
    return event.ziqiaoLijie and event.ziqiaoLijie.lord == lord and actorFor(lord) == event.ziqiaoLijie.actor
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, lord)
    local fact = event.ziqiaoLijie
    event.ziqiaoLijie = nil
    for _ = 1, fact.times do
      if actorFor(lord) ~= fact.actor then break end
      J.resolve(lord.room, lord, fact.actor)
    end
  end,
})
Fk:loadTranslationTable{
  ziqiao_lijie_swap="交换主将",ziqiao_lijie_turn="叠置或平置，然后摸两张牌",
  ["#ziqiao-lijie-choice"]="历劫：选择与 %dest 交换主将，或叠置／平置并摸两张牌",
}
return skill
