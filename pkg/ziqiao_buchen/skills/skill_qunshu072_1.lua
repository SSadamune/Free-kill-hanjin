local skill = fk.CreateSkill { name = "ziqiao__skill_qunshu072_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local CardMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.card_marks"
local H = require "packages.hegemony.util"
local mark = CardMarks.WENJI_SOURCE
local function candidates(player)
  return table.filter(player.room:getOtherPlayers(player, false), function(p) return not p:isNude() end)
end
skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return player == target and player:hasSkill(skill.name) and data.phase == Player.Play and #candidates(player) > 0
  end,
  on_cost = function(self, event, target, player)
    return B.chooseCost(self, event, player, candidates(player), "#ziqiao__wenji-target")
  end,
  on_use = function(self, event, target, player)
    local room, to = player.room, event:getCostData(self).tos[1]
    local ids = room:askToCards(to, {
      min_num = 1, max_num = 1, include_equip = true, cancelable = false, skill_name = skill.name,
      prompt = "#ziqiao_wenji-show::" .. player.id,
    })
    if #ids == 0 then return end
    to:showCards(ids)
    if player.dead or not table.contains(to:getCardIds("he"), ids[1]) then return end
    room:obtainCard(player, ids, true, fk.ReasonGive, to, skill.name)
    CardMarks.trackTurnCard(room, player, mark, ids[1])
    if player.dead or to.dead or not H.compareKingdomWith(player, to, true) then return end
    local other = table.filter(player:getCardIds("he"), function(id) return id ~= ids[1] end)
    if #other == 0 then return end
    local give = room:askToCards(player, {
      min_num = 1, max_num = 1, include_equip = true, cancelable = false,
      skill_name = skill.name, pattern = tostring(Exppattern{ id = other }),
      prompt = "#ziqiao_wenji-return::" .. to.id,
    })
    if #give > 0 then room:obtainCard(to, give, false, fk.ReasonGive, player, skill.name) end
  end,
})
skill:addEffect(fk.CardUsing, {
  can_refresh = function(self, event, target, player, data)
    return target == player and not data.card:isVirtual() and CardMarks.hasTurnCard(player.room, player, mark, data.card.id)
  end,
  on_refresh = function(self, event, target, player, data)
    data.disresponsiveList = data.disresponsiveList or {}
    table.insertTableIfNeed(data.disresponsiveList, player.room:getPresentPlayers())
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__wenji-target"] = "问计：选择一名其他角色展示并交给你一张牌。本回合你使用此牌不能被响应，若其与你势力不同，你交给其另一张牌",
}
return skill
