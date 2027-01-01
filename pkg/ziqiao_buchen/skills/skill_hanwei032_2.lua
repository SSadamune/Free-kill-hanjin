local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_hanwei032_2" }
skill.ziqiaoImplemented = true
skill:addEffect(fk.Damaged, {
  can_trigger = function(self, event, target, p) return target == p and p:hasSkill(skill.name) and Discard.discardableCount(p, {include_equip = true, skill_name = skill.name}) > 0 end,
  on_cost = function(self, event, target, p)
    local ids = p.room:askToDiscard(
      p,
      { min_num = 1, max_num = 2, include_equip = true, cancelable = true, skill_name = skill.name, skip = true, prompt = "#ziqiao_liejie-cost" }
    )
    if #ids == 0 then return false end
    event:setCostData(self, { cards = ids })
    return true
  end,
  on_use = function(self, event, target, p, data)
    local room, ids = p.room, event:getCostData(self).cards
    local redIds = table.filter(ids, function(id) return Fk:getCardById(id).color == Card.Red end)
    local count, discarded = Discard.discardAndCount(p, ids, skill.name)
    if p.dead or count == 0 then return end
    local red = #table.filter(redIds, function(id) return discarded[id] end)
    p:drawCards(count, skill.name)
    local source = data.from
    if red == 0 or p.dead or not source or source.dead then return end
    local payment = {min_num = red, max_num = red, discard_mode = "cost", include_equip = true,
      cancelable = false, skill_name = skill.name, prompt = "#ziqiao_liejie-pay:::" .. red}
    if
      Discard.check(source, payment).executable
      and room:askToChoice(
          source,
          {
            choices = { "ziqiao_liejie_draw", "ziqiao_liejie_discard" },
            skill_name = skill.name,
            prompt = "#ziqiao_liejie-choice:" .. p.id .. "::" .. red,
          }
        )
        == "ziqiao_liejie_discard"
    then
      room:askToDiscard(source, payment)
    else
      p:drawCards(red, skill.name)
    end
  end,
})
Fk:loadTranslationTable {
  ["ziqiao_liejie_draw"] = "令其摸牌",
  ["ziqiao_liejie_discard"] = "自己弃牌",
  ["#ziqiao_liejie-choice"] = "烈节：令 %src 摸 %arg 张牌，或你弃置等量的牌",
}

return skill
