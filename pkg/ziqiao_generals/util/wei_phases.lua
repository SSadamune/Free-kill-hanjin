-- 魏区阶段组共享工具：轻辎/神速/设变/巧变共用。
--
-- 这里的函数只做两件事：
--   * 用公共的 canSkip/skip 接口判断与执行阶段跳过，不手写回合阶段表；
--   * 以“选两名角色 → 公开候选选场上牌 → 移动”完成“移动场上一张牌”，
--     选牌走引擎的 askToChooseCards（AskForPoxi），移动沿用引擎同源的区域、
--     原因与技能来源。不在此模块中推断规则；调用方负责时机、消耗与效果。
local H = require "packages.hegemony.util"

local M = {}

M.GOD_SPEED = "ziqiao__skill_wei008_1"

--- 取房间。客户端 ClientPlayer 没有 room 字段，退回当前房间。
---@param player ServerPlayer | ClientPlayer
---@return Room | Client
function M.currentRoom(player)
  return (player and player.room) or Fk:currentRoom()
end

--- 与技能拥有者势力相同的其他角色。
--- 轻辎发动前须已有同势力目标，以双方当前实际势力为准。
---@param room Room | Client
---@param player ServerPlayer | ClientPlayer
---@return ServerPlayer[] | ClientPlayer[]
function M.sameKingdomOthers(room, player)
  return table.filter(room:getPresentPlayers(), function(p)
    return p ~= player and not p:isRemoved() and H.compareKingdomWith(player, p)
  end)
end

--- 当前是否存在可移动的场上牌。
---@param room Room | Client
---@param flag? "e" | "j"
---@return boolean
function M.hasMovableBoardCard(room, flag)
  local movable = room:canMoveCardInBoard(flag, nil, {})
  return type(movable) == "table" and #movable > 0
end

--- 拆出真正参与移牌关系的角色：froms 至少有牌可移出，tos 至少能接收一张。
--- 引擎的 target_filter 只保证“第一个选中者名下有牌”，把这两个列表传给
--- askToChooseToMoveCardInBoard，可避免把完全没有场上牌的角色列入第一步。
---@param room Room
---@param flag? "e" | "j"
---@return ServerPlayer[] froms, ServerPlayer[] tos
function M.boardMoveParticipants(room, flag, allowed)
  local froms, tos = {}, {}
  local players = allowed and room:getPresentPlayers() or room.alive_players
  local function canMove(from, to)
    if not allowed then return from:canMoveCardsInBoardTo(to, flag, {}) end
    return table.find(from:getCardIds(flag or "ej"), function(id) return allowed(from, to, id) end) ~= nil
  end
  for _, from in ipairs(players) do
    for _, to in ipairs(players) do
      if from ~= to and canMove(from, to) then
        table.insertIfNeed(froms, from)
        table.insertIfNeed(tos, to)
      end
    end
  end
  return froms, tos
end

--- 两名角色之间当前可移动的场上牌，按来源角色分组（装备区与判定区合并）。
--- 与引擎 askToMoveCardInBoard 的筛选一致：装备牌看目标是否有空装备栏，判定牌
--- 看目标是否被禁止，双向都收集，虚拟装备同样按 canMoveCardInBoardTo 判断。
--- 分组标题用座位键，由客户端按公开信息翻译，不暴露暗置武将。
---@param one ServerPlayer
---@param two ServerPlayer
---@param flag? "e" | "j"
---@return table[] groups
function M.movableBoardCardGroups(one, two, flag, allowed)
  local canMove = allowed or function(from, to, id) return from:canMoveCardInBoardTo(to, id) end
  local groups = {}
  local function collect(owner, other)
    local ids = {}
    if not flag or flag == "e" then
      for _, id in ipairs(owner:getCardIds(Player.Equip)) do
        if canMove(owner, other, id) then table.insert(ids, id) end
      end
    end
    if not flag or flag == "j" then
      for _, id in ipairs(owner:getCardIds(Player.Judge)) do
        if canMove(owner, other, id) then table.insert(ids, id) end
      end
    end
    if #ids > 0 then
      table.insert(groups, { "seat#" .. tostring(owner.seat), ids })
    end
  end
  collect(one, two)
  collect(two, one)
  return groups
end

