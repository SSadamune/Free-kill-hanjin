local H = require "packages.hegemony.util"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian.exchange"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_wei059_1" }

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "support",
  can_trigger = function(self, event, target, player)
    return target.phase == Player.Start and player:hasSkill(skill.name)
      and (target == player or (player:hasShownSkill(skill.name) and not target:isKongcheng()
        and H.compareKingdomWith(player, target)))
  end,
  on_cost = function(self, event, target, player)
    if target == player then
      return player.room:askToSkillInvoke(player, { skill_name = skill.name, prompt = "#ziqiao-tuiyan-self" })
    end
    local cards = player.room:askToCards(target, {
      skill_name = skill.name, min_num = 1, max_num = 1, include_equip = false,
      cancelable = true, prompt = "#ziqiao-tuiyan::" .. player.id,
    })
    if #cards ~= 1 then return false end
    event:setCostData(self, { gift = cards[1], ziqiaoInvoker = target.id })
    return true
  end,
  on_use = function(self, event, target, player)
    local room = player.room
    if target ~= player then
      local id = event:getCostData(self).gift
      if not table.contains(target:getCardIds("h"), id) then return end
      room:moveCardTo(id, Card.PlayerHand, player, fk.ReasonGive, skill.name, nil, false, target)
      if not table.contains(player:getCardIds("h"), id) then return end
    end
    if Present.isPresent(player) then Exchange.run(player, skill.name, 2) end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao-tuiyan"] = "推演：你可以交给 %dest 一张手牌，令其卜算2并可交换一张牌",
  ["#ziqiao-tuiyan-self"] = "推演：是否卜算2并可用一张手牌交换一张卜算牌？",
}
return skill
