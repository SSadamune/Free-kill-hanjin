local M = require "packages.qiao.pkg.qiao_buchen.middle.common"
local skill = fk.CreateSkill { name = "qiao__skill_shuwu081_1", tags = { Skill.Compulsory } }
skill.qiaoImplemented = true

local mark = "qiao_weigu_suits-turn"
local function resolve(self, event, target, p, data)
  local canDiscard = table.find(p:getCardIds("he"), function(id)
    return not p:prohibitDiscard(id)
  end)
  local ids
  if
    canDiscard
    and p.room:askToChoice(p, { choices = { "draw1", "discard1" }, skill_name = skill.name, prompt = "#qiao_weigu-choice" }) == "discard1"
  then
    ids = M.discard(p, skill.name, "#qiao_weigu-discard", 1)
  else
    ids = p:drawCards(1, skill.name)
    if #ids > 0 and M.present(p) then
      p:showCards(ids)
    end
  end
  if ids[1] then
    local suit = Fk:getCardById(ids[1]).suit
    if suit == Card.NoSuit then
      return
    end
    for _, to in ipairs({ data.from, data.to }) do
      p.room:addTableMarkIfNeed(to, mark, suit)
    end
  end
end
skill:addEffect(fk.TargetSpecified, {
  can_trigger = function(self, event, target, p, data)
    return p == target and data.firstTarget and p:hasSkill(skill.name) and data.card.trueName == "slash"
  end,
  on_use = resolve,
})
skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.card.trueName == "slash"
  end,
  on_use = resolve,
})
skill:addEffect("prohibit", {
  prohibit_use = function(self, p, card)
    return table.contains(p:getTableMark(mark), card.suit)
  end,
})

return skill
