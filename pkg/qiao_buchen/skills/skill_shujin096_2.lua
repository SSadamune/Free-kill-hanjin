local skill = fk.CreateSkill { name = "qiao__skill_shujin096_2" }
skill.qiaoImplemented = true
local A = require "packages.qiao.pkg.qiao_mode.rules.adaptation"
local J = require "packages.qiao.pkg.qiao_generals.util.jin_adaptation"
local Reuse = require "packages.qiao.pkg.qiao_cards.data.reuse"
A.registerEffect("qiao_siju_unoffsetable", {apply = function(room, use) use.unoffsetableList = table.simpleClone(room:getPresentPlayers()) end})
local function names()
  local all = {}
  for name, card in pairs(Fk.all_card_types) do
    if name:startsWith("qiao__") and not card.shell and not card.is_derived and Reuse.cards[name] and card.type == Card.TypeTrick and J.isDamageCard(card) then table.insert(all, name) end
  end
  table.sort(all)
  return all
end
skill:addEffect("viewas", {
  prompt = "#qiao_siju-activate",
  card_filter = Util.FalseFunc, pattern = ".",
  interaction = function(self, p)
    local all = names()
    local choices = p:getViewAsCardNames(skill.name, all)
    if #choices > 0 then return UI.CardNameBox {choices = choices, all_choices = all} end
  end,
  view_as = function(self, p, cards)
    local name = self.interaction.data
    if #cards ~= 0 or not table.contains(names(), name) then return end
    local card = Fk:cloneCard(name)
    card.skillName = skill.name
    A.setCardEntries(card, {{condition = "gujun", effect = "qiao_siju_unoffsetable"}})
    return card
  end,
  before_use = function(self, p, use)
    if not p.faceup then Fk:loadTranslationTable { qiao_adaptation_qiao_siju_unoffsetable = "不可抵消" }

return skill.name end
    p:turnOver()
    if p.dead or p.faceup then Fk:loadTranslationTable { qiao_adaptation_qiao_siju_unoffsetable = "不可抵消" }

return skill.name end
  end,
  enabled_at_play = function(self, p) return p.faceup end,
  enabled_at_response = Util.FalseFunc,
})

Fk:loadTranslationTable { qiao_adaptation_qiao_siju_unoffsetable = "不可抵消" }

return skill
