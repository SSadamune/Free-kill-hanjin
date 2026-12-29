-- 只记录本次使用/打出的对应关系。不能清空引擎子牌，收尾、牌面和追溯仍需原牌号。
-- 引擎在移入处理区前为每次声明新建 subcardsFromInfo，改牌名和嵌套用牌不共用记录。
local M = {}
local broken = setmetatable({}, { __mode = "k" })
local processing = { Card.Processing }

local function isDeclaration(e)
  return e.event == GameEvent.UseCard or e.event == GameEvent.RespondCard
end

local function followsFlow(e, movement, move, info)
  local from, to = info.fromArea, move.toArea
  if from == to and move.from == move.to then return true end
  if e.data.card.sub_type == Card.SubtypeDelayedTrick then
    if from == Card.PlayerJudge then return to == Card.PlayerJudge or to == Card.Processing end
    if from == Card.Processing and to == Card.PlayerJudge then return true end
  end
  local reason = e.event == GameEvent.UseCard and fk.ReasonUse or fk.ReasonResponse
  if movement.parent ~= e or move.moveReason ~= reason then return false end
  -- 正常声明和系统收尾。〖天钺〗等改移保留原 reason，仍须核对实际起止区域。
  return to == Card.Processing or (from == Card.Processing and to == Card.DiscardPile)
end

-- 仅观察最终执行的移动。插入结算可以移走外层用牌，须逐层核对。
function M.afterMove(room, moves)
  local movement = room.logic:getCurrentEvent()
  local e = movement.parent
  while e do
    if isDeclaration(e) then
      local original = e.data.subcardsFromInfo
      if original and #original > 0 and not broken[original] then
        for _, move in ipairs(moves) do
          for _, info in ipairs(move.moveInfo) do
            if table.find(original, function(o) return o.cardId == info.cardId end)
              and not followsFlow(e, movement, move, info) then
              broken[original] = true
              break
            end
          end
          if broken[original] then break end
        end
      end
    end
    e = e.parent
  end
end

local function declaration(room, card)
  local e = room.logic and room.logic:getCurrentEvent()
  while e do
    if isDeclaration(e) and e.data.card == card then return e.data end
    e = e.parent
  end
end

-- 仅供明确写「曾对应」或「声明时」的效果。按条文决定是否必须整组仍在指定区域。
function M.original(room, card, areas, whole)
  if not card then return {} end
  local ids = room:getSubcardsByRule(card, areas)
  if whole and #ids ~= #Card:getIdList(card) then return {} end
  return ids
end

-- 使用中的牌默认只能从处理区取得。打出后移交和置入弃牌堆后的技能可传入原声明。
function M.current(room, card, data, areas)
  if not card then return {} end
  data = data or declaration(room, card)
  local original = data and data.subcardsFromInfo
  if original and broken[original] then return {} end
  local ids = M.original(room, card, areas or processing, true)
  if original and (#ids ~= #original or not table.every(original, function(o)
    return table.contains(ids, o.cardId)
  end)) then return {} end
  return ids
end

return M
