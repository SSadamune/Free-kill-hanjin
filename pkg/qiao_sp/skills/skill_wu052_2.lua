-- WU052 严畯 · 逊贤
-- 每回合限一次，当你于回合外使用或打出的牌置入弃牌堆后，
-- 你可以将此牌交给一名手牌数或体力值大于你的角色。
local SP = require "packages.qiao.pkg.qiao_sp.common"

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

skill:addEffect(fk.AfterCardsMove, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) or not SP.present(player) then return false end
    if player.phase ~= Player.NotActive then return false end
    if player:usedSkillTimes(skill.name, Player.HistoryTurn) > 0 then return false end
    local room = player.room
    return #collectMoveIds(room, player, data) > 0 and #eligibleRecipients(room, player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local ids = collectMoveIds(room, player, data)
    local targets = eligibleRecipients(room, player)
    if #ids == 0 or #targets == 0 then return false end
    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = 1,
      targets = targets,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#qiao__skill_wu052_2-give",
    })
    if chosen and #chosen == 1 then
      event:setCostData(self, { to = chosen[1], ids = ids })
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

Fk:loadTranslationTable {
  ["#qiao__skill_wu052_2-give"] = "逊贤：你可以将此牌交给一名手牌数或体力值大于你的角色",
}

return skill
