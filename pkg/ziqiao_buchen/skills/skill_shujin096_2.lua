local skill = fk.CreateSkill { name = "ziqiao__skill_shujin096_2" }
skill.ziqiaoImplemented = true
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local Reuse = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.data.reuse"
A.registerEffect("ziqiao_siju_unoffsetable", {apply = function(room, use) use.unoffsetableList = table.simpleClone(room:getPresentPlayers()) end})
local function names()
  local all = {}
  for name, card in pairs(Fk.all_card_types) do
    if name:startsWith("ziqiao__") and not card.shell and not card.is_derived and Reuse.cards[name] and card.type == Card.TypeTrick and J.isDamageCard(card) then table.insert(all, name) end
  end
  table.sort(all)
  return all
end

--- 卡名图片框对个别牌名显示空文字；这里用牌名译文作为下拉选项，
--- 结算时再反查回实际牌名，保证选择框始终有可读文字。
local function labelOf(name)
  local label = Fk:translate(name)
  return type(label) == "string" and label ~= "" and label ~= name and label or name
end

local function labelsFor(p)
  local labels = {}
  for _, name in ipairs(p:getViewAsCardNames(skill.name, names())) do
    table.insert(labels, labelOf(name))
  end
  return labels
end

local function nameOf(label)
  for _, name in ipairs(names()) do
    if labelOf(name) == label or name == label then return name end
  end
end

skill:addEffect("viewas", {
  prompt = "#ziqiao_siju-activate",
  card_filter = Util.FalseFunc, pattern = ".",
  interaction = function(self, p)
    local labels = labelsFor(p)
    if #labels > 0 then return UI.ComboBox { choices = labels, default = labels[1] } end
  end,
  view_as = function(self, p, cards)
    local name = nameOf(self.interaction.data)
    if name == nil or #cards ~= 0 or not table.contains(names(), name) then return end
    local card = Fk:cloneCard(name)
    card.skillName = skill.name
    A.setCardEntries(card, {{condition = "gujun", effect = "ziqiao_siju_unoffsetable"}})
    return card
  end,
  before_use = function(self, p, use)
    if not p.faceup then Fk:loadTranslationTable { ziqiao_adaptation_ziqiao_siju_unoffsetable = "不可抵消" }

return skill.name end
    p:turnOver()
    if p.dead or p.faceup then Fk:loadTranslationTable { ziqiao_adaptation_ziqiao_siju_unoffsetable = "不可抵消" }

return skill.name end
  end,
  enabled_at_play = function(self, p) return p.faceup end,
  enabled_at_response = Util.FalseFunc,
})

Fk:loadTranslationTable { ziqiao_adaptation_ziqiao_siju_unoffsetable = "不可抵消" }

return skill
