local skill = fk.CreateSkill { name = "qiao__skill_weiwu072_1" }
skill.qiaoImplemented = true
local B = require "packages.qiao.pkg.qiao_buchen.util"
local function receivers(owner, id)
  return table.filter(
    owner.room:getPresentPlayers(),
    function(to)
      return to ~= owner
        and (to == owner:getNextAlive() or to == owner:getLastAlive())
        and owner:canMoveCardInBoardTo(to, id)
    end
  )
end
local function groups(p)
  local out = {}
  for _, owner in ipairs(p.room:getPresentPlayers()) do
    local ids = table.filter(owner:getCardIds("ej"), function(id) return #receivers(owner, id) > 0 end)
    if #ids > 0 then table.insert(out, { "seat#" .. owner.seat, ids }) end
  end
  return out
end
for _, e in ipairs({ fk.Damaged, fk.CardUseFinished }) do
  skill:addEffect(e, {
    can_trigger = function(self, event, target, p, data)
      return target == p
        and p:hasSkill(skill.name)
        and (e == fk.Damaged or data.card.type == Card.TypeEquip)
        and #groups(p) > 0
    end,
    on_cost = function(self, event, target, p)
      local ids = p.room:askToChooseCards(
        p,
        {
          target = p,
          flag = { card_data = groups(p) },
          min = 1,
          max = 1,
          skill_name = skill.name,
          cancelable = true,
          prompt = "#qiao_fuhai-card",
        }
      )
      if #ids == 0 then return false end
      local owner = p.room:getCardOwner(ids[1])
      if not owner then return false end
      local to = B.choose(p, receivers(owner, ids[1]), skill.name, "#qiao_fuhai-to", true)
      if not to then return false end
      event:setCostData(self, { tos = { to }, cards = ids })
      return true
    end,
    on_use = function(self, event, target, p)
      local cost = event:getCostData(self)
      local id, to = cost.cards[1], cost.tos[1]
      local owner = p.room:getCardOwner(id)
      if not owner or not table.contains(receivers(owner, id), to) then return end
      local card = owner:getVirtualEquip(id) or Fk:getCardById(id)
      p.room:moveCardTo(card, p.room:getCardArea(id), to, fk.ReasonPut, skill.name, nil, true, p)
    end,
  })
end
Fk:loadTranslationTable {
  ["#qiao_fuhai-card"] = "浮海：选择一张可移给相邻角色的场上牌",
  ["#qiao_fuhai-to"] = "浮海：选择一名合法接收者",
}

return skill