--- 公共两步式“移动场上一张牌”：先由引擎的两步式选人筛出确有可移动牌的两名
--- 角色，再由公开的 askToChooseCards 候选面板在其中一人的装备/判定区选牌，
--- 最后按引擎同样的区域、原因、技能来源执行移动。可选移牌任一步取消都不移动。
--- 第二步只列出两人之间当前真正可移动的牌；没有候选时不询问。
---@param room Room
---@param player ServerPlayer
---@param skillName string
---@param flag? "e" | "j"
---@param prompt? string
---@return { card: Card, from: ServerPlayer, to: ServerPlayer }?
function M.moveCardInBoard(room, player, skillName, flag, prompt, options)
  options = options or {}
  local allowed = options.allowed
  local froms, tos = M.boardMoveParticipants(room, flag, allowed)
  if #froms == 0 or #tos == 0 then return nil end
  local targets = room:askToChooseToMoveCardInBoard(player, {
    flag = flag,
    skill_name = skillName,
    prompt = prompt or "#ziqiao_wei_move_board",
    cancelable = options.cancelable ~= false,
    exclude_ids = options.exclude_ids,
    froms = froms,
    tos = tos,
  })
  local targetOne, targetTwo
  if type(targets) == "table" then targetOne, targetTwo = targets[1], targets[2] end
  if not table.contains(froms, targetOne) or not table.contains(tos, targetTwo) or targetOne == targetTwo then
    if options.cancelable ~= false then return nil end
    -- 引擎的强制选人兜底会从全场取一对，可能越过技能限定的来源（如〖争竞〗的输家）。
    froms, tos = M.boardMoveParticipants(room, flag, allowed)
    -- 两个列表按合法配对同时插入，首项来自同一对。
    targetOne, targetTwo = froms[1], tos[1]
    if not targetOne then return nil end
  end
  local groups = M.movableBoardCardGroups(targetOne, targetTwo, flag, allowed)
  -- 双坐骑等限制比引擎的通用空栏判定更严格；该组合无牌可移时，重新列出合法接收者。
  if allowed and #groups == 0 then
    local receivers = table.filter(tos, function(to)
      return table.find(targetOne:getCardIds(flag or "ej"), function(id) return allowed(targetOne, to, id) end) ~= nil
    end)
    if #receivers == 0 then return nil end
    local selected = room:askToChoosePlayers(player, {
      targets = receivers, min_num = 1, max_num = 1, skill_name = skillName,
      prompt = prompt, cancelable = options.cancelable ~= false,
    })
    targetTwo = selected and selected[1]
    if not table.contains(receivers, targetTwo) then return nil end
    groups = M.movableBoardCardGroups(targetOne, targetTwo, flag, allowed)
  end
  local offered, sources = {}, {}
  for _, group in ipairs(groups) do
    for _, id in ipairs(group[2]) do
      table.insert(offered, id)
      sources[id] = room:getCardOwner(id)
    end
  end
  if #offered == 0 then return nil end

  local chosen = room:askToChooseCards(player, {
    target = player,
    flag = { card_data = groups },
    min = 1,
    max = 1,
    skill_name = skillName,
    prompt = "#ziqiao_move_board_pick:" .. targetOne.id .. ":" .. targetTwo.id,
    cancelable = options.cancelable ~= false,
  })
  if targetOne.dead or targetTwo.dead or targetOne:isRemoved() or targetTwo:isRemoved() then return nil end

  -- 必选回包失效时也只在原候选中补选，重新检查来源、区域及接收方当前的栏位。
  local function stillMovable(id)
    local from = sources[id]
    if not from or room:getCardOwner(id) ~= from then return false end
    local area = room:getCardArea(id)
    if not ((flag ~= "j" and area == Card.PlayerEquip) or (flag ~= "e" and area == Card.PlayerJudge)) then
      return false
    end
    local to = from == targetOne and targetTwo or targetOne
    if allowed then return allowed(from, to, id) end
    return from:canMoveCardInBoardTo(to, id)
  end
  local id = type(chosen) == "table" and #chosen == 1 and chosen[1] or nil
  if not stillMovable(id) then
    if options.cancelable ~= false then return nil end
    id = table.find(offered, stillMovable)
    if not id then return nil end
  end
  local from = sources[id]
  local to = from == targetOne and targetTwo or targetOne

  -- 与引擎 askToMoveCardInBoard 同源：虚拟装备取虚拟牌，区域、原因、技能来源、
  -- 操作者保持一致。
  local cardToMove = from:getVirtualEquip(id) or Fk:getCardById(id)
  if cardToMove == nil then return nil end
  room:moveCardTo(
    cardToMove,
    cardToMove.type == Card.TypeEquip and Player.Equip or Player.Judge,
    to,
    fk.ReasonPut,
    skillName,
    nil,
    true,
    player
  )
  return { card = cardToMove, id = id, from = from, to = to }
end

Fk:loadTranslationTable {
  ["#ziqiao_wei_move_board"] = "选择两名角色，然后移动其中一人场上的一张牌",
  ["#ziqiao_move_board_pick"] = "选择要移动的场上牌",
}

return M
