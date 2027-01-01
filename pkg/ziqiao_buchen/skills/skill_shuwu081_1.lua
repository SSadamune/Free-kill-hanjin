local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_shuwu081_1", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true

local function resolve(self, event, target, p, data)
  local payment = {min_num = 1, max_num = 1, include_equip = true, skill_name = skill.name,
    discard_mode = "cost", cancelable = false, prompt = "#ziqiao_weigu-discard"}
  local canDiscard = Discard.check(p, payment).executable
  local suit
  if
    canDiscard
    and p.room:askToChoice(p, { choices = { "draw1", "discard1" }, skill_name = skill.name, prompt = "#ziqiao_weigu-choice" }) == "discard1"
  then
    payment.skip = true
    local ids = p.room:askToDiscard(p, payment)
    if not ids[1] then return end
    suit = Fk:getCardById(ids[1]).suit
    if Discard.discardAndCount(p, ids, skill.name) == 0 then return end
  else
    local ids = p:drawCards(1, skill.name)
    if #ids > 0 and M.present(p) then
      p:showCards(ids)
    end
    if ids[1] then suit = Fk:getCardById(ids[1]).suit end
  end
  if suit and suit ~= Card.NoSuit then
    for _, to in ipairs({ data.from, data.to }) do
      p.room:addTableMarkIfNeed(to, M.WEIGU_SUITS, suit)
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
    return table.contains(p:getTableMark(M.WEIGU_SUITS), card.suit)
  end,
})

return skill
