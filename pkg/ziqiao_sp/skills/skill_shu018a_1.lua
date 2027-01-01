-- SHU018A 蒋琬 · 备武
-- 你可以将装备区里一张不为本回合置入的牌当【无中生有】或【决斗】使用。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu018a_1",
}
skill.ziqiaoImplemented = true

local CARD_NAMES = { "ex_nihilo", "ziqiao__duel" }

local function oldEquipIds(player)
  local blocked = player:getTableMark(SP.EQUIPPED_THIS_TURN)
  return table.filter(player:getCardIds("e"), function(cid)
    return not table.contains(blocked, cid)
  end)
end

local function availableChoices(player)
  local choices = {}
  for _, name in ipairs(CARD_NAMES) do
    local card = Fk:cloneCard(name)
    card.skillName = skill.name
    if player:canUseOrResponseInCurrent(card) then
      table.insert(choices, name)
    end
  end
  return choices
end

skill:addEffect("viewas", {
  anim_type = "drawcard",
  pattern = "ex_nihilo,duel",
  prompt = "#ziqiao__skill_shu018a_1-prompt",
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
    return table.contains(oldEquipIds(player), to_select)
  end,
  view_as = function(self, player, cards)
    if #cards ~= 1 then return nil end
    local name = self.interaction and self.interaction.data
    if not table.contains(CARD_NAMES, name) then return nil end
    local card = Fk:cloneCard(name)
    card:addSubcard(cards[1])
    card.skillName = skill.name
    return card
  end,
  enabled_at_play = function(self, player)
    return #oldEquipIds(player) > 0 and #availableChoices(player) > 0
  end,
  enabled_at_response = function(self, player, response)
    return not response and #oldEquipIds(player) > 0 and #availableChoices(player) > 0
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu018a_1-prompt"] = "备武：将装备区里一张不为本回合置入的牌当【无中生有】或【决斗】使用",
}

return skill
