local H = require "packages.hegemony.util"
local CardSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local skill = fk.CreateSkill { name = "ziqiao__skill_weihan088_2" }
skill.ziqiaoImplemented = true

local function guards(p, target, name)
  if not H.inFormationRelation(p, target) then return {} end
  if p:hasShownSkill(name) then return H.getFormationRelation(target) end
  if p ~= target then
    local deputy = CardSkills.revealPosition(p, name)
    if deputy ~= nil and not p:prohibitReveal(deputy) then return { p } end
  end
  return {}
end

skill:addEffect(fk.DamageInflicted, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(self) and p:getMark(skill.name .. "-turn") == 0 and #guards(p, target, self:getSkeleton().name) > 0
  end,
  on_cost = function(self, event, target, p, data)
    local choices = guards(p, target, self:getSkeleton().name)
    p.room:sortByAction(choices)
    for _, to in ipairs(choices) do
      if Selection.askOrderInvoke(to, { skill_name = skill.name, prompt = "#ziqiao_dizai-guard:" .. target.id }) then
        event:setCostData(self, { tos = { to }, ziqiaoInvoker = to.id })
        return true
      end
    end
  end,
  on_use = function(self, event, target, p, data)
    local to = event:getCostData(self).tos[1]
    p.room:setPlayerMark(p, skill.name .. "-turn", 1)
    local damage = {
      from = data.from,
      to = to,
      card = data.card,
      damage = data.damage,
      damageType = data.damageType,
      chain = data.chain,
      skillName = data.skillName,
      by_user = data.by_user,
    }
    data:preventDamage()
    p.room:damage(damage)
  end,
})
Fk:loadTranslationTable { ["#ziqiao_dizai-guard"] = "地载：是否将 %src 受到的伤害转移给自己？" }

return skill
