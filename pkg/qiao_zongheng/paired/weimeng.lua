local Z = require "packages.qiao.pkg.qiao_zongheng.manoeuvre"
return function(variant)
  return Z.active("qiao__skill_shu074_2", variant, {
    available = function(p) return (variant and p.maxHp or p.hp) > 0 end,
    target = function(p, to) return not to:isKongcheng() end,
    resolve = function(room, p, to, name)
      local cap = math.min(variant and p.maxHp or p.hp, to:getHandcardNum())
      if cap < 1 then return end
      local cards = room:askToChooseCards(p, {
        target = to, flag = "h", min = 1, max = cap, skill_name = name,
        prompt = "#qiao_weimeng-take::" .. to.id .. ":" .. name .. ":" .. cap,
      })
      local before = room.logic.current_event_id
      room:obtainCard(p, cards, false, fk.ReasonPrey, p, name)
      -- 得牌后触发的其他技能可能立刻移走牌，以移动事件事实确定交还张数。
      local taken = {}
      room.logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
        for _, move in ipairs(e.data) do
          if move.to == p and move.from == to and move.toArea == Card.PlayerHand and move.skillName == name then
            for _, info in ipairs(move.moveInfo) do
              if table.contains(cards, info.cardId) then table.insertIfNeed(taken, info.cardId) end
            end
          end
        end
        return #taken > 0
      end, before)
      if #taken == 0 then return end
      Z.give(room, p, to, "he", #taken, name)
      if not variant then Z.offer(room, p, { to }, name) end
    end,
  })
end
