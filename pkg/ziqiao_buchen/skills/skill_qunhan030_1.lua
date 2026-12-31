local skill = fk.CreateSkill { name = "ziqiao__skill_qunhan030_1" }
skill.ziqiaoImplemented = true
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
skill:addEffect("active", {
  prompt = "#ziqiao_kanzhen-activate",
  target_num = 0, card_num = 0, max_phase_use_time = 1, card_filter = Util.FalseFunc,
  can_use = function(self, p) return not p:isKongcheng() and p:usedSkillTimes(skill.name, Player.HistoryPhase) == 0 end,
  on_use = function(self, room, effect)
    local p = effect.from
    local ids = p:getCardIds("h")
    if #ids == 0 then return end
    if #ids > 1 then ids = room:askToArrangeCards(p, {prompt = "#ziqiao_kanzhen-order", card_map = {ids}, skill_name = skill.name})[1] end
    room:moveCards {ids = ids, from = p, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut, skillName = skill.name, moveVisible = false}
    if not p.dead then C.askToUseVirtualCard(room, p, {name = "ziqiao__alliance_feast", skill_name = skill.name, prompt = "#ziqiao_kanzhen-use", cancelable = false}) end
  end,
})
skill:addEffect(fk.AfterCardsMove, {
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    local effect = p.room.logic:getCurrentEvent():findParent(GameEvent.CardEffect, true)
    if not effect or effect.data.from ~= p or effect.data.to == p or not table.contains(effect.data.card.skillNames, skill.name) then return false end
    local to = effect.data.to
    return not to.dead and table.find(data, function(move)
      return move.to == to and move.toArea == Card.PlayerHand and move.moveReason == fk.ReasonDraw and move.skillName == "ziqiao__alliance_feast_skill"
    end)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p)
    local to = p.room.logic:getCurrentEvent():findParent(GameEvent.CardEffect, true).data.to
    if to:isKongcheng() then return end
    local ids = to:getCardIds("h")
    to:showCards(ids)
    if not to.dead and table.find(ids, function(id) return Fk:getCardById(id).trueName == "slash" end) then
      p.room:damage {from = p, to = to, damage = 1, skillName = skill.name}
    end
  end,
})

return skill
