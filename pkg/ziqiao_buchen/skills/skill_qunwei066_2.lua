local skill = fk.CreateSkill { name = "ziqiao__skill_qunwei066_2" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local H = require "packages.hegemony.util"

skill:addEffect(fk.CardUseFinished, {
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and player:usedSkillTimes(skill.name, Player.HistoryTurn) == 0 and target
      and not target.dead and #data.tos > 1 and B.same(target, player)
  end,
  on_use = function(self, event, target, player, data)
    target:drawCards(1, skill.name)
    if player.dead or not (data.damageDealt and data.damageDealt[player]) then return end
    local targets = table.filter(player.room.alive_players, function(p) return B.same(p, player) end)
    local to = B.choose(player, targets, skill.name, "#ziqiao-chenglue-fish")
    if to then H.addHegMark(to, "yinyangfish") end
  end,
})
Fk:loadTranslationTable { ["#ziqiao-chenglue-fish"] = "成略：你可以令一名同势力角色获得一枚阴阳鱼标记" }

return skill
