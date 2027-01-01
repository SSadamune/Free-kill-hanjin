local H = require "packages.hegemony.util"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
local skill = fk.CreateSkill { name = "ziqiao__skill_han027_2" }

local function canRemoveDeputy(p)
  return Quan.canRemoveOrdinaryPosition(p, true) and not Wei.isPositionRestricted(p.room, p, true)
end

local function emptied(p, moves)
  local targets = {}
  for _, move in ipairs(moves) do
    local who = move.from
    if who and not who.dead and not who:isRemoved() and who:isKongcheng() and H.compareKingdomWith(who, p)
      and table.find(move.moveInfo, function(info) return info.fromArea == Card.PlayerHand end) then
      table.insertIfNeed(targets, who)
    end
  end
  p.room:sortByAction(targets)
  return targets
end

skill:addEffect(fk.AfterCardsMove, {
  can_trigger = function(self, event, target, p, moves)
    return p:hasSkill(skill.name) and #emptied(p, moves) > 0
  end,
  on_trigger = function(self, event, target, p, moves)
    for _, to in ipairs(emptied(p, moves)) do
      if p:hasSkill(skill.name) and not to.dead then
        event:setCostData(self, { tos = { to } })
        self:doCost(event, target, p, moves)
      end
    end
  end,
  on_cost = function(self, event, target, p)
    local to = event:getCostData(self).tos[1]
    local choices = { "ziqiao-qiongjie-hp" }
    if canRemoveDeputy(p) then table.insert(choices, "ziqiao-qiongjie-deputy") end
    table.insert(choices, "Cancel")
    local choice = p.room:askToChoice(p, { choices = choices, skill_name = skill.name, prompt = "#ziqiao-qiongjie::" .. to.id })
    event:setCostData(self, { tos = { to }, choice = choice })
    return choice ~= "Cancel"
  end,
  on_use = function(self, event, target, p)
    local cost = event:getCostData(self)
    if cost.choice == "ziqiao-qiongjie-deputy" then
      if not canRemoveDeputy(p) then return end
      local old = H.getActualGeneral(p, true)
      H.removeGeneral(p, true)
      if old == H.getActualGeneral(p, true) then return end
    else
      p.room:changeMaxHp(p, -1)
    end
    if not cost.tos[1].dead then cost.tos[1]:drawCards(2, skill.name) end
  end,
})

return skill
