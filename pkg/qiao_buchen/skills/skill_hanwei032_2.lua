local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "qiao__skill_hanwei032_2" }
skill.qiaoImplemented = true
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p) return target == p and p:hasSkill(skill.name) and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0 end,
  on_cost = function(self, event, target, p)
    local ids = p.room:askToDiscard(
      p,
      { min_num = 1, max_num = 2, include_equip = true, cancelable = true, skill_name = skill.name, skip = true, prompt = "#qiao_liejie-cost" }
    )
    if #ids == 0 then return false end
    event:setCostData(self, { cards = ids })
    return true
  end,
  on_use = function(self, event, target, p, data)
    local room, ids = p.room, event:getCostData(self).cards
    local red = #table.filter(ids, function(id) return Fk:getCardById(id).color == Card.Red end)
    room:throwCard(ids, skill.name, p, p)
    if p.dead then return end
    p:drawCards(#ids, skill.name)
    local source = data.from
    if red == 0 or p.dead or not source or source.dead then return end
    local legal = Discard.discardableCards(source, {include_equip = true, skill_name = skill.name})
    if
      #legal >= red
      and room:askToChoice(
          source,
          {
            choices = { "qiao_liejie_draw", "qiao_liejie_discard" },
            skill_name = skill.name,
            prompt = "#qiao_liejie-choice:" .. p.id .. "::" .. red,
          }
        )
        == "qiao_liejie_discard"
    then
      room:askToDiscard(
        source,
        { min_num = red, max_num = red, include_equip = true, cancelable = false, skill_name = skill.name, prompt = "#qiao_liejie-pay:::" .. red }
      )
    else
      p:drawCards(red, skill.name)
    end
  end,
})
Fk:loadTranslationTable {
  ["qiao_liejie_draw"] = "令其摸牌",
  ["qiao_liejie_discard"] = "自己弃牌",
  ["#qiao_liejie-choice"] = "烈节：令 %src 摸 %arg 张牌，或你弃置等量的牌",
}

return skill
