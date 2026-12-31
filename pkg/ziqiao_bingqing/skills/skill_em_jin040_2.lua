local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_em_jin040_2" }
skill.ziqiaoImplemented = true
local function banners(room,data)
  local found = {}
  for _,move in ipairs(data) do
    if move.from and move.toArea == Card.DiscardPile then
      for _,info in ipairs(move.moveInfo) do
        local id = info.cardId
        if Fk:getCardById(id,true).name == "ziqiao__zouyu_fan" and room:getCardArea(id) == Card.DiscardPile then
          table.insert(found, { id=id, owner=move.from })
        end
      end
    end
  end
  return found
end
skill:addEffect(fk.AfterCardsMove,{
  can_trigger = function(self,event,target,p,data) return p:hasSkill(skill.name) and #banners(p.room,data)>0 end,
  on_cost = Util.TrueFunc,
  on_use = function(self,event,target,p,data)
    local room = p.room
    for _,banner in ipairs(banners(room,data)) do
      local paid, most, winner = {}, 0, nil
      local participants = table.filter(room:getPresentPlayers(),function(to)
        return to ~= banner.owner and (to.kingdom == "jin" or to.kingdom == "wild")
      end)
      room:sortByAction(participants)
      for _,to in ipairs(participants) do
        if not to.dead and not to:isRemoved() and not to:isNude() then
          -- 比较弃置张数时计入改移的牌，取得其他人的牌时再检查弃牌堆。
          local ids = Discard.askAndDiscard(to,{min_num=1,max_num=#to:getCardIds("he"),include_equip=true,
            cancelable=true,skill_name=skill.name,prompt="#ziqiao-shilu-bid"})
          paid[to] = ids
          if #ids > most then most,winner = #ids,to elseif #ids == most then winner = nil end
        end
      end
      if winner and not winner.dead and not winner:isRemoved() then
        local gains = { banner.id }
        for who,ids in pairs(paid) do if who ~= winner then table.insertTable(gains,ids) end end
        gains = table.filter(gains,function(id) return room:getCardArea(id)==Card.DiscardPile end)
        if #gains > 0 then room:obtainCard(winner,gains,true,fk.ReasonPrey,winner,skill.name) end
      end
    end
  end,
})
Fk:loadTranslationTable{ ["#ziqiao-shilu-bid"]="失鹿：可以弃任意张牌，唯一弃置最多者获得【驺虞幡】与其他参与者的弃牌" }
return skill
