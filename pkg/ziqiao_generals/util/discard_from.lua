-- 从指定角色的手牌区或装备区选牌。禁弃限制检查执行者，手牌可见性仍按持牌者所在区域判断。
local M = {}

function M.canDiscardFrom(player, owner)
  return table.find(owner:getCardIds("he"), function(id) return not player:prohibitDiscard(id) end) ~= nil
end

function M.choose(room, player, owner, skillName, prompt)
  local groups, visible, filtered = {}, {}, false
  for _, zone in ipairs({ { "$Hand", Player.Hand }, { "$Equip", Player.Equip } }) do
    local cards = owner:getCardIds(zone[2])
    local ids = table.filter(cards, function(id) return not player:prohibitDiscard(id) end)
    if #ids < #cards then filtered = true end
    if #ids > 0 then table.insert(groups, { zone[1], ids }) end
  end
  if #groups == 0 then return end
  if filtered then
    for _, group in ipairs(groups) do
      for _, id in ipairs(group[2]) do
        if not player:cardVisible(id, nil, true) then visible[tostring(id)] = false end
      end
    end
  end
  local chosen = room:askToChooseCard(player, {
    target = owner,
    flag = filtered and { card_data = groups, visible_data = visible } or "he",
    skill_name = skillName, prompt = prompt,
  })
  if not chosen then return end
  local ids = Card:getIdList(chosen)
  if #ids == 1 and table.contains(owner:getCardIds("he"), ids[1]) and not player:prohibitDiscard(ids[1]) then
    return ids[1]
  end
end

return M
