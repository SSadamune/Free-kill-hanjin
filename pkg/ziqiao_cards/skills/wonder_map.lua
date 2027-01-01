local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill {
  name = "ziqiao__wonder_map_skill",
  tags = { Skill.Compulsory },
  attached_equip = "ziqiao__wonder_map",
}

Fk:loadTranslationTable {
  ["ziqiao__wonder_map_skill"] = "天机图",
  ["#ziqiao__wonder_map-discard"] = "天机图：弃置一张其他牌",
}

skill:addEffect(fk.AfterCardsMove, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if player.dead then return end
    for _, move in ipairs(data) do
      if move.to == player and move.toArea == Card.PlayerEquip then
        for _, info in ipairs(move.moveInfo) do
          if Fk:getCardById(info.cardId).name == skill.attached_equip then
            return Fk.skills[skill.name]:isEffectable(player)
          end
        end
      end
    end
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local ids = {}
    for _, move in ipairs(data) do
      if move.to == player and move.toArea == Card.PlayerEquip then
        for _, info in ipairs(move.moveInfo) do
          if Fk:getCardById(info.cardId).name == skill.attached_equip then
            table.insertIfNeed(ids, info.cardId)
          end
        end
      end
    end
    local candidates = table.filter(Discard.discardableCards(player, {include_equip = true, skill_name = skill.name}), function(id)
      return not table.contains(ids, id)
    end)
    if #candidates == 0 then return end
    room:askToDiscard(player, {
      min_num = 1,
      max_num = 1,
      include_equip = true,
      pattern = tostring(Exppattern { id = candidates }),
      skill_name = skill.name,
      prompt = "#ziqiao__wonder_map-discard",
      cancelable = false,
    })
  end,
})

skill:addEffect(fk.AfterCardsMove, {
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if player.dead or player:getHandcardNum() > 4 then return end
    for _, move in ipairs(data) do
      if move.from == player then
        for _, info in ipairs(move.moveInfo) do
          if info.fromArea == Card.PlayerEquip
            and Fk:getCardById(info.cardId).name == skill.attached_equip then
            return Fk.skills[skill.name]:isEffectable(player)
          end
        end
      end
    end
  end,
  on_use = function(self, event, target, player)
    player:drawCards(5 - player:getHandcardNum(), skill.name)
  end,
})

return skill
