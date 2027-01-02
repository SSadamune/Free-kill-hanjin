local M = {}

-- 只允许重排整手牌。旧版两行回包、缺牌或重复牌均按原手牌顺序置顶。
local function orderHand(room, player, hand, skillName, prompt)
  if #hand == 1 then return hand end
  local rows = room:askToArrangeCards(player, {
    skill_name = skillName, prompt = prompt, card_map = { hand }, names = { "Top" },
    free_arrange = true, min_limit = { #hand }, max_limit = { #hand },
    box_size = math.min(7, #hand), default_choice = { hand },
  })
  local order = type(rows) == "table" and #rows == 1 and rows[1]
  if type(order) ~= "table" or #order ~= #hand then return hand end
  local remaining = {}
  for _, id in ipairs(hand) do remaining[id] = true end
  for i = 1, #hand do
    if not remaining[order[i]] then return hand end
    remaining[order[i]] = nil
  end
  return order
end

function M.putHandOnTop(room, player, skillName, prompt)
  local hand = player:getCardIds("h")
  if #hand == 0 then return false end
  local order = orderHand(room, player, hand, skillName, prompt)
  -- 引擎逐张插入首位，先放最右侧的牌。
  room:moveCards {
    ids = table.reverse(order), from = player, toArea = Card.DrawPile, drawPilePosition = 1,
    moveReason = fk.ReasonPut, skillName = skillName, proposer = player, moveVisible = false,
  }
  return true
end

return M
