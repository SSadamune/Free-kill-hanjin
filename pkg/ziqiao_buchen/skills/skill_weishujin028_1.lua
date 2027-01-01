local skill = fk.CreateSkill { name = "ziqiao__skill_weishujin028_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
skill:addEffect("active", {
  prompt = "#ziqiao_xieshu-activate",
  card_num = 0, target_num = 1, card_filter = Util.FalseFunc,
  can_use = function(self, player) return player:usedSkillTimes(skill.name, Player.HistoryPhase) == 0 end,
  target_filter = function(self, player, to, selected) return #selected == 0 and not to:isRemoved() end,
  on_use = function(self, room, effect)
    local player, from = effect.from, effect.tos[1]
    local use = room:askToUseVirtualCard(from, { name = "ziqiao__befriend_attacking", skill_name = skill.name, prompt = "#ziqiao_xieshu-use", cancelable = false })
    if not use or player.dead or from.dead then return end
    local to = B.choose(player, table.filter(room:getPresentPlayers(), function(p) return p ~= from and B.same(p, from) end),
      skill.name, "#ziqiao_xieshu-damage", true)
    if to then room:damage { from = from, to = to, damage = 1, skillName = skill.name } end
  end,
})
Fk:loadTranslationTable { ["#ziqiao_xieshu-damage"] = "挟术：选择由用牌者造成1点伤害的同势力角色" }

return skill
