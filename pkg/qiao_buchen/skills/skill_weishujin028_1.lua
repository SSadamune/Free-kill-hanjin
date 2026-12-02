local skill = fk.CreateSkill { name = "qiao__skill_weishujin028_1" }
skill.qiaoImplemented = true
local B = require "packages.qiao.pkg.qiao_buchen.util"
skill:addEffect("active", {
  prompt = "#qiao_xieshu-activate",
  card_num = 0, target_num = 1, card_filter = Util.FalseFunc,
  can_use = function(self, player) return player:usedSkillTimes(skill.name, Player.HistoryPhase) == 0 end,
  target_filter = function(self, player, to, selected) return #selected == 0 and not to:isRemoved() end,
  on_use = function(self, room, effect)
    local player, from = effect.from, effect.tos[1]
    local use = room:askToUseVirtualCard(from, { name = "qiao__befriend_attacking", skill_name = skill.name, prompt = "#qiao_xieshu-use", cancelable = false })
    if not use or player.dead or from.dead then return end
    local to = B.choose(player, table.filter(room:getPresentPlayers(), function(p) return p ~= from and B.same(p, from) end),
      skill.name, "#qiao_xieshu-damage", true)
    if to then room:damage { from = from, to = to, damage = 1, skillName = skill.name } end
  end,
})
Fk:loadTranslationTable { ["#qiao_xieshu-damage"] = "挟术：选择由用牌者造成1点伤害的同势力角色" }

return skill
