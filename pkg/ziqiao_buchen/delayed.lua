local M = {}

function M.canPlace(target, name)
  return not target.dead and not table.contains(target.sealedSlots, Player.JudgeSlot)
    and not target:hasDelayedTrick(name) and not target:hasDelayedTrick("ziqiao__" .. name)
end

function M.place(room, from, target, id, name, skill)
  if not id or not M.canPlace(target, name) then return false end
  local card = Fk:cloneCard("ziqiao__" .. name)
  card:addSubcard(id)
  card.skillName = skill
  room:moveCards { ids = {id}, from = room:getCardOwner(id), to = target, toArea = Card.PlayerJudge,
    virtualEquip = card, moveReason = fk.ReasonPut, skillName = skill, proposer = from, moveVisible = true }
  return room:getCardArea(id) == Card.PlayerJudge and room:getCardOwner(id) == target
end

function M.resolve(room, target, name)
  local card = Fk:cloneCard("ziqiao__" .. name)
  local effect = CardEffectData:new { card = card, to = target, tos = {target} }
  room:doCardEffect(effect)
end

return M
