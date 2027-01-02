local Scry = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.scry"
local Present = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.removed_targets"
local M = {}
local selector = "ziqiao_scry_exchange"

local function hand(groups, id)
  return groups[3] and table.contains(groups[3][2], id) or false
end

Fk:addPoxiMethod {
  name = selector,
  card_filter = function(id, selected, groups)
    return #selected == 0 or (#selected == 1 and hand(groups, selected[1]) ~= hand(groups, id))
  end,
  feasible = function(ids, groups)
    return #ids == 2 and hand(groups, ids[1]) ~= hand(groups, ids[2])
  end,
  prompt = function() return "#ziqiao-tuiyan-swap" end,
  default_choice = function() return {} end,
}

-- 排序与交换只有本人可见。祈禳已展示换出牌，推演允许同时点选两行之一和手牌。
local function choose(player, name, top, bottom, shown)
  local room = player.room
  local groups = { { "Top", top }, { "Bottom", bottom } }
  local possible = table.connect(top, bottom)
  if #possible == 0 or not Present.isPresent(player) then return end
  if shown then
    if not table.contains(player:getCardIds("he"), shown) then return end
    local ids = room:askToPoxi(player, {
      poxi_type = "AskForCardsChosen", data = groups, skill_name = name, cancelable = false,
      extra_data = { min = 1, max = 1, prompt = "#ziqiao-qirang-swap" },
    })
    return table.contains(possible, ids[1]) and ids[1] or possible[1], shown
  end
  if player:isKongcheng() then return end
  groups[3] = { "hand_card", player:getCardIds("h") }
  local ids = room:askToPoxi(player, {
    poxi_type = selector, data = groups, skill_name = name, cancelable = true,
    extra_data = { min = 2, max = 2 },
  })
  if #ids ~= 2 then return end
  local take, put = ids[1], ids[2]
  if hand(groups, take) then take, put = put, take end
  if table.contains(possible, take) and hand(groups, put) then return take, put end
end

local function validOrder(top, bottom, ids)
  if #top + #bottom ~= #ids then return false end
  local seen = {}
  for _, id in ipairs(table.connect(top, bottom)) do
    if seen[id] or not table.contains(ids, id) then return false end
    seen[id] = true
  end
  return true
end

function M.run(player, name, count, shown)
  local room = player.room
  local cards = Scry.cards(room, player, count)
  if not Present.isPresent(player) or #cards == 0 then return end
  room:moveCardTo(cards, Card.Processing, nil, fk.ReasonPut, name, nil, false, player, nil, player)
  local function remaining(id) return room:getCardArea(id) == Card.Processing end
  cards = table.filter(cards, remaining)
  if #cards == 0 then return end
  local result = Scry.ask(room, player, { cards = cards, skill_name = name, skip = true })
  local top, bottom = result.top or {}, result.bottom or {}
  if not validOrder(top, bottom, cards) then top, bottom = cards, {} end
  local take, put = choose(player, name, top, bottom, shown)
  if take and (not remaining(take) or not table.contains(player:getCardIds(shown and "he" or "h"), put)) then
    take, put = nil, nil
  end
  -- 取走、换回和其余卜算牌归位为同批移牌。先压入顶行最远的牌，底行按原序追加。
  local moves = {}
  if take then
    table.insert(moves, {
      ids = { take }, to = player, toArea = Card.PlayerHand, moveReason = fk.ReasonExchange,
      skillName = name, proposer = player, moveVisible = false, visiblePlayers = player,
    })
  end
  local function restore(row, pos)
    for _, id in ipairs(row) do
      if remaining(id) then
        local swap = id == take
        table.insert(moves, {
          ids = { swap and put or id }, from = swap and player or nil,
          toArea = Card.DrawPile, drawPilePosition = pos,
          moveReason = swap and fk.ReasonExchange or fk.ReasonPut, skillName = name,
          proposer = player, moveVisible = false, visiblePlayers = player,
        })
      end
    end
  end
  restore(table.reverse(top), 1)
  restore(bottom, -1)
  if #moves > 0 then room:moveCards(table.unpack(moves)) end
end

Fk:loadTranslationTable {
  [selector] = "推演",
  ["#ziqiao-tuiyan-swap"] = "推演：可用一张手牌交换一张卜算牌，取消则保留排列（" .. Scry.direction .. "）",
  ["#ziqiao-qirang-swap"] = "祈禳：选择一张卜算牌与展示牌交换（" .. Scry.direction .. "）",
}
return M
