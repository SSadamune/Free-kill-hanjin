local Hand = require "packages.qiao.pkg.qiao_generals.util.jin_basic"
local skill = fk.CreateSkill { name = "qiao__skill_qun060_2" }

skill:addEffect(fk.TargetConfirmed, {
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.from ~= p and not data.from.dead
      and (data.card.trueName == "slash" or data.card.type == Card.TypeTrick)
      and data:isOnlyTarget(p) and not data.use.qiao_shejian_multiple and Hand.canDiscardAllHand(p)
  end,
  on_use = function(self, event, target, p, data)
    local room, to = p.room, data.from
    if not Hand.canDiscardAllHand(p) then return end
    local count = Hand.discardAllHand(room, p, skill.name)
    if p.dead or to.dead then return end
    local n = math.min(count, #to:getCardIds("he"))
    local choices = { "qiao-shejian-damage" }
    if n > 0 then table.insert(choices, "qiao-shejian-discard") end
    if room:askToChoice(p, { choices = choices, skill_name = skill.name }) == "qiao-shejian-discard" then
      local ids = room:askToChooseCards(p, {
        target = to, flag = "he", min = n, max = n, skill_name = skill.name,
        prompt = "#qiao_shejian-discard::" .. to.id .. ":" .. skill.name .. ":" .. n,
      })
      room:throwCard(ids, skill.name, to, p)
    else
      room:damage { from = p, to = to, damage = 1, skillName = skill.name }
    end
  end,
})

return skill
