local M = {}

-- The native client merges privately announced fake skills into player_skills.
-- A separate public notification still counts when the same skill is also fake.
function M.isShown(player, name)
  local skill = type(name) == "string" and Fk.skills[name]
  if not player or not skill then return false end
  if ServerPlayer and player:isInstanceOf(ServerPlayer) then
    return player:hasShownSkill(name)
  end
  if player.ziqiaoPublicDetailSkills and player.ziqiaoPublicDetailSkills[name] then
    return not player.dead and skill:isEffectable(player)
  end
  return not player:isFakeSkill(name) and player:hasShownSkill(name)
end

return M
