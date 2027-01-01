local skill = fk.CreateSkill { name = "ziqiao__skill_weiwu072_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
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
local function sources(p)
  return table.filter(p.room:getPresentPlayers(), function(owner)
    return table.find(owner:getCardIds("ej"), function(id) return #receivers(owner, id) > 0 end) ~= nil
  end)
end
local function ownerCardData(owner)
  local out = {}
  local equips = table.filter(owner:getCardIds("e"), function(id) return #receivers(owner, id) > 0 end)
  local judges = table.filter(owner:getCardIds("j"), function(id) return #receivers(owner, id) > 0 end)
  if #equips > 0 then table.insert(out, { "$Equip", equips }) end
  if #judges > 0 then table.insert(out, { "$Judge", judges }) end
  return out
end
for _, e in ipairs({ fk.Damaged, fk.CardUseFinished }) do
  skill:addEffect(e, {
    can_trigger = function(self, event, target, p, data)
      return target == p
        and p:hasSkill(skill.name)
        and (e == fk.Damaged or data.card.type == Card.TypeEquip)
        and #sources(p) > 0
    end,
    on_cost = function(self, event, target, p)
      local owner = B.choose(p, sources(p), skill.name, "#ziqiao_fuhai-from", false)
      if not owner then return false end
      local cardData = ownerCardData(owner)
      if #cardData == 0 then return false end
      local ids = p.room:askToChooseCards(
        p,
        {
          target = owner,
          flag = { card_data = cardData },
          min = 1,
          max = 1,
          skill_name = skill.name,
          cancelable = true,
          prompt = "#ziqiao_fuhai-card::" .. owner.id,
        }
      )
      if #ids == 0 then return false end
      local validTos = receivers(owner, ids[1])
      if #validTos == 0 then return false end
      local card = owner:getVirtualEquip(ids[1]) or Fk:getCardById(ids[1])
      local to = B.choose(p, validTos, skill.name,
        "#ziqiao_fuhai-to:" .. owner.id .. "::" .. Fk:translate(card.name), false)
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
  ["#ziqiao_fuhai-from"] = "浮海：选择一名角色，将其场上的一张牌移给其相邻角色",
  ["#ziqiao_fuhai-card"] = "浮海：选择 %dest 场上一张可移给相邻角色的牌",
  ["#ziqiao_fuhai-to"] = "浮海：选择将 %src 的【%arg】移动给哪名相邻角色",
}

return skill
