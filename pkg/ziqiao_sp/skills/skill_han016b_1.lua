-- HAN016B 骆俊 · 悯泽
-- 出牌阶段限一次，你可以交给一名其他角色至多两张牌，若其得到牌前或你交出牌后手牌最少，
-- 你摸一张牌且此阶段此技能改为限两次。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han016b_1",
}
skill.ziqiaoImplemented = true
skill.ziqiaoBasePlayOnce = true

local function isMinHand(room, who)
  if room == nil or who == nil or not SP.present(who) then return false end
  local n = who:getHandcardNum()
  for _, p in ipairs(room:getPresentPlayers()) do
    if p:getHandcardNum() < n then
      return false
    end
  end
  return true
end

skill:addEffect("active", {
  anim_type = "support",
  prompt = "#ziqiao__skill_han016b_1-prompt",
  max_phase_use_time = function(self, player)
    return player:getMark(SP.MINZE_TWICE) > 0 and 2 or 1
  end,
  min_card_num = 1,
  max_card_num = 2,
  include_equip = true,
  card_filter = function(self, player, to_select, selected)
    return #selected < 2
  end,
  target_num = 1,
  target_filter = function(self, player, to_select, selected, selected_cards)
    return #selected == 0 and #selected_cards >= 1 and #selected_cards <= 2
      and to_select ~= player and SP.present(to_select)
      and not to_select:isHandAreaSealed()
  end,
  can_use = function(self, player)
    local limit = player:getMark(SP.MINZE_TWICE) > 0 and 2 or 1
    if player:usedEffectTimes(self.name, Player.HistoryPhase) >= limit then
      return false
    end
    if #player:getCardIds("he") == 0 then return false end
    local room = Fk:currentRoom()
    if not room then return false end
    for _, p in ipairs(room:getPresentPlayers()) do
      if p ~= player and not p:isHandAreaSealed() then return true end
    end
    return false
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local to = effect.tos and effect.tos[1]
    local cards = effect.cards or {}
    if not SP.present(player) or not SP.present(to) or to == player or to:isHandAreaSealed() then
      return
    end
    if #cards < 1 or #cards > 2 then return end
    local beforeMin = isMinHand(room, to)
    room:moveCardTo(cards, Card.PlayerHand, to, fk.ReasonGive, skill.name, nil, false, player)
    local afterMin = SP.present(player) and isMinHand(room, player)
    if (beforeMin or afterMin) and SP.present(player) then
      player:drawCards(1, skill.name)
      if player.phase == Player.Play then
        room:setPlayerMark(player, SP.MINZE_TWICE, 1)
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han016b_1-prompt"] = "悯泽：将至多两张牌交给一名其他角色",
}

return skill
