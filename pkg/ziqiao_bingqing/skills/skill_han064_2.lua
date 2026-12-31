local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local Invoke = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.invoke_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_han064_2" }
skill.ziqiaoImplemented = true

local function candidates(room, from)
  return table.filter(room:getPresentPlayers(), function(who)
    return who ~= from and who:isWounded() and who:canPindian(from)
  end)
end

skill:addEffect(fk.TargetConfirmed, {
  anim_type = "control",
  can_trigger = function(self, event, target, p, data)
    return target == p and p:hasSkill(skill.name) and data.from and Damage.isDamageCard(data.card)
      and #candidates(p.room, data.from) > 0
  end,
  on_cost = function(self, event, target, p, data)
    local selected = Invoke.ask(p.room, p, { targets = candidates(p.room, data.from), min_num = 1, max_num = 1,
      skill_name = skill.name, prompt = "#ziqiao-shanglian-choose::" .. data.from.id })
    if #selected == 0 then return false end
    event:setCostData(self, { tos = selected })
    return true
  end,
  on_use = function(self, event, target, p, data)
    local who, from = event:getCostData(self).tos[1], data.from
    if not table.contains(candidates(p.room, from), who) then return end
    local pd = who:pindian({ from }, skill.name)
    if not pd.results[from] or pd.results[from].winner ~= who or who.dead or from.dead or from:isNude() then return end
    local id = p.room:askToChooseCard(who, { target = from, flag = "he", skill_name = skill.name })
    if table.contains(from:getCardIds("he"), id) then p.room:throwCard(id, skill.name, from, who) end
  end,
})

Fk:loadTranslationTable { ["#ziqiao-shanglian-choose"] = "伤怜：你可以令一名已受伤角色与 %dest 拼点" }
return skill
