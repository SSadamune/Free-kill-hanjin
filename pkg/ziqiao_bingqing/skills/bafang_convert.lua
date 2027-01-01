local Y = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_yuanshao"
local skill = fk.CreateSkill { name = Y.entry }
skill.ziqiaoImplemented = true
local function mark(i) return "ziqiao_bafang_" .. i .. "-turn" end
local function materials(p)
  local ids = p:getHandlyIds()
  table.insertTableIfNeed(ids, p:getCardIds("e"))
  return table.filter(ids, function(id) return Y.marked(p, id) end)
end
local function names(p)
  local n = #materials(p)
  return table.filter(Y.results, function(name)
    local i = table.indexOf(Y.results, name)
    local card = Fk:cloneCard(name)
    card.skillName = skill.name
    return i <= n and p:getMark(mark(i)) == 0 and not p:prohibitUse(card)
      and p:canUseOrResponseInCurrent(card, {})
  end)
end
skill:addEffect("viewas", {
  card_num = function(self) return math.max(0, table.indexOf(Y.results, self.interaction.data)) end,
  handly_pile = true,
  pattern = "fire_attack,fight_together,threaten_emperor",
  interaction = function(self, p)
    local list = names(p)
    if #list > 0 then return UI.ComboBox{ choices = list, default = list[1] } end
  end,
  card_filter = function(self, p, id, selected)
    return #selected < table.indexOf(Y.results, self.interaction.data) and table.contains(materials(p), id)
  end,
  view_as = function(self, p, ids)
    local name = self.interaction.data
    if not table.contains(names(p), name) or #ids ~= table.indexOf(Y.results, name)
      or not table.every(ids, function(id) return table.contains(materials(p), id) end) then return end
    local card = Fk:cloneCard(name)
    card:addSubcards(ids)
    card.skillName = skill.name
    return card
  end,
  before_use = function(self, p, use)
    local i = table.indexOf(Y.results, use.card.name)
    if i < 1 or #use.card.subcards ~= i or p:getMark(mark(i)) ~= 0 or not Y.eligible(p)
      or not table.every(use.card.subcards, function(id) return table.contains(materials(p), id) end) then return skill.name end
    p.room:setPlayerMark(p, mark(i), 1)
  end,
  enabled_at_play = function(self,p) return Y.eligible(p) and #names(p) > 0 end,
  enabled_at_response = function(self,p,response) return not response and Y.eligible(p) and #names(p) > 0 end,
})
Fk:loadTranslationTable{
  [skill.name] = "八方讨贼檄",
  [":" .. skill.name] = "每回合每项限一次，你可以将一至三张有合纵标记的牌分别当【火攻】、【勠力同心】或【挟天子以令诸侯】使用。",
}
return skill
