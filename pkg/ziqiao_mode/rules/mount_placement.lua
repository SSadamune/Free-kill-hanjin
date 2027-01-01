-- 装备换装的公共入口：选择应离栏的实体，并构造“入栏 + 离栏”同批移动。
-- 正常使用由引擎选定栏位；主动置入、天授与坐骑通过本入口复用同一套选择规则。
-- 直接“置于/移动”仍要求空栏，不经过本入口。
local Wu = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wu"
local M = {}
M.REPLACEMENT_CARD = "ziqiao_replacement_ride_id"

local function dual(card)
  return Fk.packages.ziqiao_cards.ziqiao_cards.isDualMount(card)
end

local function slotsOf(card)
  if dual(card) then return { Card.SubtypeOffensiveRide, Card.SubtypeDefensiveRide } end
  return { card.sub_type }
end

local function cardOf(room, id)
  local owner = room:getCardOwner(id)
  return (owner and owner:getVirtualEquip(id)) or Fk:getCardById(id)
end

function M.canPut(player, id, proposer)
  local room = Fk:currentRoom()
  local owner = room:getCardOwner(id)
  local card = (owner and owner:getVirtualEquip(id)) or Fk:getCardById(id)
  if not card or player.dead or player:isRemoved() or (owner == player and room:getCardArea(id) == Card.PlayerEquip) then
    return false
  end
  proposer = proposer or player
  if owner and room:getCardArea(id) == Card.PlayerEquip and Wu.isPubliclyProtectedTreasure(owner, proposer, id) then return false end
  if card.sub_type == Card.SubtypeTreasure and not player:hasEmptyEquipSlot(Card.SubtypeTreasure) then
    if table.find(player:getEquipments(Card.SubtypeTreasure), function(old)
      return Wu.isPubliclyProtectedTreasure(player, proposer, old)
    end) then return false end
  end
  if not dual(card) then return player:canMoveCardIntoEquip(card, true) end
  return #player:getAvailableEquipSlots(Card.SubtypeOffensiveRide) > 0
    and #player:getAvailableEquipSlots(Card.SubtypeDefensiveRide) > 0
end

function M.chooseReplacement(room, target, candidates, proposer)
  if #candidates == 0 then return nil end
  if #candidates == 1 then return candidates[1] end
  local old = room:askToChooseCard(proposer or target, {
    target = target, flag = { card_data = { { "$Equip", candidates } } },
    skill_name = "replaceEquip", prompt = "#ziqiao_replace_equip::" .. target.id,
  })
  if table.contains(candidates, old) and room:getCardOwner(old) == target
    and room:getCardArea(old) == Card.PlayerEquip then return old end
end

-- 引擎已经选择的离栏牌记在 leaving 中。同一张双栏坐骑只替换一次。
local function outgoingFor(room, target, incoming, proposer, leaving)
  local picked = {}
  for _, subtype in ipairs(slotsOf(incoming)) do
    local equipped = target:getEquipments(subtype)
    local remaining = {}
    for _, id in ipairs(equipped) do
      if not leaving[id] then table.insert(remaining, id) end
    end
    local usable = #target:getAvailableEquipSlots(subtype)
    if #remaining >= usable then
      local old = M.chooseReplacement(room, target, remaining, proposer)
      if old == nil then return nil end
      table.insert(picked, old)
      leaving[old] = true
    end
  end
  return picked
end

function M.departureData(room, target, ids, incomingId, skillName, proposer)
  local infos = {}
  for _, id in ipairs(ids) do
    local oldCard = target:getVirtualEquip(id) or Fk:getCardById(id)
    local beforeCard = Fk:cloneCard(oldCard.name, oldCard.suit, oldCard.number)
    beforeCard.mark = table.simpleClone(oldCard:isVirtual() and oldCard.mark or room.card_marks[id] or {})
    table.insert(infos, { cardId = id, fromArea = Card.PlayerEquip, beforeCard = beforeCard })
  end
  return MoveCardsData:new {
    from = target, toArea = Card.DiscardPile, moveReason = fk.ReasonPutIntoDiscardPile,
    proposer = proposer or target, skillName = skillName, moveVisible = true, moveInfo = infos,
    extra_data = { [M.REPLACEMENT_CARD] = incomingId },
  }
end

