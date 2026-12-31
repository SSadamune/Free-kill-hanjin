local H = require "packages.hegemony.util"
local M = {}

function M.choose(player, targets, skill, prompt, mandatory)
  if #targets == 0 then return end
  return player.room:askToChoosePlayers(player, {
    targets = targets, min_num = 1, max_num = 1, cancelable = not mandatory,
    skill_name = skill, prompt = prompt,
  })[1]
end

function M.chooseCost(self, event, player, targets, prompt)
  local to = M.choose(player, targets, self:getSkeleton().name, prompt)
  if to then
    event:setCostData(self, { tos = { to } })
    return true
  end
end

function M.take(player, from, skill)
  local flag = from == player and "e" or "he"
  if player.dead or from.dead or #from:getCardIds(flag) == 0 then return end
  local id = player.room:askToChooseCard(player, {
    target = from, flag = flag, skill_name = skill,
    prompt = "#ziqiao_buchen-gain::" .. from.id .. ":" .. skill,
  })
  player.room:obtainCard(player, id, false, fk.ReasonPrey, player, skill)
end

function M.discarded(room, data, owner)
  local ids = {}
  for _, move in ipairs(data) do
    if (not owner or move.from == owner) and move.toArea == Card.DiscardPile and move.moveReason == fk.ReasonDiscard then
      for _, info in ipairs(move.moveInfo) do
        if room:getCardArea(info.cardId) == Card.DiscardPile then table.insertIfNeed(ids, info.cardId) end
      end
    end
  end
  return ids
end

function M.same(a, b)
  return a == b or H.compareKingdomWith(a, b)
end

return M
