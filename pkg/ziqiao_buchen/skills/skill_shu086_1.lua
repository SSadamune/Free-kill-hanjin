local skill = fk.CreateSkill { name = "ziqiao__skill_shu086_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local pile = "ziqiao_liuba_bi"
local function diamonds(room, data)
  return table.filter(B.discarded(room, data), function(id) return Fk:getCardById(id).suit == Card.Diamond end)
end
skill:addEffect(fk.AfterCardsMove, {
  can_trigger = function(self, event, target, p, data) return p:hasSkill(skill.name) and #diamonds(p.room, data) > 0 end,
  on_cost = function(self, event, target, p, data)
    local ids = diamonds(p.room, data)
    local chosen = p.room:askToCards(p, {
      min_num = 1, max_num = #ids, expand_pile = ids, pattern = tostring(Exppattern{id = ids}), skill_name = skill.name, cancelable = true,
      prompt = "#ziqiao_liuzhuan-store",
    })
    if chosen[1] then event:setCostData(self, {cards = chosen}) return true end
  end,
  on_use = function(self, event, target, p)
    local ids = table.filter(event:getCostData(self).cards, function(id) return p.room:getCardArea(id) == Card.DiscardPile end)
    p:addToPile(pile, ids, true, skill.name)
  end,
})
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p) return p == target and p.phase == Player.Finish and p:hasSkill(skill.name) and #p:getPile(pile) > 0 end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p)
    local room, ids = p.room, p:getPile(pile)
    room:moveCardTo(ids, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, skill.name)
    local n, name = #ids, "ex_nihilo"
    local card = Fk:cloneCard(name)
    local tos = table.filter(room:getPresentPlayers(), function(to) return not p:isProhibited(to, card) end)
    if #tos < n or p.dead then return end
    tos = room:askToChoosePlayers(p, {
      targets = tos, min_num = n, max_num = n, cancelable = false, skill_name = skill.name,
      prompt = "#ziqiao_liuzhuan-targets:::" .. n,
    })
    C.useVirtualCard(room, p, name, nil, tos, skill.name, true, nil, C.explicit({}, {fixed_targets = tos, min_targets = n, max_targets = n}))
  end,
})
Fk:loadTranslationTable {ziqiao_liuba_bi = "币"}

return skill
