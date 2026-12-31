-- JIN035 任恺 · 勤恪
-- 当你每回合首次使用或打出每种花色的牌时，你可以重铸一张牌，
-- 若这两张牌类别相同，你可以令当前回合角色本回合手牌上限+1。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local SUITS_MARK = "ziqiao_sp_qinke_suits-turn"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin035_1",
}
skill.ziqiaoImplemented = true

local function qinkeEffect()
  return {
    anim_type = "drawcard",
    can_refresh = function(self, event, target, player, data)
      if target ~= player or data == nil or data.card == nil then return false end
      local suit = data.card.suit
      if suit == nil or suit == Card.NoSuit then return false end
      return not table.contains(player:getTableMark(SUITS_MARK), suit)
    end,
    on_refresh = function(self, event, target, player, data)
      local suit = data.card.suit
      player.room:addTableMarkIfNeed(player, SUITS_MARK, suit)
      data.extra_data = data.extra_data or {}
      data.extra_data.ziqiao_sp_qinke_first = player.id
    end,
    can_trigger = function(self, event, target, player, data)
      return target == player and player:hasSkill(skill.name) and SP.present(player)
        and data ~= nil and data.card ~= nil
        and data.extra_data ~= nil and data.extra_data.ziqiao_sp_qinke_first == player.id
        and not player:isNude()
    end,
    on_cost = function(self, event, target, player, data)
      local cards = player.room:askToCards(player, {
        min_num = 1,
        max_num = 1,
        include_equip = true,
        skill_name = skill.name,
        cancelable = true,
        prompt = "#ziqiao__skill_jin035_1-recast",
      })
      if cards and #cards == 1 then
        event:setCostData(self, { cards = cards })
        return true
      end
      return false
    end,
    on_use = function(self, event, target, player, data)
      local room = player.room
      local cards = (event:getCostData(self) or {}).cards or {}
      if #cards ~= 1 then return end
      local recastCard = Fk:getCardById(cards[1])
      local sameType = recastCard ~= nil and data.card ~= nil and recastCard.type == data.card.type
      room:recastCard(cards, player, skill.name)
      local cur = room.current
      if sameType and SP.present(player) and SP.present(cur) then
        if room:askToSkillInvoke(player, {
          skill_name = skill.name,
          prompt = "#ziqiao__skill_jin035_1-maxcards::" .. cur.id,
        }) then
          room:addPlayerMark(cur, SP.QINKE_MARK, 1)
        end
      end
    end,
  }
end

skill:addEffect(fk.CardUsing, qinkeEffect())
skill:addEffect(fk.CardResponding, qinkeEffect())

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin035_1-recast"] = "勤恪：你可以重铸一张牌，若与本次牌类别相同可令当前回合角色手牌上限+1",
  ["#ziqiao__skill_jin035_1-maxcards"] = "勤恪：你可以令 %dest 本回合手牌上限+1",
}

return skill
