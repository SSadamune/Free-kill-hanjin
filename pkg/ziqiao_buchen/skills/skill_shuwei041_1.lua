local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local skill = fk.CreateSkill { name = "ziqiao__skill_shuwei041_1", tags = {Skill.Compulsory} }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
local L = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.lower.util"
local function candidates(p)
  return table.filter(p.room:getOtherPlayers(p), function(to) return H.compareKingdomWith(to, p, true) and to:inMyAttackRange(p) end)
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target == p and p.phase == Player.Play and p:hasSkill(skill.name) and #candidates(p) > 0
  end,
  on_use = function(self, event, target, p)
    local room, targets = p.room, candidates(p)
    if #targets == 0 then return end
    if #targets > p.hp then
      targets = room:askToChoosePlayers(p, {
        targets = targets, min_num = math.max(p.hp, 1), max_num = #targets, cancelable = false, skill_name = skill.name,
        prompt = "#ziqiao_baolie-targets:::" .. math.max(p.hp, 1),
      })
    end
    room:sortByAction(targets)
    for _, to in ipairs(targets) do
      if p.dead then break end
      if not to.dead and not L.askSlash(room, to, p, skill.name, "#ziqiao_baolie-slash::" .. p.id) and not to:isNude() then
        local id = room:askToChooseCard(p, {
          target = to, flag = "he", skill_name = skill.name,
          prompt = "#ziqiao_baolie-discard::" .. to.id .. ":" .. skill.name,
        })
        room:throwCard(id, skill.name, to, p)
      end
    end
  end,
})
skill:addEffect("targetmod", {
  bypass_times = function(self, p, sk, scope, card, to)
    return to and to.hp >= p.hp and card and card.trueName == "slash" and PublicSkills.isShown(p, skill.name)
  end,
  bypass_distances = function(self, p, sk, card, to)
    return to and to.hp >= p.hp and card and card.trueName == "slash" and PublicSkills.isShown(p, skill.name)
  end,
})

return skill
