local skill = fk.CreateSkill { name = "ziqiao__skill_wei060_1" }
skill.ziqiaoImplemented = true
local L = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.lower.util"
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local function count(p)
  local unique = {}
  for _, sk in ipairs(p:getAllSkills()) do
    local name = sk:getSkeleton().name
    if sk.visible and (name ~= skill.name or p:hasShownSkill(name)) then unique[name] = true end
  end
  local n = 0
  for _ in pairs(unique) do n = n + 1 end
  return n
end
local function score(p, to)
  return (L.inArray(to) and 1 or 0) + (count(to) > count(p) and 1 or 0) + (to:isWounded() and 0 or 1)
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target == p and p.phase == Player.Play and p:hasSkill(skill.name)
      and table.find(p.room:getOtherPlayers(p), function(to) return score(p, to) > 0 end)
  end,
  on_cost = function(self, event, target, p)
    local tos = table.filter(p.room:getOtherPlayers(p), function(to) return score(p, to) > 0 end)
    local to = B.choose(p, tos, skill.name, "#ziqiao_jixian-target")
    if to then event:setCostData(self, {tos = {to}, n = score(p, to)}) return true end
  end,
  on_use = function(self, event, target, p)
    local cost = event:getCostData(self)
    p:drawCards(cost.n, skill.name)
    local to = cost.tos[1]
    if p.dead or to.dead then return end
    local use = L.slash(p.room, p, to, skill.name)
    if not p.dead and ((use and use.damageDealt or {})[to] or 0) == 0 then p.room:loseHp(p, 1, skill.name) end
  end,
})

return skill
