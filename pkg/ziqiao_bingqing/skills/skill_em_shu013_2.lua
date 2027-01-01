local I = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.interaction"
local G = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_lord_grants"
local skill = fk.CreateSkill { name = "ziqiao__skill_em_shu013_2" }
skill.ziqiaoImplemented = true
local function candidates(room)
  return table.filter(room:getPresentPlayers(), function(p) return p:getMark("@!!companion") > 0 end)
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p, data)
    return target == p and data.phase == Player.Start and p:hasSkill(skill.name)
      and p:usedSkillTimes(skill.name, Player.HistoryRound) == 0 and #candidates(p.room) > 0
  end,
  on_cost = function(self, event, target, p)
    local to = I.choosePlayers(p.room, p, candidates(p.room), skill.name, 1, true, "#ziqiao-pingming")[1]
    if to then event:setCostData(self, {tos = {to}}) return true end
  end,
  on_use = function(self, event, target, p)
    local to = event:getCostData(self).tos[1]
    if to.dead or to:getMark("@!!companion") == 0 then return end
    to:drawCards(1, skill.name)
    if not to.dead then G.untilNextTurn(p.room, p, to, "ziqiao__skill_shu013_2") end
  end,
})
Fk:loadTranslationTable { ["#ziqiao-pingming"] = "平明：选择一名有珠联璧合标记的角色，令其摸一张牌并获得〖放权〗" }
return skill
