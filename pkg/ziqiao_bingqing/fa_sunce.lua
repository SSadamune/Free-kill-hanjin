local Placement = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.mount_placement"
local M = { source = "ziqiao__skill_em_wu010_1", pile = "ziqiao_jinglan_xin", boat = "ziqiao__feiyun_gaihai" }
function M.lord(room)
  return table.find(room:getPresentPlayers(), function(p) return p:hasShownSkill(M.source) end)
end
function M.wood(p)
  local lord = p and p.kingdom == "wu" and not p.dead and not p:isRemoved() and M.lord(Fk:currentRoom())
  return lord and lord:getPile(M.pile) or {}
end
function M.boats(room)
  local ids = {}
  for _, p in ipairs(room:getPresentPlayers()) do table.insertTable(ids, p:getCardIds("ej")) end
  table.insertTable(ids, room.discard_pile or {})
  return table.filter(ids, function(id) return Fk:getCardById(id, true).name == M.boat end)
end
function M.boatFor(p, to)
  local room = Fk:currentRoom()
  return table.find(M.boats(room), function(id)
    local sending = room:getCardOwner(id) == p and room:getCardArea(id) == Card.PlayerEquip
    return (sending == (to ~= p)) and Placement.canPut(to, id, p)
  end)
end
function M.paths(room, from, to)
  local players = table.simpleClone(room:getPresentPlayers())
  table.sort(players, function(a,b) return a.seat < b.seat end)
  local start, finish = table.indexOf(players, from), table.indexOf(players, to)
  if start < 1 or finish < 1 or start == finish then return {} end
  local arcs = {}
  for _, step in ipairs({ 1, -1 }) do
    local arc = {}
    local i = (start - 1 + step) % #players + 1
    while i ~= finish do
      table.insert(arc, players[i])
      i = (i - 1 + step) % #players + 1
    end
    table.insert(arcs, arc)
  end
  if #arcs[1] == #arcs[2] then return arcs end
  return { #arcs[1] < #arcs[2] and arcs[1] or arcs[2] }
end
-- 〖争竞〗只移动输家的牌，并按实际操作者检查宝物保护与双坐骑。
function M.zhengjingMove(winner, loser)
  local Bian = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.bian_common"
  return function(from, to, id)
    if from ~= loser or from == to then return false end
    if table.contains(from:getCardIds("e"), id) then
      return Bian.canMoveEquipTo(from, to, id, winner)
    end
    return from:canMoveCardInBoardTo(to, id)
  end
end
return M
