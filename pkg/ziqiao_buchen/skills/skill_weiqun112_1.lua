local skill = fk.CreateSkill { name = "ziqiao__skill_weiqun112_1", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local mark = "ziqiao_zhuliu_run-turn"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local healing = { peach = true, analeptic = true, god_salvation = true, alliance_feast = true }
local function category(card)
  if Damage.isDamageCard(card) then return 1 end
  if healing[card.trueName] then return 0 end
  return -1
end

skill:addEffect(fk.CardUsing, {
  anim_type = "special",
  can_refresh = function(self, event, target, player)
    return target == player and player.room.current == player and player:hasSkill(skill.name)
  end,
  on_refresh = function(self, event, target, player, data)
    local kind, last = category(data.card), player:getMark(mark)
    local count = kind
    if kind * last > 0 then count = last + kind end
    player.room:setPlayerMark(player, mark, count)
  end,
  can_trigger = function(self, event, target, player)
    return target == player and player.room.current == player and player:hasSkill(skill.name)
      and (player:getMark(mark) == 2 or player:getMark(mark) == -3)
  end,
  on_use = function(self, event, target, player)
    local room, count = player.room, player:getMark(mark)
    room:setPlayerMark(player, mark, 0)
    if count == -3 then room:loseHp(player, 1, skill.name)
    elseif player:isWounded() then room:recover { who = player, num = 1, recoverBy = player, skillName = skill.name } end
  end,
})
skill:addLoseEffect(function(self, player) player.room:setPlayerMark(player, mark, 0) end)

return skill
