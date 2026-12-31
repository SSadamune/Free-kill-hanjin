local skill = fk.CreateSkill { name = "ziqiao__skill_wu086_1" }
skill.ziqiaoImplemented = true
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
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
        prompt = "#ziqiao_wujing-heji::" .. to.id,
      }
    )
    if use and #use.tos == 1 and use.tos[1] == to then
      event:setCostData(self, { use = use })
      return true
    end
  end,
  on_use = function(self, event, target, p)
    local use = event:getCostData(self).use
    -- 先摸一张：这张追击牌自身的 CardUseFinished 可能再次触发合击。若把摸牌
    -- 放在 room:useCard 之后，第一次的摸牌会被第二次追击压后，出现两张杀都
    -- 结算完才一起摸两张。
    if not p.dead then p:drawCards(1, skill.name) end
    p.room:useCard(use)
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_wujing-heji"] = "合击：对 %dest 使用一张【杀】或【决斗】，然后摸一张牌",
}

return skill
