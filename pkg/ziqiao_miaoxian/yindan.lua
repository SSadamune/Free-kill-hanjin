local H = require "packages.hegemony.util"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local M = { name = "ziqiao__skill_qun240_1", mark = "ziqiao_yindan-turn", trick = "ziqiao__await_exhausted" }

function M.accept(player, to, selected)
  if not Present.isPresent(to) or to.kingdom == "unknown" then return false end
  local card = Fk:cloneCard(M.trick)
  card.skillName = M.name
  return not player:prohibitUse(card) and not player:isProhibited(to, card)
    and table.every(selected, function(other) return H.compareKingdomWith(other, to, true) end)
end

function M.canChoose(room, player)
  local legal = {}
  for _, to in ipairs(room:getPresentPlayers()) do
    if M.accept(player, to, {}) then
      if table.find(legal, function(p) return H.compareKingdomWith(p, to, true) end) then return true end
      table.insert(legal, to)
    end
  end
  return false
end

function M.valid(player, targets)
  if #targets < 2 then return false end
  local selected = {}
  for _, to in ipairs(targets) do
    if not M.accept(player, to, selected) then return false end
    table.insert(selected, to)
  end
  return true
end

function M.isUse(use)
  return use.card.name == M.trick and table.contains(use.card.skillNames, M.name)
end

function M.usable(player, id)
  local room = Fk:currentRoom()
  return room:getCardArea(id) == Card.DiscardPile and Fk:getCardById(id, true):getMark(M.mark) == player.id
end

return M
