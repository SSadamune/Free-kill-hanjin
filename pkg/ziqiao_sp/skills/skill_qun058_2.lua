-- QUN058 卑弥呼 · 鬼术
-- 你可以将一张黑桃手牌当【远交近攻】或【知己知彼】使用
-- （不可与你本回合上一次以此法使用的牌相同）。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun058_2",
}
skill.ziqiaoImplemented = true
skill.ziqiao_exchange_marks = { SP.GUISHU_LAST }

local CARD_NAMES = { "ziqiao__befriend_attacking", "ziqiao__known_both" }

local function hasSpadeHand(player)
  for _, cid in ipairs(player:getHandlyIds()) do
    local card = Fk:getCardById(cid)
    if card and card.suit == Card.Spade then return true end
  end
  return false
end

local function availableChoices(player)
  local last = player:getMark(SP.GUISHU_LAST)
  local choices = {}
  for _, name in ipairs(CARD_NAMES) do
    if name ~= last then
      local card = Fk:cloneCard(name)
      card.skillName = skill.name
      if player:canUseOrResponseInCurrent(card) then
        table.insert(choices, name)
      end
    end
  end
  return choices
end

skill:addEffect("viewas", {
  anim_type = "control",
  pattern = "befriend_attacking,known_both",
  prompt = "#ziqiao__skill_qun058_2-prompt",
  handly_pile = true,
  interaction = function(self, player)
    local choices = availableChoices(player)
    if #choices == 0 then return nil end
    return UI.CardNameBox {
      choices = choices,
      all_choices = CARD_NAMES,
    }
  end,
  card_filter = function(self, player, to_select, selected)
    if #selected > 0 then return false end
    if not table.contains(player:getHandlyIds(), to_select) then return false end
    local card = Fk:getCardById(to_select)
    return card ~= nil and card.suit == Card.Spade
  end,
  view_as = function(self, player, cards)
    if #cards ~= 1 then return nil end
    local name = self.interaction and self.interaction.data
    if not table.contains(CARD_NAMES, name) or name == player:getMark(SP.GUISHU_LAST) then
      return nil
    end
    local card = Fk:cloneCard(name)
    card:addSubcard(cards[1])
    card.skillName = skill.name
    return card
  end,
  before_use = function(self, player, use)
    if use and use.card then
      player.room:setPlayerMark(player, SP.GUISHU_LAST, use.card.name)
    end
  end,
  enabled_at_play = function(self, player)
    return hasSpadeHand(player) and #availableChoices(player) > 0
  end,
  enabled_at_response = function(self, player, response)
    return false
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun058_2-prompt"] = "鬼术：将一张黑桃手牌当【远交近攻】或【知己知彼】使用",
}

return skill
