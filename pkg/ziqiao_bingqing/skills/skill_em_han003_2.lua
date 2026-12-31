local skill = fk.CreateSkill { name = "ziqiao__skill_em_han003_2" }
skill.ziqiaoImplemented = true
local function equipment(p)
  return table.filter(p:getCardIds("he"), function(id) return Fk:getCardById(id).type == Card.TypeEquip end)
end
local function others(p)
  return table.filter(p.room:getPresentPlayers(), function(q) return q ~= p and not q:isHandAreaSealed() end)
end
local effect = {
  can_trigger = function(self, event, target, p, data)
    return target == p and data.phase == Player.Play and p:hasSkill(skill.name) and #equipment(p)>0 and #others(p)>0
  end,
  on_cost = function(self, event, target, p)
    local tos, ids = p.room:askToChooseCardsAndPlayers(p, {
      targets = others(p), min_num = 1, max_num = 1, min_card_num = 1, max_card_num = 1,
      pattern = tostring(Exppattern{id = equipment(p)}), will_throw = false,
      skill_name = skill.name, prompt = "#ziqiao-gongshi", cancelable = true,
    })
    if #ids == 1 and #tos == 1 then event:setCostData(self, {tos=tos, cards=ids}) return true end
  end,
  on_use = function(self, event, target, p)
    local room, cost = p.room, event:getCostData(self)
    local to, id = cost.tos[1], cost.cards[1]
    if not table.contains(equipment(p), id) or not table.contains(others(p), to) then return end
    room:moveCardTo(id, Card.PlayerHand, to, fk.ReasonGive, skill.name, nil, false, p)
    if to.dead or room:getCardArea(id) ~= Card.PlayerHand or room:getCardOwner(id) ~= to then return end
    to:showCards(to:getCardIds("h"))
    local coins = table.filter(to:getCardIds("he"), function(cid) return Fk:getCardById(cid).name == "ziqiao__sihai_liuqian" end)
    if #coins > 0 and not p.dead then room:obtainCard(p, coins, false, fk.ReasonPrey, p, skill.name) end
  end,
}
skill:addEffect(fk.EventPhaseStart, effect)
skill:addEffect(fk.EventPhaseEnd, effect)
Fk:loadTranslationTable { ["#ziqiao-gongshi"] = "宫市：交给一名其他角色一张装备牌并展示其手牌，然后获得其【四海流钱】" }
return skill
