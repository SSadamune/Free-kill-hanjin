local skill = fk.CreateSkill { name = "ziqiao__skill_han042_2" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
skill:addEffect("active", {
  prompt = "#ziqiao_yichi-activate",
  card_num = 0,
  target_num = 1,
  can_use = function(self, p) return p:usedSkillTimes(skill.name, Player.HistoryPhase) == 0 and not p:isKongcheng() end,
  target_filter = function(self, p, to, selected) return #selected == 0 and to.hp > p.hp and p:canPindian(to) end,
  on_use = function(self, room, effect)
    local p, to = effect.from, effect.tos[1]
    local pd = p:pindian({ to }, skill.name)
    local result = pd and pd.results[to]
    if not result then return end
    if result.winner then B.take(result.winner, result.winner == p and to or p, skill.name) end
    if not p.dead and pd.fromCard and result.toCard and pd.fromCard.color ~= result.toCard.color then
      p:drawCards(1, skill.name)
    end
  end,
})

return skill
