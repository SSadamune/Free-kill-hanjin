local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local S = require "packages.qiao.pkg.qiao_bingqing.nu"
local skill = fk.CreateSkill { name = "qiao__skill_wu048_1" }
local payment = {include_equip = true, skill_name = skill.name}
skill:addEffect("active", {
  include_equip = true, expand_pile = Discard.discardSkillPile,
  card_num = 1, target_num = 1, max_phase_use_time = 1,
  card_filter = function(self, p, id, selected)
    return #selected == 0 and table.contains(Discard.discardableCards(p, payment), id)
  end,
  target_filter = function(self, p, to, selected) return #selected == 0 and to ~= p and S.present(to) and not to:isNude() end,
  on_use = function(self, room, effect)
    local p, to, first = effect.from, effect.tos[1], effect.cards[1]
    if #effect.cards ~= 1 or not S.present(to) or to == p or not Discard.canPay(p, effect.cards, payment) then return end
    local second = room:askToChooseCard(p, { target = to, flag = "he", skill_name = skill.name,
      prompt = "#qiao_shanji-discard::" .. to.id })
    local before = to:inMyAttackRange(p)
    local parent, eventId = room.logic:getCurrentEvent(), room.logic.current_event_id
    if not Discard.discardSelfAndOther(p, first, to, second, payment) then return end
    if not S.present(p) then return end
    local discard = parent:searchEvents(GameEvent.MoveCards, 1, function(e)
      return e.id > eventId and e.parent == parent and table.find(e.data, function(move) return move.skillName == skill.name end)
    end)[1]
    if not discard or discard.interrupted then return end
    local discardedJink = table.find(discard.data, function(move)
      return move.skillName == skill.name and move.moveReason == fk.ReasonDiscard and move.toArea == Card.DiscardPile
        and table.find(move.moveInfo, function(info) return info.beforeCard.trueName == "jink" end)
    end)
    if not discardedJink and not (before and not to:inMyAttackRange(p)) then return end
    local available = {}
    room.logic:getEventsOfScope(GameEvent.MoveCards, 1, function(e)
      for _, m in ipairs(e.data) do
        if m.from == to then
          for _, info in ipairs(m.moveInfo) do
            if (info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip) and room:getCardArea(info.cardId) == Card.DiscardPile then
              table.insertIfNeed(available, info.cardId)
            end
          end
        end
      end
      return false
    end, Player.HistoryTurn)
    if #available > 0 then
      local chosen = room:askToChooseCard(p, { target = p, flag = { card_data = {{ "$DiscardPile", available }} }, skill_name = skill.name,
        prompt = "#qiao_shanji-obtain::" .. to.id })
      if table.contains(available, chosen) and room:getCardArea(chosen) == Card.DiscardPile then room:obtainCard(p, chosen, true, fk.ReasonPrey, p, skill.name) end
    end
  end,
})
Fk:loadTranslationTable {
  ["#qiao_shanji-discard"] = "闪击：选择并弃置 %dest 的一张牌",
  ["#qiao_shanji-obtain"] = "闪击：获得弃牌堆中 %dest 本回合失去过的一张牌",
}
return skill
