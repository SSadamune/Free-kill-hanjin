-- SHU060 李丰 · 输粮
-- 每回合结束时，你可以选择一名手牌数小于体力上限的角色，移去至多两张“粮”并令其摸等量的牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local PILE = "ziqiao_sp_liang"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu060_2",
}
skill.ziqiaoImplemented = true

local function eligibleTargets(room)
  return table.filter(room:getPresentPlayers(), function(p)
    return p:getHandcardNum() < p.maxHp
  end)
end

skill:addEffect(fk.TurnEnd, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name)
      and #player:getPile(PILE) > 0
      and #eligibleTargets(player.room) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local pile = player:getPile(PILE)
    local maxNum = math.min(2, #pile)
    local targets = eligibleTargets(room)
    local tos, cards = room:askToChooseCardsAndPlayers(player, {
      targets = targets,
      min_num = 1,
      max_num = 1,
      min_card_num = 1,
      max_card_num = maxNum,
      pattern = ".|.|.|" .. PILE,
      expand_pile = PILE,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_shu060_2-invoke:::" .. maxNum,
    })
    if #tos == 1 and #cards >= 1 and #cards <= maxNum then
      event:setCostData(self, { tos = tos, cards = cards })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local to = cost.tos and cost.tos[1]
    local pile = player:getPile(PILE)
    local cards = table.filter(cost.cards or {}, function(id)
      return table.contains(pile, id)
    end)
    if #cards == 0 then return end
    room:moveCardTo(cards, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, skill.name, nil, true, player)
    if SP.present(to) then
      to:drawCards(#cards, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu060_2-invoke"] = "输粮：你可以移去一至 %arg 张“粮”，令一名手牌数小于体力上限的角色摸等量的牌",
}

return skill
