-- 君董卓大旗供群势力角色在回合外代弃的“奇珍”。
local M = {source = "ziqiao__skill_em_qun006_1", pile = "ziqiao_qizhen"}

function M.owner(p)
  if not p or p.dead or p:isRemoved() or p.kingdom ~= "qun" then return end
  return table.find(
    Fk:currentRoom():getPresentPlayers(),
    function(lord) return lord:hasShownSkill(M.source) and lord:hasSkill(M.source) end
  )
end

function M.assets(p)
  local owner = M.owner(p)
  if owner and Fk:currentRoom().current ~= p then return owner:getPile(M.pile) end
  return {}
end

return M
