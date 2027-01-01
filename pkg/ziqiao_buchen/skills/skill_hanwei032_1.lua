local skill = fk.CreateSkill { name = "ziqiao__skill_hanwei032_1", tags = { Skill.Limited } }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
local mark = "ziqiao_xingwu-turn"
local function kingdoms(room)
  local n = 0
  for _, count in pairs(H.getKingdomPlayersNum(room)) do
    if count > 0 then n = n + 1 end
  end
  return n
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name)
      and target ~= p
      and target.phase == Player.Start
      and not p:isKongcheng()
      and p:usedSkillTimes(skill.name, Player.HistoryGame) == 0
  end,
  on_use = function(self, event, target, p)
    p.room:setPlayerMark(p, mark, target.id)
    p.room:moveCardTo(p:getCardIds("h"), Card.PlayerHand, target, fk.ReasonGive, skill.name, nil, false, p)
  end,
})
skill:addEffect(fk.Damage, {
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, p)
    return not p.dead and target and p:getMark(mark) == target.id and p:getHandcardNum() < kingdoms(p.room)
  end,
  on_use = function(self, event, target, p) p:drawCards(2, skill.name) end,
})

return skill
