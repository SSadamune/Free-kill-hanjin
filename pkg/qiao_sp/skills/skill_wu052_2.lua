-- WU052 严畯 · 逊贤
-- 每回合限一次，当你于回合外使用或打出的牌置入弃牌堆后，
-- 你可以将此牌交给一名手牌数或体力值大于你的角色。
local SP = require "packages.qiao.pkg.qiao_sp.common"
local MarkCards = require "packages.qiao.pkg.qiao_mode.rules.heg_mark_cards"
local MarkCardReturning = TriggerEvent:subclass("QiaoXunxianMarkCardReturning")

local skill = fk.CreateSkill {
  name = "qiao__skill_wu052_2",
}
skill.qiaoImplemented = true

local function collectMoveIds(room, player, data)
  local current = room.logic:getCurrentEvent()
  local parentUse = current and current:findParent(GameEvent.UseCard, true)
  local parentResp = current and current:findParent(GameEvent.RespondCard, true)
  local fromSelfUse = parentUse ~= nil and parentUse.data ~= nil and parentUse.data.from == player
  local fromSelfResp = parentResp ~= nil and parentResp.data ~= nil and parentResp.data.from == player
  local ids = {}
  for _, move in ipairs(data or {}) do
    if move.toArea == Card.DiscardPile then
      local ok = (move.moveReason == fk.ReasonUse and fromSelfUse)
        or (move.moveReason == fk.ReasonResponse and fromSelfResp)
      if ok then
        for _, info in ipairs(move.moveInfo or {}) do
          if room:getCardArea(info.cardId) == Card.DiscardPile then
            table.insertIfNeed(ids, info.cardId)
          end
        end
      end
    end
  end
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
    cancelable = true, prompt = "#qiao__skill_wu052_2-give",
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
      event:setCostData(self, { to = to, ids = ids })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local to = cost.to
    if not to or not SP.present(to) then return end
    local ids = table.filter(cost.ids or {}, function(id)
      return room:getCardArea(id) == Card.DiscardPile
    end)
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
  ["#qiao__skill_wu052_2-give"] = "逊贤：你可以将此牌交给一名手牌数或体力值大于你的角色",
}

return skill
