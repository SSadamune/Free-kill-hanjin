local skill = fk.CreateSkill { name = "qiao__skill_shuqun072_1" }
skill.qiaoImplemented = true
local O = require "packages.qiao.pkg.qiao_mode.rules.only_as"
local CardMarks = require "packages.qiao.pkg.qiao_buchen.card_marks"
O.define("qiao_fenao", {prohibit_label = skill.name, conversions = {{name = "ex_nihilo", modes = {"use"}}}, direct_zones = {"hand"}, view_zones = {"hand"}})
O.addViewAsEffect(skill, "qiao_fenao", "#qiao_fenao-use")
local function uid(p) return skill.name .. ":" .. p.id end
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p) return target == p and p:hasSkill(skill.name) and not p:isKongcheng() and p:getHandcardNum() <= p.maxHp end,
  on_cost = function(self, event, target, p) return p.room:askToSkillInvoke(p, {
    skill_name = skill.name,
    prompt = "#qiao_fenao-show",
  }) end,
  on_use = function(self, event, target, p)
    local cards = p:getCardIds("h")
    p:showCards(cards)
    local previous = O.getSource(p.room, uid(p))
    if previous then table.insertTableIfNeed(cards, previous.cards or {}) end
    O.addSource(p.room, {id = uid(p), def = "qiao_fenao", holder = p, cards = cards})
    CardMarks.syncCards(p.room, cards)
  end,
})
skill:addEffect(fk.TurnEnd, {
  can_refresh = function(self, event, target, p) return p == target and O.getSource(p.room, uid(p)) ~= nil end,
  on_refresh = function(self, event, target, p)
    local src = O.getSource(p.room, uid(p))
    local cards = src and table.simpleClone(src.cards or {}) or {}
    O.removeSource(p.room, uid(p))
    CardMarks.syncCards(p.room, cards)
  end,
})
Fk:loadTranslationTable {["#qiao_fenao-use"] = "忿傲：将已展示的手牌当【无中生有】使用"}

return skill
