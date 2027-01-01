local skill = fk.CreateSkill { name = "ziqiao__skill_wu086_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
local function protected(p, data)
  local actors, ids = {}, {}
  for _, move in ipairs(data) do
    local taker = move.moveReason == fk.ReasonDiscard and move.proposer
      or move.toArea == Card.PlayerHand and move.moveReason ~= fk.ReasonGive and move.to
    if
      taker
      and move.from
      and H.compareKingdomWith(taker, p, true)
      and H.inFormationRelation(p, move.from)
      and not table.contains(p:getTableMark("ziqiao_fengyang-turn"), taker.id)
    then
      for _, info in ipairs(move.moveInfo) do
        if info.fromArea == Card.PlayerEquip then
          table.insertIfNeed(actors, taker.id)
          table.insertIfNeed(ids, info.cardId)
        end
      end
    end
  end
  return actors, ids
end
skill:addEffect(fk.BeforeCardsMove, {
  can_trigger = function(self, event, target, p, data) return p:hasSkill(skill.name) and #protected(p, data) > 0 end,
  on_use = function(self, event, target, p, data)
    local actors, ids = protected(p, data)
    for _, id in ipairs(actors) do
      p.room:addTableMarkIfNeed(p, "ziqiao_fengyang-turn", id)
    end
    p.room:cancelMove(data, ids)
  end,
})

return skill
