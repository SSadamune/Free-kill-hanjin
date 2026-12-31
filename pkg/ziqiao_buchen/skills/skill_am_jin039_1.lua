local skill = fk.CreateSkill { name = "ziqiao__skill_am_jin039_1", derived_piles = "ziqiao_wu" }
skill.ziqiaoImplemented = true
local Names = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.virtual_names"
local used = "ziqiao_wuhuo-turn"
skill:addEffect("viewas", {
  prompt = "#ziqiao_wuhuo-activate",
  pattern = ".", card_filter = Util.FalseFunc,
  interaction = function(self, player)
    local all = Names.available()
    return UI.CardNameBox { choices = player:getViewAsCardNames(self.name, all), all_choices = all }
  end,
  view_as = function(self, player, cards)
    local name = self.interaction.data
    if #cards > 0 or not table.contains(Names.available(), name) then return end
    local card = Fk:cloneCard(name)
    card.skillName = skill.name
    return card
  end,
  enabled_at_play = function(self, player) return player:getMark(used) == 0 end,
  enabled_at_response = function(self, player, response) return not response and player:getMark(used) == 0 end,
  before_use = function(self, player, use)
    local room = player.room
    if player:getMark(used) ~= 0 then return skill.name end
    room:setPlayerMark(player, used, 1)
    local judge = { who = player, reason = skill.name, pattern = ".", skipDrop = true }
    room:judge(judge)
    local card = judge.card
    if not card or room:getCardArea(card:getEffectiveId()) ~= Card.Processing then return skill.name end
    local duplicate = table.find(player:getPile("ziqiao_wu"), function(id) return Fk:getCardById(id).suit == card.suit end)
    if not player.dead and (card.name == use.card.name or not duplicate) then
      player:addToPile("ziqiao_wu", card:getEffectiveId(), true, skill.name)
    else
      room:moveCardTo(card, Card.DiscardPile, nil, fk.ReasonJudge, skill.name)
      return skill.name
    end
  end,
})
Fk:loadTranslationTable { ziqiao_wu = "巫" }

return skill
