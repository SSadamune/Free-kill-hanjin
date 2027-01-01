-- WU005 周瑜 · 英姿
--
-- 规则基线：docs/rules/standard-generals.md 吴区 WU005。
-- 锁定技：摸牌阶段多摸一张；手牌上限等于体力上限（覆盖基础的手牌上限）。
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_wu005_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.DrawNCards, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, player, data)
    DrawCount.set(player, data, skill.name, data.n + 1)
  end,
})

skill:addEffect("maxcards", {
  fixed_func = function(self, player)
    if PublicSkills.isShown(player, skill.name) then
      return player.maxHp
    end
  end,
})

Fk:loadTranslationTable {
}

return skill
