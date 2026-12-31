local Z = require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng.manoeuvre"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu078_2" }

local function eligible(p, data)
  return table.filter(data:getAllTargets(), function(to)
    return to ~= p and not to.dead and not to:isRemoved() and not to:isNude()
      and ((data.damageDealt or {})[to] or 0) == 0
  end)
end

skill:addEffect(fk.CardUseFinished, {
  can_trigger = function(self, event, target, p, data)
    return p == target and p:hasSkill(skill.name) and p:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
      and #eligible(p, data) > 0
  end,
  on_cost = function(self, event, target, p, data)
    local tos = p.room:askToChoosePlayers(p, { targets = eligible(p, data), min_num = 1, max_num = 1,
      cancelable = true, skill_name = skill.name, prompt = "#ziqiao-yuyan" })
    if #tos == 0 then return false end
    event:setCostData(self, { tos = tos })
    return true
  end,
  on_use = function(self, event, target, p)
    local room, to = p.room, event:getCostData(self).tos[1]
    local choices = { "ziqiao-yuyan-discard" }
    if not to:isKongcheng() then table.insert(choices, "ziqiao-yuyan-give") end
    if room:askToChoice(to, { choices = choices, skill_name = skill.name, prompt = "#ziqiao_yuyan-choice::" .. p.id }) == "ziqiao-yuyan-give" then
      Z.give(room, to, p, "h", 1, skill.name)
    else
      local id = room:askToChooseCard(p, {
        target = to, flag = "he", skill_name = skill.name,
        prompt = "#ziqiao_yuyan-discard::" .. to.id .. ":" .. skill.name,
      })
      room:throwCard(id, skill.name, to, p)
    end
  end,
})

return skill
