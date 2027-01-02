local skill = fk.CreateSkill { name = "ziqiao__skill_jinwei030_2" }
skill.ziqiaoImplemented = true
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local H = require "packages.hegemony.util"
skill:addEffect(fk.EnterDying, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name) and target ~= p and Present.isPresent(target)
      and H.isBigKingdomPlayer(target) and not p:isKongcheng() and not target:isKongcheng()
  end,
  on_cost = function(self, event, target, p)
    local cards = p.room:askToCards(p, {
      min_num = 1, max_num = 1, include_equip = false, skill_name = skill.name, cancelable = true,
      prompt = "#ziqiao_tongjun-offer::" .. target.id,
    })
    if cards[1] then event:setCostData(self, {cards = cards}) return true end
  end,
  on_use = function(self, event, target, p)
    local room = p.room
    local own = event:getCostData(self).cards[1]
    if not Present.isPresent(target) or not table.contains(p:getCardIds("h"), own) or target:isKongcheng() then return end
    local other = room:askToChooseCard(p, {
      target = target, flag = "h", skill_name = skill.name,
      prompt = "#ziqiao_tongjun-take::" .. target.id .. ":" .. skill.name,
    })
    room:moveCards(
      {ids = {own}, from = p, to = target, toArea = Card.PlayerHand, moveReason = fk.ReasonExchange, skillName = skill.name},
      {ids = {other}, from = target, to = p, toArea = Card.PlayerHand, moveReason = fk.ReasonExchange, skillName = skill.name})
  end,
})

return skill
