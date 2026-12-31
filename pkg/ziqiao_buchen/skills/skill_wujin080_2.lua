local skill = fk.CreateSkill { name = "ziqiao__skill_wujin080_2", tags = { Skill.Limited } }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local J = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local function ready(p, to) return not to.dead and not to:isRemoved() and to.chained and B.same(p, to) end
skill:addEffect("active", {
  prompt = "#ziqiao_huilan-activate",
  card_num = 0,
  target_num = 1,
  can_use = function(self, p) return p:usedSkillTimes(skill.name, Player.HistoryGame) == 0 end,
  target_filter = function(self, p, to, selected) return #selected == 0 and ready(p, to) end,
  on_use = function(self, room, effect)
    local p, to, seen = effect.from, effect.tos[1], {}
    while to and ready(p, to) do
      to:setChainState(false)
      if to.dead or to.chained then break end
      local use = C.selectVirtualCard(
        room,
        to,
        {
          name = "ziqiao__slash",
          skill_name = skill.name,
          cancelable = false,
          prompt = "#ziqiao_huilan-slash", extra_data = { ziqiao_trigger_use = true },
          policy = C.default(),
        }
      )
      if not use then break end
      use.additionalDamage = #seen
      table.insert(seen, to)
      room:useCard(use)
      if p.dead or not J.dealtDamage(use) then break end
      local targets = table.filter(
        room:getPresentPlayers(),
        function(other) return ready(p, other) and not table.contains(seen, other) end
      )
      to = B.choose(p, targets, skill.name, "#ziqiao_huilan-again")
    end
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao_huilan-again"] = "回澜：你可以重置另一名同势力角色，令其使用伤害增加的【杀】",
}

return skill
