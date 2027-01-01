local skill = fk.CreateSkill { name = "ziqiao__skill_wu042_2", tags = {Skill.Limited} }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
local function targets(p)
  return table.filter(Fk:currentRoom().alive_players, function(to)
    return not H.compareKingdomWith(p, to) and p:inMyAttackRange(to)
  end)
end
skill:addEffect("active", {
  prompt = "#ziqiao_duwu-activate",
  card_num = 0, target_num = 0, card_filter = Util.FalseFunc,
  can_use = function(self, p) return p:usedSkillTimes(skill.name, Player.HistoryGame) == 0 and #targets(p) > 0 end,
  on_use = function(self, room, effect)
    local p = effect.from
    local event, tos, refused = room.logic:getCurrentEvent(), targets(p), {}
    room:sortByAction(tos)
    local command = H.askToStartCommand(p, {skill_name = skill.name})
    for _, to in ipairs(tos) do
      if p.dead then return end
      if not to.dead and not H.Command {from = p, tos = {to}, command = command, skillName = skill.name} then table.insert(refused, to) end
    end
    for _, to in ipairs(refused) do
      if not to.dead then room:damage {from = p, to = to, damage = 1, skillName = skill.name} end
    end
    if p.dead then return end
    if #refused > 0 then p:drawCards(#refused, skill.name) end
    if #event:searchEvents(GameEvent.Dying, 1, function(e) return not e.data.who.dead end) > 0 then room:loseHp(p, 1, skill.name) end
  end,
})

return skill
