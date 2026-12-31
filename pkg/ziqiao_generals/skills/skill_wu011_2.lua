-- WU011 小乔 · 红颜
--
-- 锁定技，你的黑桃牌和黑桃判定牌视为红桃牌。用锁视（filter）实现：手牌、
-- 装备区和判定牌在花色相关结算中呈现为红桃；判定事件额外允许非自己拥有的
-- 判定牌。黑桃牌离开小乔后按新持有者重新过滤，不会把红桃身份带走。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu011_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

-- 技能增减时引擎只重算手牌。原地的黑桃装备也要重算，并让客户端同步筛选结果。
local function refreshEquipment(self, player)
  for _, id in ipairs(player:getCardIds(Player.Equip)) do
    if Fk:getCardById(id, true).suit == Card.Spade then
      player.room:filterCard(id, player)
    end
  end
end
skill:addAcquireEffect(refreshEquipment)
skill:addLoseEffect(refreshEquipment)

local function ownedByPlayer(player, id)
  return table.contains(player:getCardIds(Player.Hand), id)
    or table.contains(player:getCardIds(Player.Equip), id)
end

skill:addEffect("filter", {
  mute = true,
  card_filter = function(self, card, player, isJudgeEvent)
    if card == nil or card.suit ~= Card.Spade or player == nil then return false end
    if not player:hasSkill(skill.name) then return false end
    return isJudgeEvent or ownedByPlayer(player, card.id)
  end,
  view_as = function(self, player, card)
    -- 与上游红颜同样按注册牌型克隆，保留实体牌所属包及技能／装备特性。
    -- 逐实体汉晋信息（牌位、应变、合纵等）只挂在 extra_data 上，不随牌型
    -- 注册：显式复制一份，锁视牌读取时不触及原实体。
    local newCard = Fk:cloneCard(card.name, Card.Heart, card.number)
    if card.extra_data then
      newCard.extra_data = table.simpleClone(card.extra_data)
    end
    return newCard
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wu011_2"] = "红颜",
  [":ziqiao__skill_wu011_2"] = "锁定技，你的黑桃牌和黑桃判定牌视为红桃牌。",
}

return skill
