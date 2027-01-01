local H = require "packages.hegemony.util"
local M = {}

function M.holders(room, player)
  if player.kingdom == "unknown" or player:isRemoved() then return {} end
  return table.filter(room:getPresentPlayers(), function(other)
    return other ~= player and H.compareKingdomWith(player, other)
      and table.find(other:getEquipments(Card.SubtypeWeapon), function(id)
        return Fk:getCardById(id).name == "ziqiao__six_swords"
      end)
  end)
end

function M.bonus(room, player)
  return #M.holders(room, player)
end

return M
