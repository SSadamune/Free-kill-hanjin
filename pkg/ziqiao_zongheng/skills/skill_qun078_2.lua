local H = require "packages.hegemony.util"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Loss = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.qun_duanchang"
local skill = fk.CreateSkill { name = "ziqiao__skill_qun078_2" }

skill:addEffect(fk.DamageCaused, {
  can_trigger = function(self, event, target, p)
    return target and p:hasSkill(skill.name) and H.compareKingdomWith(p, target)
      and p:usedSkillTimes(skill.name, Player.HistoryTurn) == 0
  end,
  on_use = function(self, event, target, p, data)
    local room, victim = p.room, data.to
    local damage = room.logic:getCurrentEvent():findParent(GameEvent.Damage, true)
    local owner = Exchange.skillOwner(p, skill.name)
    data:changeDamage(data.damage)
    damage:addExitFunc(function()
      if p.dead or victim.dead or not data.dealtRecorderId then return end
      local count = H.getGeneralsRevealedNum(victim)
      if count >= 1 then room:loseHp(p, 1, skill.name) end
      if count >= 2 and not p.dead then
        if owner and (Exchange.actualGeneral(p, false) == owner or Exchange.actualGeneral(p, true) == owner) then
          Loss.loseCardSkill(room, p, Exchange.actualGeneral(p, true) == owner, skill.name)
        elseif not owner then room:handleAddLoseSkills(p, "-" .. skill.name) end
      end
    end)
  end,
})

return skill
