local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
local M = {
  source = "ziqiao__skill_em_qun004_1", shizi = "ziqiao__skill_em_qun004_2",
  entry = "ziqiao__bafang_convert", restricted = "ziqiao_bafang_damage_only-turn",
  results = { "ziqiao__fire_attack", "ziqiao__fight_together", "ziqiao__threaten_emperor" },
}
function M.eligible(p)
  return p and not p.dead and not p:isRemoved() and p.kingdom == "qun"
    and table.find(Fk:currentRoom():getPresentPlayers(), function(owner)
      return owner:hasShownSkill(M.source)
    end) ~= nil
end
function M.marked(p, id)
  local card = Fk:getCardById(id)
  return Cards.hasAllianceMark(card) or Cards.isHeji(card)
    or (card.type == Card.TypeEquip and table.contains(p:getCardIds("h"), id) and p:hasShownSkill(M.shizi))
end
function M.canAlly(p, to)
  return p ~= to and to.kingdom == "qun" and not to.dead and not to:isRemoved() and M.eligible(p)
end
-- 引擎 drawCards 返回请求移动的牌。检查已结算的移动，可区别改投、少摸及得牌后立即移走。
function M.received(room, p, candidates, reason, after, from)
  local received = {}
  room.logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
    for _, move in ipairs(e.data) do
      if move.to == p and move.toArea == Card.PlayerHand and move.skillName == "ziqiao__alliance"
        and move.moveReason == reason and (not from or from == move.from) then
        for _, info in ipairs(move.moveInfo) do
          if table.contains(candidates, info.cardId) then table.insertIfNeed(received, info.cardId) end
        end
      end
    end
    return #received == #candidates
  end, after)
  return #received
end
function M.lostWeapon(room, giver, id, after)
  return #room.logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
    return table.find(e.data, function(move)
      return move.from == giver and move.to ~= giver and move.skillName == "ziqiao__alliance"
        and table.find(move.moveInfo, function(info) return info.cardId == id end)
    end) ~= nil
  end, after) > 0
end
function M.sync(room)
  for _, p in ipairs(room.players) do
    local want = M.eligible(p)
    if want and not p:hasSkill(M.entry, true, true) then
      room:handleAddLoseSkills(p, M.entry, M.source, false, true)
    elseif not want and p:hasSkill(M.entry, true, true) then
      room:handleAddLoseSkills(p, "-" .. M.entry, M.source, false, true)
    end
  end
end
return M