--- 主动置入先把新旧装备编入同一批，再让技能分别改写各项移动。
function M.put(room, target, incomingId, skillName, proposer)
  proposer = proposer or target
  if not M.canPut(target, incomingId, proposer) then return {} end
  local owner = room:getCardOwner(incomingId)
  local incoming = cardOf(room, incomingId)
  local outgoing = outgoingFor(room, target, incoming, proposer, {})
  if not outgoing then return {} end
  local moves = {}
  if outgoing and #outgoing > 0 then
    table.insert(moves, {
      ids = outgoing, from = target, toArea = Card.DiscardPile,
      moveReason = fk.ReasonPutIntoDiscardPile, proposer = proposer or target,
      skillName = skillName, moveVisible = true,
      extra_data = { [M.REPLACEMENT_CARD] = incomingId },
    })
  end
  table.insert(moves, {
    ids = { incomingId }, from = owner, to = target, toArea = Card.PlayerEquip,
    moveReason = fk.ReasonPut, skillName = skillName, proposer = proposer or target,
    moveVisible = true, virtualEquip = incoming:isVirtual() and incoming or nil,
  })
  room:moveCards(table.unpack(moves))
  if room:getCardOwner(incomingId) == target and room:getCardArea(incomingId) == Card.PlayerEquip then
    return { incomingId }
  end
  return {}
end

-- 普通使用沿用引擎选择的旧装备。双栏坐骑须在任何移牌技能改写去向前
-- 补齐另一栏的替换，使两张旧坐骑都能独立触发移动。
function M.prepareUse(room, moves)
  local additions = {}
  for _, move in ipairs(moves) do
    if move.toArea == Card.PlayerEquip and move.moveReason == fk.ReasonUse then
      for _, info in ipairs(move.moveInfo) do
        local card = info.virtualEquip or info.beforeCard
        if dual(card) then
          local leaving = {}
          for _, other in ipairs(moves) do
            if other.from == move.to then
              for _, old in ipairs(other.moveInfo) do
                if old.fromArea == Card.PlayerEquip then leaving[old.cardId] = true end
              end
            end
          end
          local extra = outgoingFor(room, move.to, card, move.to, leaving)
          if extra and #extra > 0 then
            additions[#additions + 1] = M.departureData(room, move.to, extra, info.cardId, "ziqiao__dual_mount_rule", move.to)
          end
        end
      end
    end
  end
  table.insertTable(moves, additions)
end

--- 所有改移与防止结算后复核目标栏位。只把真正仍在执行的离栏计入空位；
--- 入栏失败的牌留在原区域，处理区内的牌由原用牌流程清理。
function M.checkArrivals(room, moves)
  if not table.find(moves, function(move) return move.toArea == Card.PlayerEquip end) then return end
  local entries, arrivals = {}, {}
  for _, move in ipairs(moves) do
    for _, info in ipairs(move.moveInfo) do
      local entry = {info = info, from = move.from, to = move.to, outgoing = {}, incoming = {}, active = true}
      if info.fromArea == Card.PlayerEquip and move.from and room:getCardOwner(info.cardId) == move.from
        and room:getCardArea(info.cardId) == Card.PlayerEquip then
        entry.outgoing = slotsOf(cardOf(room, info.cardId))
      end
      if move.toArea == Card.PlayerEquip and move.to then
        local card = info.virtualEquip or info.beforeCard or Fk:getCardById(info.cardId)
        entry.incoming = slotsOf(card)
        arrivals[#arrivals + 1] = entry
      end
      entries[#entries + 1] = entry
    end
  end

  local rejected = {}
  while true do
    local free, used = {}, {}
    for _, entry in ipairs(entries) do
      if entry.active then
        for _, subtype in ipairs(entry.outgoing) do
          free[entry.from.id] = free[entry.from.id] or {}
          free[entry.from.id][subtype] = (free[entry.from.id][subtype] or 0) + 1
        end
        for _, subtype in ipairs(entry.incoming) do
          used[entry.to.id] = used[entry.to.id] or {}
          used[entry.to.id][subtype] = (used[entry.to.id][subtype] or 0) + 1
        end
      end
    end

    local badPlayer, badSubtype
    for _, entry in ipairs(arrivals) do
      if entry.active then
        local to = entry.to
        for _, subtype in ipairs(entry.incoming) do
          local remaining = #to:getEquipments(subtype)
            - ((free[to.id] or {})[subtype] or 0)
            + ((used[to.id] or {})[subtype] or 0)
          if remaining > #to:getAvailableEquipSlots(subtype) then
            badPlayer, badSubtype = to, subtype
            break
          end
        end
      end
      if badPlayer then break end
    end
    if badPlayer == nil then break end

    local target
    for index = #arrivals, 1, -1 do
      local entry = arrivals[index]
      if entry.active and entry.to == badPlayer and table.contains(entry.incoming, badSubtype) then
        target = entry
        break
      end
    end
    if target == nil then break end
    target.active = false
    rejected[target.info] = true
  end

  if next(rejected) == nil then return end
  room:cancelMove(moves, nil, function(_, info) return rejected[info] == true end)
end

Fk:loadTranslationTable { ["#ziqiao_replace_equip"] = "选择要替换的装备牌（%dest）" }

return M
