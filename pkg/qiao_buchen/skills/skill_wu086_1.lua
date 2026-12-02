local skill = fk.CreateSkill { name = "qiao__skill_wu086_1" }
skill.qiaoImplemented = true
local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"
skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, p, data)
    local card = data.card
    return p:hasSkill(skill.name)
      and #data.tos == 1
      and data.tos[1] ~= p
      and not data.tos[1].dead
      and not (card:isVirtual() and #card.subcards > 0)
      and (card.trueName == "duel" or card.trueName == "slash" and card.color == Card.Red)
  end,
  on_cost = function(self, event, target, p, data)
    local to = data.tos[1]
    local names = C.concreteNames("slash")
    table.insertTable(names, C.concreteNames("duel"))
    local use = C.askToUseCard(
      p.room,
      p,
      {
        names = names,
        pattern = "slash,duel",
        cancelable = true,
        skill_name = skill.name,
        policy = C.bypassDistance(),
        extra_data = { exclusive_targets = { to.id } },
        prompt = "#qiao_wujing-heji::" .. to.id,
      }
    )
    if use and #use.tos == 1 and use.tos[1] == to then
      event:setCostData(self, { use = use })
      return true
    end
  end,
  on_use = function(self, event, target, p)
    p.room:useCard(event:getCostData(self).use)
    if not p.dead then p:drawCards(1, skill.name) end
  end,
})
Fk:loadTranslationTable {
  ["#qiao_wujing-heji"] = "合击：对 %dest 使用一张【杀】或【决斗】，然后摸一张牌",
}

return skill
