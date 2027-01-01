local skill = fk.CreateSkill { name = "ziqiao__skill_em_qun006_3", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local function highest(room)
  local best, players = -math.huge, {}
  for _, to in ipairs(room:getPresentPlayers()) do
    if to.hp > best then
      best, players = to.hp, {}
    end
    if to.hp == best then table.insert(players, to) end
  end
  return players
end
skill:addEffect("atkrange", {
  within_func = function(self, from, to)
    if from.kingdom ~= "qun" or from == to then return false end
    local room = Fk:currentRoom()
    return table.find(room:getPresentPlayers(), function(lord) return lord:hasShownSkill(skill.name) end) ~= nil
      and table.contains(highest(room), to)
  end,
})
skill:addEffect(fk.CardUsing, {
  can_trigger = function(self, event, target, p)
    return target == p and p:hasSkill(skill.name) and #highest(p.room) == 1
  end,
  on_use = function(self, event, target, p, data)
    data.disresponsiveList = data.disresponsiveList or {}
    table.insertIfNeed(data.disresponsiveList, highest(p.room)[1])
  end,
})

return skill
