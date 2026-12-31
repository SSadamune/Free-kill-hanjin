local skill = fk.CreateSkill { name = "ziqiao__skill_am_jinwei003_1", tags = { Skill.Compulsory }, related_skills = { "ziqiao__skill_wei002_1" } }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local count = "@ziqiao_suzhi-turn"
local loan = "ziqiao_suzhi_langgu"
local langgu = "ziqiao__skill_wei002_1"

local function available(player)
  return player:hasSkill(skill.name) and player.room.current == player and player:getMark(count) < 3
end

skill:addEffect(fk.DamageCaused, {
  can_trigger = function(self, event, target, player, data)
    return target == player and available(player) and data.card
      and (data.card.trueName == "slash" or data.card.trueName == "duel")
  end,
  on_use = function(self, event, target, player, data)
    player.room:addPlayerMark(player, count, 1)
    data:changeDamage(1)
  end,
})

skill:addEffect(fk.CardUsing, {
  can_trigger = function(self, event, target, player, data)
    return target == player and available(player) and data.card.type == Card.TypeTrick
  end,
  on_use = function(self, event, target, player)
    player.room:addPlayerMark(player, count, 1)
    player:drawCards(1, skill.name)
  end,
})

local function owners(data, player)
  local list = {}
  for _, move in ipairs(data) do
    if move.from and move.from ~= player and move.moveReason == fk.ReasonDiscard
      and not move.from.dead and not move.from:isNude() and table.find(move.moveInfo, function(info)
        return info.fromArea == Card.PlayerEquip or info.fromArea == Card.PlayerHand
      end) then table.insertIfNeed(list, move.from) end
  end
  player.room:sortByAction(list)
  return list
end

skill:addEffect(fk.AfterCardsMove, {
  can_trigger = function(self, event, target, player, data)
    return available(player) and #owners(data, player) > 0
  end,
  on_use = function(self, event, target, player, data)
    for _, from in ipairs(owners(data, player)) do
      if not available(player) then break end
      if not from.dead and not from:isNude() then
        player.room:addPlayerMark(player, count, 1)
        B.take(player, from, skill.name)
      end
    end
  end,
})
skill:addEffect(fk.TurnEnd, {
  can_trigger = function(self, event, target, player)
    return target == player and available(player) and not player:hasSkill(langgu, true, true)
  end,
  on_use = function(self, event, target, player)
    player.room:setPlayerMark(player, loan, 1)
    player.room:handleAddLoseSkills(player, langgu, skill.name)
  end,
})
skill:addEffect(fk.TurnStart, {
  can_refresh = function(self, event, target, player)
    return target == player and player:getMark(loan) > 0
  end,
  on_refresh = function(self, event, target, player)
    player.room:setPlayerMark(player, loan, 0)
    player.room:handleAddLoseSkills(player, "-" .. langgu, skill.name)
  end,
})
Fk:loadTranslationTable { [count] = "夙智" }

return skill
