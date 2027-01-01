-- JIN019 荀顗 · 明礼
-- 限定技，出牌阶段，你可以选择至多半数（向下取整）角色，这些角色依次执行以下效果：
-- 其摸牌至体力上限，若其与你势力不同，你展示其手牌，弃置其中一种花色的牌。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin019_1",
  tags = { Skill.Limited },
}
skill.ziqiaoImplemented = true

local SUIT_ORDER = {
  { value = Card.Spade, name = "spade" },
  { value = Card.Club, name = "club" },
  { value = Card.Heart, name = "heart" },
  { value = Card.Diamond, name = "diamond" },
}

local function maxTargets(room)
  return room and math.floor(#room:getPresentPlayers() / 2) or 0
end

skill:addEffect("active", {
  anim_type = "support",
  prompt = function(self, player)
    return "#ziqiao__skill_jin019_1-prompt:::" .. maxTargets(Fk:currentRoom())
  end,
  card_num = 0,
  min_target_num = 1,
  max_target_num = function(self, player)
    return maxTargets(Fk:currentRoom())
  end,
  card_filter = Util.FalseFunc,
  target_filter = function(self, player, to_select, selected)
    return #selected < maxTargets(Fk:currentRoom())
      and to_select:isAlive() and not to_select:isRemoved()
  end,
  can_use = function(self, player)
    return player:usedSkillTimes(skill.name, Player.HistoryGame) == 0
      and maxTargets(Fk:currentRoom()) >= 1
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local tos = table.simpleClone(effect.tos or {})
    if #tos == 0 then return end
    room:sortByAction(tos)
    for _, to in ipairs(tos) do
      if SP.present(to) then
        local need = to.maxHp - to:getHandcardNum()
        if need > 0 then
          to:drawCards(need, skill.name)
        end
        if SP.present(player) and SP.present(to) and H.compareKingdomWith(player, to, true) then
          local hand = to:getCardIds("h")
          if #hand > 0 then
            to:showCards(hand, player)
            local bySuit = {}
            for _, cid in ipairs(to:getCardIds("h")) do
              local card = Fk:getCardById(cid)
              if card and card.suit ~= Card.NoSuit then
                bySuit[card.suit] = bySuit[card.suit] or {}
                table.insert(bySuit[card.suit], cid)
              end
            end
            local choices, suitByChoice = {}, {}
            for _, item in ipairs(SUIT_ORDER) do
              if bySuit[item.value] and #bySuit[item.value] > 0 then
                table.insert(choices, item.name)
                suitByChoice[item.name] = item.value
              end
            end
            if #choices > 0 then
              local chosen = #choices == 1 and choices[1] or room:askToChoice(player, {
                choices = choices,
                skill_name = skill.name,
                prompt = "#ziqiao__skill_jin019_1-suit::" .. to.id,
                cancelable = false,
              })
              local targetSuit = suitByChoice[chosen]
              local toThrow = targetSuit and bySuit[targetSuit] or {}
              if #toThrow > 0 then
                room:throwCard(toThrow, skill.name, to, player)
              end
            end
          end
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin019_1-prompt"] = "明礼：选择至多 %arg 名角色，依次摸至体力上限；异势力者展示手牌并弃置一种花色",
  ["#ziqiao__skill_jin019_1-suit"] = "明礼：选择弃置 %dest 手牌中的一种花色",
}

return skill
