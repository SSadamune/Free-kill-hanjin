local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "ziqiao__skill_weiwu050_1", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true

local pending = "ziqiao_gongao_dead-turn"
skill:addEffect(fk.Death, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name)
      and data.killer == p
      and target ~= p
      and not (data.extra_data or {}).ignorePunishment
  end,
  on_use = function(self, event, target, p, data)
    local room = p.room
    data.extra_data = data.extra_data or {}
    data.extra_data.skip_reward_punish = true
    local victims = table.filter(room:getPresentPlayers(), function(to)
      return to ~= target and H.compareKingdomWith(to, target)
    end)
    room:sortByAction(victims)
    room:addTableMarkIfNeed(p, pending, target.id)
    for _, to in ipairs(victims) do
      if M.present(to) then
        room:damage { from = p, to = to, damage = 1, skillName = skill.name }
      end
    end
  end,
})
skill:addEffect(fk.TurnEnd, {
  is_delay_effect = true,
  global = true,
  can_refresh = function(self, event, target, p)
    return M.present(p) and p:getMark(pending) ~= 0
  end,
  on_refresh = function(self, event, target, p)
    local ids = p:getTableMark(pending)
    p.room:setPlayerMark(p, pending, 0)
    for _, id in ipairs(ids) do
      local dead = p.room:getPlayerById(id)
      if
        not table.find(p.room.alive_players, function(to)
          return to == dead or H.compareKingdomWith(to, dead)
        end)
      then
        p:gainAnExtraTurn(true, skill.name)
      end
    end
  end,
})

return skill
