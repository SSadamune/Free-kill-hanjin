local Han = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_han"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local skill = fk.CreateSkill { name = "ziqiao__skill_em_han003_3", tags = {Skill.Limited} }
skill.ziqiaoImplemented = true
skill:addEffect(fk.BeforeGameOverJudge, {
  global = true,
  can_refresh = function(self, event, target, p)
    return p == target and p.kingdom == "han" and Modes.inRoom(p.room)
  end,
  on_refresh = function(self, event, target, p) p.tag.ziqiao_gezhi_candidates = Han.deathSkills(p) end,
})
local function options(p)
  local byChoice, choices = {}, {}
  for _, q in ipairs(p.room.players) do
    if q.dead and q.kingdom == "han" then
      for _, name in ipairs(Han.unlabelled(q, p)) do
        local key = "ziqiao_gezhi_dead_skill:::" .. q.seat .. ":" .. name
        table.insert(choices, key)
        byChoice[key] = {name = name, origin = q.id}
      end
    end
  end
  return choices, byChoice
end
skill:addEffect(fk.TurnStart, {
  can_trigger = function(self, event, target, p)
    return p == target and p:hasSkill(skill.name) and p:hasShownSkill(Han.skill)
      and p:usedSkillTimes(skill.name, Player.HistoryGame) == 0 and #options(p) > 0
  end,
  on_cost = function(self, event, target, p)
    local choices, map = options(p)
    table.insert(choices, "Cancel")
    local name = map[p.room:askToChoice(p, {choices = choices, skill_name = skill.name, prompt = "#ziqiao-gezhi"})]
    if name then event:setCostData(self, name) return true end
  end,
  on_use = function(self, event, target, p)
    local chosen = event:getCostData(self)
    local cards = Han.cards(p)
    local removed = p.room:askToChoices(p, {choices = cards, min_num = 0, max_num = #cards,
      skill_name = skill.name, cancelable = true, prompt = "#ziqiao-gezhi-remove"})
    Han.redraft(p.room, p, chosen.name, removed, chosen.origin)
  end,
})
Fk:loadTranslationTable {
  ["ziqiao_gezhi_dead_skill"] = "%arg号位的〖%arg2〗",
  ["#ziqiao-gezhi"] = "革制：选择一名已死亡汉势力角色的一个无标签技能加入大旗",
  ["#ziqiao-gezhi-remove"] = "革制：选择移去的原有技能卡（可不选）",
}
return skill
