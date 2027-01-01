local skill = fk.CreateSkill { name = "ziqiao__zhanjue" }
local mark = "ziqiao_zhanjue_draw-phase"
skill.ziqiaoImplemented = true
skill:addEffect("viewas", {
  pattern = "duel", card_filter = Util.FalseFunc,
  prompt = "#ziqiao-zhanjue",
  view_as = function(self, p, cards)
    if #cards ~= 0 or p:isKongcheng() or p:getMark(mark) >= 2 then return end
    local duel = Fk:cloneCard("ziqiao__duel")
    duel:addSubcards(p:getCardIds("h"))
    duel.skillName = skill.name
    return duel
  end,
  enabled_at_play = function(self, p) return not p:isKongcheng() and p:getMark(mark) < 2 end,
  enabled_at_response = function(self, p, response)
    return not response and not p:isKongcheng() and p:getMark(mark) < 2
  end,
})
skill:addEffect(fk.CardUseFinished, {
  is_delay_effect = true,
  can_trigger = function(self, event, target, p, data)
    return target == p and table.contains(data.card.skillNames, skill.name)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    local room = p.room
    if not p.dead then room:addPlayerMark(p, mark, #p:drawCards(1, skill.name)) end
    local hurt = table.filter(room:getPresentPlayers(), function(q) return (data.damageDealt or {})[q] ~= nil end)
    room:sortByAction(hurt)
    for _, q in ipairs(hurt) do
      local drawn = q:drawCards(1, skill.name)
      if q == p then room:addPlayerMark(p, mark, #drawn) end
    end
  end,
})
Fk:loadTranslationTable {
  [skill.name] = "战绝",
  [":" .. skill.name] = "你可以将所有手牌当【决斗】使用，然后你与受到此牌伤害的角色各摸一张牌，若你以此法摸过至少两张牌，此阶段此技能失效。",
  ["#ziqiao-zhanjue"] = "战绝：将所有手牌当【决斗】使用",
}
return skill
