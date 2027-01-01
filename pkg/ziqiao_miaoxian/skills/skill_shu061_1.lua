local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.exchange"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu061_1" }
local mark = "ziqiao_qirang-turn"
local types = { [Card.TypeBasic] = "基本", [Card.TypeTrick] = "锦囊", [Card.TypeEquip] = "装备" }

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player)
    return target ~= player and target.phase == Player.Play and player:hasSkill(skill.name)
      and not player:isNude() and player:usedSkillTimes(skill.name, Player.HistoryRound) == 0
  end,
  on_cost = function(self, event, target, player)
    local cards = player.room:askToCards(player, {
      min_num = 1, max_num = 1, include_equip = true, cancelable = true,
      skill_name = skill.name, prompt = "#ziqiao-qirang",
    })
    if #cards ~= 1 then return false end
    event:setCostData(self, { cards = cards })
    return true
  end,
  on_use = function(self, event, target, player)
    local id = event:getCostData(self).cards[1]
    if not table.contains(player:getCardIds("he"), id) then return end
    local card = Fk:getCardById(id)
    local color = card.color == Card.Red and "红" or (card.color == Card.Black and "黑" or "无色")
    player.room:setPlayerMark(player, mark, {
      number = card.number, color = card.color, type = card.type,
      label = color .. card:getNumberStr() .. types[card.type],
    })
    player:showCards(id)
    if Present.isPresent(player) then Exchange.run(player, skill.name, 3, id) end
  end,
})

skill:addEffect(fk.TurnEnd, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, player)
    return Present.isPresent(player) and player:getMark(mark) ~= 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    local room, shown = player.room, player:getMark(mark)
    local ids = room:getNCards(1)
    if #ids > 0 then
      room:turnOverCardsFromDrawPile(player, ids, skill.name)
      local top, n = Fk:getCardById(ids[1]), 0
      for _, field in ipairs({ "number", "color", "type" }) do
        if top[field] == shown[field] then n = n + 1 end
      end
      if n > 0 and Present.isPresent(player) then player:drawCards(n, skill.name) end
      room:cleanProcessingArea(ids, skill.name)
    end
    room:setPlayerMark(player, mark, 0)
  end,
})

Fk:loadTranslationTable { ["#ziqiao-qirang"] = "祈禳：你可以展示一张牌，卜算3并用展示牌交换一张卜算牌" }
return skill
