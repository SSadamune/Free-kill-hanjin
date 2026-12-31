-- EM(SHU001) 刘备 · 天钺
-- 其他角色的飞龙夺凤置入场上/弃牌堆时，只拆出该牌改由刘备获得；
-- 刘备非因使用失去飞龙夺凤时，展示、置牌堆底并摸2。独立牌名识别。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_em_shu001_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local Origin = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.equipment_move_origin"

local CARD = "ziqiao__dragon_phoenix"

local function isDragon(info)
  local card = Fk:getCardById(info.cardId, true)
  return card ~= nil and card.name == CARD
end

local function usingDragon(player, move)
  if move.moveReason ~= fk.ReasonUse then return false end
  -- 作为其他牌的转化材料时，实际使用的牌不是【飞龙夺凤】。
  local use = player.room.logic:getCurrentEvent():findParent(GameEvent.UseCard)
  return use and use.data.card.name == CARD
end

local function destination(player, move, info)
  if not isDragon(info) then return end
  if move.from == player and (info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip) then
    if not usingDragon(player, move)
      and not (move.to == player and (move.toArea == Card.PlayerHand or move.toArea == Card.PlayerEquip)) then
      return Card.DrawPile
    end
  elseif move.toArea == Card.PlayerEquip or move.toArea == Card.DiscardPile then
    local owner = Origin.getOwner(player.room, move, info)
    if owner ~= nil and owner ~= player then return Card.PlayerHand end
  end
end

skill:addEffect(fk.BeforeCardsMove, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) then return false end
    for _, move in ipairs(data) do
      for _, info in ipairs(move.moveInfo) do
        if destination(player, move, info) then return true end
      end
    end
    return false
  end,
  on_refresh = function(self, event, target, player, data)
    -- 只拆出【飞龙夺凤】，原接收者不会短暂得到此牌。同批其余牌保持原去向。
    for index = #data, 1, -1 do
      local move = data[index]
      local keep, taken, bottom = {}, {}, {}
      for _, info in ipairs(move.moveInfo) do
        local area = destination(player, move, info)
        if area == Card.DrawPile then
          player.room:showCards({ info.cardId }, player, player)
          table.insert(bottom, info)
        elseif area == Card.PlayerHand then
          table.insert(taken, info)
        else
          table.insert(keep, info)
        end
      end
      if #bottom > 0 or #taken > 0 then
        move.moveInfo = keep
        if #keep == 0 then table.remove(data, index) end
      end
      if #taken > 0 then
        table.insert(data, MoveCardsData:new {
          from = move.from, to = player, toArea = Card.PlayerHand,
          moveReason = move.moveReason, proposer = move.proposer,
          moveVisible = false, moveInfo = taken, extra_data = move.extra_data,
        })
      end
      if #bottom > 0 then
        table.insert(data, MoveCardsData:new {
          from = player, toArea = Card.DrawPile, drawPilePosition = -1,
          moveReason = move.moveReason, proposer = move.proposer,
          skillName = skill.name, moveVisible = true, moveInfo = bottom, extra_data = move.extra_data,
        })
      end
    end
  end,
})

local function placedByTianyue(player, move)
  return move.from == player and move.toArea == Card.DrawPile
    and move.drawPilePosition == -1 and move.skillName == skill.name and #move.moveInfo > 0
end

skill:addEffect(fk.AfterCardsMove, {
  global = true,
  is_delay_effect = true,
  can_trigger = function(self, event, target, player, data)
    return not player.dead and table.find(data, function(move)
      return placedByTianyue(player, move)
    end) ~= nil
  end,
  on_trigger = function(self, event, target, player, data)
    for _, move in ipairs(data) do
      if placedByTianyue(player, move) then
        for _ = 1, #move.moveInfo do
          if not player.dead then player:drawCards(2, skill.name) end
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_em_shu001_2"] = "天钺",
  [":ziqiao__skill_em_shu001_2"] = "锁定技，其他角色的【飞龙夺凤】置入场上或弃牌堆时，改为你获得之；你不因使用【飞龙夺凤】而失去此牌时，你展示之并置于牌堆底，摸两张牌。",
}

return skill
