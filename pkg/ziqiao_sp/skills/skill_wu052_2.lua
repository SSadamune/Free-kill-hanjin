local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
-- WU052 严畯 · 逊贤
-- 每回合限一次，当你于回合外使用或打出的牌置入弃牌堆后，
-- 你可以将此牌交给一名手牌数或体力值大于你的角色。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"
local MarkCardReturning = TriggerEvent:subclass("ZiqiaoXunxianMarkCardReturning")

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu052_2",
}
skill.ziqiaoImplemented = true

local function collectMoveIds(room, player, data)
  local current = room.logic:getCurrentEvent()
  local parent = current and current:findParent(GameEvent.MoveCards, true)
  local declaration = parent and parent.parent
  if not declaration or (declaration.event ~= GameEvent.UseCard and declaration.event ~= GameEvent.RespondCard)
    or declaration.data.from ~= player then return {} end
  local used = declaration.data
  local ids = Materials.current(room, used.card, used, { Card.DiscardPile })
  local moved = {}
  for _, move in ipairs(data) do
    if move.toArea == Card.DiscardPile then
      for _, info in ipairs(move.moveInfo) do moved[info.cardId] = true end
    end
  end
  if not table.every(ids, function(id) return moved[id] end) then return {} end
  return ids
end

local function eligibleRecipients(room, player)
  local myHand, myHp = player:getHandcardNum(), player.hp
  return table.filter(room:getPresentPlayers(), function(p)
    return p ~= player and (p:getHandcardNum() > myHand or p.hp > myHp)
  end)
end

local function eligible(player)
  return player:hasSkill(skill.name) and SP.present(player) and player.phase == Player.NotActive
    and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
end

local function chooseRecipient(room, player, targets)
  local chosen = room:askToChoosePlayers(player, {
    min_num = 1, max_num = 1, targets = targets, skill_name = skill.name,
    cancelable = true, prompt = "#ziqiao__skill_wu052_2-give",
  })
  return #chosen == 1 and chosen[1] or nil
end

skill:addEffect(fk.AfterCardsMove, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    if not eligible(player) then return false end
    local room = player.room
    return #collectMoveIds(room, player, data) > 0 and #eligibleRecipients(room, player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local ids = collectMoveIds(room, player, data)
    local targets = eligibleRecipients(room, player)
    if #ids == 0 or #targets == 0 then return false end
    local to = chooseRecipient(room, player, targets)
    if to then
      event:setCostData(self, { to = to })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local to = cost.to
    if not to or not SP.present(to) then return end
    local ids = collectMoveIds(room, player, data)
    if #ids > 0 then
      room:obtainCard(to, ids, true, fk.ReasonGive, player, skill.name)
    end
  end,
})

-- 标记牌在结算完毕时归还标记堆。用牌结束窗口的其他技能可以先取得它，
-- 逊贤在原生收尾之后检查标记是否仍然可交给其他角色。
for _, timing in ipairs({ fk.CardUseFinished, fk.CardRespondFinished }) do
  skill:addEffect(timing, {
    can_refresh = function(self, event, target, player, data)
      return target == player and eligible(player) and not data.skipDrop
        and MarkCards.availableMark(player.room, data.card) ~= nil
    end,
    on_refresh = function(self, event, target, player, data)
      local room = player.room
      local cardEvent = room.logic:getCurrentEvent():findParent(
        timing == fk.CardUseFinished and GameEvent.UseCard or GameEvent.RespondCard, true)
      if cardEvent then
        cardEvent:addExitFunc(function() room.logic:trigger(MarkCardReturning, player, data) end)
      end
    end,
  })
end

skill:addEffect(MarkCardReturning, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return target == player and eligible(player) and MarkCards.availableMark(player.room, data.card) ~= nil
      and #eligibleRecipients(player.room, player) > 0
  end,
  on_cost = function(self, event, target, player)
    local room = player.room
    local to = chooseRecipient(room, player, eligibleRecipients(room, player))
    if not to then return false end
    event:setCostData(self, { to = to })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local to = event:getCostData(self).to
    if SP.present(to) then MarkCards.obtain(player.room, to, data.card) end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wu052_2-give"] = "逊贤：你可以将此牌交给一名手牌数或体力值大于你的角色",
}

return skill
