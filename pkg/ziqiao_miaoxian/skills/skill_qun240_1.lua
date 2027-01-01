local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Yindan = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.yindan"
local Targets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local skill = fk.CreateSkill { name = Yindan.name }

skill:addEffect(fk.DrawNCards, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return target == player and data.n >= 2 and player:hasSkill(skill.name) and Yindan.canChoose(player.room, player)
  end,
  on_cost = function(self, event, target, player)
    local ok, result = player.room:askToUseActiveSkill(player, {
      skill_name = "#ziqiao_yindan_select", prompt = "#ziqiao-yindan", cancelable = true,
    })
    if not ok or not result or not Yindan.valid(player, result.targets or {}) then return false end
    event:setCostData(self, { tos = result.targets })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room, tos = player.room, event:getCostData(self).tos
    if not Yindan.valid(player, tos) then return end
    DrawCount.set(player, data, skill.name, data.n - 2)
    Targets.useVirtualCard(room, player, Yindan.trick, nil, tos, skill.name, true, nil,
      Targets.explicit({}, { min_targets = 2, max_targets = #room.players }))
  end,
})

-- 只授权这次牌效直接弃置的实体。离堆即清，洗牌后再次弃入也不恢复。
skill:addEffect(fk.AfterCardsMove, {
  global = true,
  can_refresh = function(self, event, target, player, moves)
    return player.seat == 1 and Modes.inRoom(player.room) and table.find(moves, function(move)
      return move.toArea == Card.DiscardPile or table.find(move.moveInfo, function(i) return i.fromArea == Card.DiscardPile end)
    end) ~= nil
  end,
  on_refresh = function(self, event, target, player, moves)
    local room = player.room
    local action = room.logic:getCurrentEvent().parent
    local effect = action and action.event == GameEvent.SkillEffect and action.parent
    local data = effect and effect.event == GameEvent.CardEffect and effect.data
    local owner = data and data.use and Yindan.isUse(data.use) and data.from
    for _, move in ipairs(moves) do
      local enable = owner and move.toArea == Card.DiscardPile and move.moveReason == fk.ReasonDiscard
        and move.proposer == data.to and move.skillName == "await_exhausted_skill"
      for _, info in ipairs(move.moveInfo) do
        local card = Fk:getCardById(info.cardId, true)
        if enable then
          room:setCardMark(card, Yindan.mark, owner.id)
        elseif (info.fromArea == Card.DiscardPile or move.toArea == Card.DiscardPile) and card:getMark(Yindan.mark) ~= 0 then
          room:setCardMark(card, Yindan.mark, 0)
        end
      end
    end
  end,
})

skill:addEffect("filter", {
  handly_cards = function(self, player)
    if not player:hasShownSkill(skill.name) then return end
    return table.filter(Fk:currentRoom().discard_pile, function(id) return Yindan.usable(player, id) end)
  end,
})
skill:addEffect("prohibit", {
  prohibit_response = function(self, player, card)
    return table.find(Card:getIdList(card), function(id) return Yindan.usable(player, id) end) ~= nil
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao_yindan_select"] = "饮丹",
  ["#ziqiao-yindan"] = "饮丹：你可以少摸两张牌，选择至少两名势力各不同的角色使用【以逸待劳】",
}
return skill
