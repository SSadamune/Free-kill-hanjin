local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_hanwei031_1", tags = {Skill.Compulsory} }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local SlashTiming = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local mark = "ziqiao_xuelu-turn"
local function remaining(p)
  return (SlashTiming.remainingUses(p, Player.HistoryTurn))
end
skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, p, data)
    return p == target and p.room.current == p and data.card.type == Card.TypeTrick and p:hasSkill(skill.name) and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0
  end,
  on_use = function(self, event, target, p)
    local ids = p.room:askToDiscard(p, {
      min_num = 1, max_num = 1, include_equip = true, skill_name = skill.name, cancelable = false,
      prompt = "#ziqiao_xuelu-discard",
    })
    if not ids[1] then return end
    p.room:addPlayerMark(p, mark, 1)
    local card = Fk:getCardById(ids[1])
    if card.color == Card.Red and card.type == Card.TypeBasic and not p.dead then p:drawCards(1, skill.name) end
  end,
})
skill:addEffect("targetmod", {
  residue_func = function(self, p, sk, scope, card)
    if scope == Player.HistoryPhase and card and card.trueName == "slash" then return p:getMark(mark) end
    return 0
  end,
})
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return p == target and p.phase == Player.Finish and p:hasSkill(skill.name) and remaining(p) > 0
      and table.find(p.room:getOtherPlayers(p), function(to) return not to:isNude() end)
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    local targets = table.filter(room:getOtherPlayers(p), function(other) return not other:isNude() end)
    local to = B.choose(p, targets, skill.name, "#ziqiao_xuelu-target:::" .. remaining(p), true)
    if not to then return end
    local cap = math.min(#to:getCardIds("he"), remaining(p))
    local ids = room:askToChooseCards(p, {
      target = to, flag = "he", min = 1, max = cap, skill_name = skill.name,
      prompt = "#ziqiao_xuelu-cards::" .. to.id .. ":" .. skill.name .. ":" .. cap,
    })
    room:throwCard(ids, skill.name, to, p)
  end,
})

return skill
