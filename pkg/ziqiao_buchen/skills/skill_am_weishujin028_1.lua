local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local skill = fk.CreateSkill { name = "ziqiao__skill_am_weishujin028_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local pile, chosen = "ziqiao_quan", "ziqiao_quanji_targets-turn"
skill:addEffect(fk.Damaged, {
  trigger_times = function(self, event, target, player, data) return data.damage end,
  can_trigger = function(self, event, target, player) return target == player and player:hasSkill(skill.name) end,
  on_use = function(self, event, target, player)
    player:drawCards(2, skill.name)
    if not player.dead then
      player.room:askToDiscard(player, {
        discard_mode = "effect",
        min_num = 1, max_num = 1, include_equip = true, cancelable = false, skill_name = skill.name,
        prompt = "#ziqiao_quanji-discard",
      })
    end
  end,
})
local function discardedBy(player, data)
  return B.discarded(player.room, table.filter(data, function(move)
    return move.from ~= nil and move.proposer == player
  end))
end

skill:addEffect(fk.AfterCardsMove, {
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and #discardedBy(player, data) > 0
      and table.find(player.room:getPresentPlayers(), function(p)
        return p ~= player and not table.contains(player:getTableMark(chosen), p.id)
      end)
  end,
  on_cost = function(self, event, target, player, data)
    local ids = discardedBy(player, data)
    local targets = table.filter(player.room:getPresentPlayers(), function(p)
      return p ~= player and not table.contains(player:getTableMark(chosen), p.id)
    end)
    local tos, cards = player.room:askToChooseCardsAndPlayers(player, {
      targets = targets, min_num = 1, max_num = 1, min_card_num = 1, max_card_num = 1,
      expand_pile = ids, pattern = tostring(Exppattern { id = ids }), skill_name = skill.name,
      prompt = "#ziqiao_quanji-place", cancelable = true,
    })
    if #tos == 1 and #cards == 1 and table.contains(ids, cards[1]) then
      event:setCostData(self, {tos = tos, cards = cards})
      return true
    end
  end,
  on_use = function(self, event, target, player)
    local cost = event:getCostData(self)
    if player.room:getCardArea(cost.cards[1]) ~= Card.DiscardPile then return end
    player.room:addTableMarkIfNeed(player, chosen, cost.tos[1].id)
    cost.tos[1]:addToPile(pile, cost.cards, true, skill.name, player)
  end,
})
skill:addEffect("maxcards", {
  correct_func = function(self, player)
    if not PublicSkills.isShown(player, skill.name) then return 0 end
    return #table.filter(Fk:currentRoom().alive_players, function(p) return not p:isRemoved() and #p:getPile(pile) > 0 end)
  end,
})
Fk:loadTranslationTable { ziqiao_quan = "权", ["#ziqiao_quanji-place"] = "权计：将一张刚弃置的牌置于一名本回合未选择过的其他角色旁" }

return skill
