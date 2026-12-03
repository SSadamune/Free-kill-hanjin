local S = require "packages.qiao.pkg.qiao_bingqing.fa_shu"
local createLordSkill = require "packages.qiao.pkg.qiao_mode.rules.lord_skill"
local skill = createLordSkill { name = S.yanxi }
skill.qiaoImplemented = true

skill:addEffect("maxcards", {
  correct_func = function(self, p)
    if p:getMark(S.companion) > 0 and S.shuBonus(p) then return 1 end
  end,
})
skill:addEffect("atkrange", {
  correct_func = function(self, p)
    if p:getMark(S.companion) == 0 and S.shuBonus(p) then return 1 end
  end,
})
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p, data)
    return target == p and data.phase == Player.Start and p:hasShownSkill(skill.name)
      and table.every(p.room:getPresentPlayers(), function(q) return p.hp <= q.hp end)
  end,
  on_cost = function(self, event, target, p)
    return p.room:askToSkillInvoke(p, { skill_name = skill.name, prompt = "#qiao-yanxi-giveup" })
  end,
  on_use = function(self, event, target, p)
    p.room:handleAddLoseSkills(p, "-" .. skill.name)
    S.regrant(p.room)
  end,
})
Fk:loadTranslationTable {
  ["#qiao-yanxi-giveup"] = "延熙：你可以失去此技能，令获得过珠联璧合标记的蜀势力角色再次获得该标记",
  ["#qiao-yanxi-keep"] = "续统辅臣诏：是否失去1点体力，保留蜀势力并获得〖战绝〗？",
}
return skill
