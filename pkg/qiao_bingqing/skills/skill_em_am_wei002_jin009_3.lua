local S = require "packages.qiao.pkg.qiao_bingqing.fa_simayi"
local skill = fk.CreateSkill { name = "qiao__skill_em_am_wei002_jin009_3" }
skill.qiaoImplemented = true
skill:addEffect(fk.TurnEnd, {
  can_trigger = function(self, event, target, p)
    return target ~= p and p:hasSkill(skill.name) and S.limit(p) > 0
      and #p.room.logic:getEventsOfScope(GameEvent.Death, 1, Util.TrueFunc, Player.HistoryTurn) > 0
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    room:addPlayerMark(p, S.decrease)
    S.refresh(room, p)
    local cards = table.simpleClone(room.discard_pile)
    for _, other in ipairs(room:getPresentPlayers()) do table.insertTable(cards, other:getCardIds("ej")) end
    local id = table.find(cards, function(c) return Fk:getCardById(c).name == "qiao__xuwang_zhimian" end)
    if id and not table.contains(p:getCardIds("e"), id) and p:canMoveCardIntoEquip(id, true) then
      room:moveCardIntoEquip(p, id, skill.name, true, p)
    end
    if not p.dead then p:gainAnExtraTurn(true, skill.name) end
  end,
})
return skill
