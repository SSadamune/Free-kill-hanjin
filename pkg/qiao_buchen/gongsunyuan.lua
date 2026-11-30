local M = { pile = "@qiao_huaier_generals" }

function M.targets(player, skill, bothColors)
  local room = player.room
  player:showCards(player:getCardIds("h"))
  if player.dead then return {} end
  local colors, discardable = {}, {}
  for _, id in ipairs(player:getCardIds("h")) do
    local color = Fk:getCardById(id):getColorString()
    if color == "red" or color == "black" then
      table.insertIfNeed(colors, color)
      if not player:prohibitDiscard(id) then
        discardable[color] = discardable[color] or {}
        table.insert(discardable[color], id)
      end
    end
  end
  if bothColors and #colors < 2 then return {} end
  local choices = table.filter(colors, function(color) return discardable[color] ~= nil end)
  if #choices == 0 then return {} end
  local color = #choices == 1 and choices[1] or room:askToChoice(player, {
    choices = choices, skill_name = skill,
  })
  local cards = discardable[color]
  room:throwCard(cards, skill, player, player)
  if player.dead then return {} end
  local targets = table.filter(room:getPresentPlayers(), function(p)
    return (not bothColors or p ~= player) and not p:isNude()
  end)
  if #targets == 0 then return {} end
  local chosen = room:askToChoosePlayers(player, {
    targets = targets, min_num = 1, max_num = math.min(#cards, #targets), cancelable = true,
    skill_name = skill, prompt = bothColors and "#qiao_huaiyi-take" or "#qiao_huaier-take",
  })
  room:sortByAction(chosen)
  return chosen
end

Fk:loadTranslationTable {
  [M.pile] = "异", ["#qiao_huaiyi-take"] = "怀异：选择要获得牌的其他角色",
  ["#qiao_huaier-take"] = "怀贰：选择须交给你牌的角色",
}
return M
