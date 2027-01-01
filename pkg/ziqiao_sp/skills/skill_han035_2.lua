-- HAN035 孔融 · 礼让
-- 当你的牌因弃置而置入弃牌堆后，你可以将其中任意张牌交给其他角色（每阶段限三张）。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local GIVEN_MARK = "ziqiao_sp_lirang_given-phase"
local PHASE_LIMIT = 3

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han035_2",
}
skill.ziqiaoImplemented = true

local function collectDiscarded(room, player, data)
  local ids = {}
  for _, move in ipairs(data or {}) do
    if move.from == player and move.toArea == Card.DiscardPile and move.moveReason == fk.ReasonDiscard then
      for _, info in ipairs(move.moveInfo or {}) do
        if (info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip)
          and room:getCardArea(info.cardId) == Card.DiscardPile then
          table.insertIfNeed(ids, info.cardId)
        end
      end
    end
  end
  return ids
end

local function otherTargets(room, player)
  return table.filter(room:getPresentPlayers(), function(other)
    return other ~= player
  end)
end

skill:addEffect(fk.AfterCardsMove, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) or not SP.present(player) then return false end
    local rem = PHASE_LIMIT - player:getMark(GIVEN_MARK)
    if rem <= 0 then return false end
    return #otherTargets(player.room, player) > 0 and #collectDiscarded(player.room, player, data) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local rem = PHASE_LIMIT - player:getMark(GIVEN_MARK)
    local ids = collectDiscarded(room, player, data)
    local targets = otherTargets(room, player)
    if rem <= 0 or #ids == 0 or #targets == 0 then return false end
    local maxGive = math.min(rem, #ids)
    local dist = room:askToYiji(player, {
      cards = ids,
      targets = targets,
      min_num = 0,
      max_num = maxGive,
      skill_name = skill.name,
      cancelable = true,
      expand_pile = ids,
      skip = true,
      prompt = "#ziqiao__skill_han035_2-give:::" .. maxGive,
    })
    local total = 0
    for _, list in pairs(dist or {}) do
      total = total + #list
    end
    if total > 0 then
      event:setCostData(self, { dist = dist, total = total })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local dist = cost.dist or {}
    local rem = PHASE_LIMIT - player:getMark(GIVEN_MARK)
    if rem <= 0 then return end
    local filtered, count = {}, 0
    for pid, list in pairs(dist) do
      local to = room:getPlayerById(pid)
      if to and SP.present(to) and to ~= player then
        local valid = {}
        for _, cid in ipairs(list) do
          if count < rem and room:getCardArea(cid) == Card.DiscardPile then
            table.insert(valid, cid)
            count = count + 1
          end
        end
        if #valid > 0 then filtered[pid] = valid end
      end
    end
    if count > 0 then
      room:addPlayerMark(player, GIVEN_MARK, count)
      room:doYiji(filtered, player, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han035_2-give"] = "礼让：你可以将至多 %arg 张弃置的牌交给其他角色",
}

return skill
