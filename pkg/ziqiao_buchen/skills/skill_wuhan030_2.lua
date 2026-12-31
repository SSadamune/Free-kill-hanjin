local skill = fk.CreateSkill { name = "ziqiao__skill_wuhan030_2" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return player == target and player:hasSkill(skill.name) and data.phase == Player.Finish
  end,
  on_cost = function(self, event, target, player)
    return B.chooseCost(self, event, player, player.room.alive_players, "#ziqiao__zhiyan-target")
  end,
  on_use = function(self, event, target, player)
    local room, to = player.room, event:getCostData(self).tos[1]
    local id = to:drawCards(1, skill.name)[1]
    if not id or to.dead or not table.contains(to:getCardIds("h"), id) then return end
    to:showCards({ id })
    local card = Fk:getCardById(id)
    if card.type ~= Card.TypeEquip or to.dead then return end
    if table.contains(to:getCardIds("h"), id) and to:canUse(card) then room:useCard { from = to, tos = { to }, card = card } end
    if not to.dead and to:isWounded() then room:recover { who = to, num = 1, recoverBy = player, skillName = skill.name } end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__zhiyan-target"] = "直言：选择一名角色摸一张牌并展示，若为装备牌，其使用之并回复1点体力",
}
return skill
