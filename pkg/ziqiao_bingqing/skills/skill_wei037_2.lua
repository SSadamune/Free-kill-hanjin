local Heg = require "packages.hegemony.util"
local Invoke = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.invoke_targets"
local present = require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets").isPresent

local skill = fk.CreateSkill { name = "ziqiao__skill_wei037_2" }
skill.ziqiaoImplemented = true

skill:addEffect(fk.TurnEnd, {
  anim_type = "support",
  can_trigger = function(self, event, target, player)
    if not player:hasSkill(skill.name) then return false end
    local hits = player.room.logic:getActualDamageEvents(2, function(e)
      return Heg.compareKingdomWith(player, e.data.to)
    end, Player.HistoryTurn)
    return #hits == 2 or (#hits == 1 and hits[1].data.damage >= 2)
  end,
  on_cost = function(self, event, target, player)
    local room = player.room
    local chosen = Invoke.ask(room, player, {
      targets = room:getPresentPlayers(), min_num = 1, max_num = 1,
      skill_name = skill.name, prompt = "#ziqiao-huikuo-choose",
    })
    if #chosen == 0 then return false end
    event:setCostData(self, { tos = chosen })
    return true
  end,
  on_use = function(self, event, target, player)
    local room, who = player.room, event:getCostData(self).tos[1]
    if not present(who) then return end
    local judge = { who = who, reason = skill.name, pattern = "." }
    room:judge(judge)
    if not judge.card or not present(who) or not who:isWounded() then return end
    if judge.card.color == Card.Black then
      who:drawCards(who:getLostHp(), skill.name)
    elseif judge.card.color == Card.Red then
      room:recover { who = who, num = 1, recoverBy = player, skillName = skill.name }
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao-huikuo-choose"] = "恢廓：你可以令一名角色判定，黑色则其摸等同于已损失体力值的牌，红色则其回复1点体力",
}

return skill
