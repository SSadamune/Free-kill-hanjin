-- 汉晋 FAQ 公共硬规则：
-- 1. 10 人（及以上）局同势力上限 4 人（第 5 人起转野），统一明置、效忠与升变预演；
-- 2. 启用后置位补偿时，7 人及以上局的 7 号位起各有 1 次额外手气卡；
-- 3. 4 人及以下局，君主不可普通升变或死亡继位，首亮角色不获得「先驱」标记；
-- 4. 阴阳鱼标记通用获得上限为 5 枚，统一约束所有来源。
--
-- 本模块仅在汉晋模式房间内生效，其他模式透明委托原生行为。
local H = require "packages.hegemony.util"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local Locked = require "packages.qiao.pkg.qiao_mode.rules.locked_factions"
local Dianhou = require "packages.qiao.pkg.qiao_mode.rules.dianhou"
local M = {}

M.MAX_KINGDOM_PLAYERS = 4
M.MIN_LORD_PLAYERS = 5
M.MIN_COMPENSATION_SEAT = 7
M.MAX_YINYANG_FISH = 5
M.seatLuckSetting = "qiao_late_seat_compensation"
M.seatLuckNone = "qiao_late_seat_none"
M.seatLuckCard = "qiao_late_seat_luck_card"
M.seatDianhou = "qiao_late_seat_dianhou"

function M.seat_compensation(value)
  if value == M.seatLuckCard or value == M.seatDianhou then return value end
  return M.seatLuckNone
end

function M.grant_seat_dianhou(room)
  if room:getSettings("gameMode") ~= Modes.free or room:getSettings(M.seatLuckSetting) ~= M.seatDianhou then return end
  for _, player in ipairs(room.players) do
    if player.seat >= M.MIN_COMPENSATION_SEAT then Dianhou.grant(room, player) end
  end
end

local revealWasUnknownDepth = setmetatable({}, { __mode = "k" })

function M.revealingUnknown(player)
  local stack = revealWasUnknownDepth[player]
  return stack ~= nil and stack[#stack] == true
end

local function isUnknown(kingdom)
  return kingdom == nil or kingdom == "" or kingdom == "unknown"
end

function M.guaranteed_kingdom(room, player)
  if Locked.isHumanVsAI(room) or (Locked.isLandlord(room) and player.seat >= 2) then
    local kingdom = player:getMark("__heg_kingdom")
    if type(kingdom) == "string" and not isUnknown(kingdom) and kingdom ~= "wild" then
      return kingdom
    end
  end
end

--- 名额包含已死亡且已确定同势力的角色。
function M.count_kingdom(room, kingdom, except)
  local count = 0
  for _, player in ipairs(room.players) do
    if player ~= except and player.kingdom == kingdom then count = count + 1 end
  end
  return count
end

function M.max_kingdom_players(room)
  if Locked.isLandlord(room) then return 2 end
  local total = room and room.players and #room.players or 0
  if Locked.isHumanVsAI(room) then return total end
  return math.min(total // 2, M.MAX_KINGDOM_PLAYERS)
end

function M.allows_lord_ascension(room)
  local total = room and room.players and #room.players or 0
  return total >= M.MIN_LORD_PLAYERS
end

function M.allows_first_show_vanguard(room)
  local total = room and room.players and #room.players or 0
  return total >= M.MIN_LORD_PLAYERS
end

--- 在 fk.GeneralShown 最早期强制执行汉晋同势力人数上限（10 人局第 5 人起转野）。
--- 仅对本次 revealGeneral 之前仍为 unknown 的角色生效，避免已属该势力的角色再亮
--- 另一张将牌时被误判转野；死亡同势力角色计入名额，君主在场不豁免。
function M.enforce_reveal_overflow(room, player)
  if room == nil or player == nil or not Modes.inRoom(room) then return false end
  local stack = revealWasUnknownDepth[player]
  if stack == nil or #stack == 0 or not stack[#stack] then return false end
  local kingdom = player.kingdom
  if isUnknown(kingdom) or kingdom == "wild" then return false end
  if M.count_kingdom(room, kingdom, player) >= M.max_kingdom_players(room) then
    room:setPlayerProperty(player, "kingdom", "wild")
    return true
  end
  return false
end

local function installYinyangCap()
  local original = H.addHegMark
  H.addHegMark = function(player, markName, number)
    local room = player and player.room
    if markName == "companion" and (number or 1) > 0 and Modes.inRoom(room) then
      original(player, markName, number)
      if player:getMark("@!!companion") > 0 then player.tag.qiao_fa_companion_received = true end
      return
    end
    if not Modes.inRoom(room) or markName ~= "yinyangfish" then
      return original(player, markName, number)
    end
    local req = number or 1
    if req <= 0 then return end
    local current = player:getMark("@!!yinyangfish") or 0
    local allowed = math.max(0, M.MAX_YINYANG_FISH - current)
    local actual = math.min(req, allowed)
    if actual <= 0 then return end
    return original(player, markName, actual)
  end
end

local function installRevealOverflowGuard()
  local spClass = ServerPlayer
  if spClass == nil then
    local ok, mod = pcall(require, "ltk.server.serverplayer")
    if ok then spClass = mod end
  end
  if spClass == nil or type(spClass.revealGeneral) ~= "function" then return end
  local original = spClass.revealGeneral
  spClass.revealGeneral = function(self, isDeputy, no_trigger)
    local room = self and self.room
    if not Modes.inRoom(room) then
      return original(self, isDeputy, no_trigger)
    end
    if (isDeputy and self.deputyGeneral or self.general) == "anjiang" then
      require("packages.qiao.pkg.qiao_mode.rules.special_identity").beforeReveal(room, self, isDeputy)
    end
    local stack = revealWasUnknownDepth[self]
    if stack == nil then
      stack = {}
      revealWasUnknownDepth[self] = stack
    end
    stack[#stack + 1] = isUnknown(self.kingdom)
    if stack[#stack] and (isDeputy and self.deputyGeneral or self.general) == "anjiang" then
      local kingdom = M.guaranteed_kingdom(room, self)
      if kingdom then
        -- The upstream reveal treats an already determined kingdom as exempt
        -- from its hard-coded half-table limit. Only the reveal publishes it.
        self.kingdom = kingdom
      end
    end
    local ok, result = pcall(original, self, isDeputy, no_trigger)
    stack[#stack] = nil
    if #stack == 0 then revealWasUnknownDepth[self] = nil end
    if not ok then error(result, 0) end
    return result
  end
end

-- 与锁定引擎 ltk/server/events/gameflow.lua 保持一致的初始发牌与重抽辅助。
local function drawInit(room, player, n, fix_ids)
  local cardIds = room:tableRandomPick(room.draw_pile, n)
  if fix_ids then
    cardIds = room:tableRandomPick(fix_ids, n)
    if #cardIds < n then
      table.insertTable(cardIds, room:tableRandomPick(room.draw_pile, n - #cardIds))
    end
  end
  player:addCards(Player.Hand, cardIds)
  for _, id in ipairs(cardIds) do
    Fk:filterCard(id, player)
  end

  local move_to_notify = {
    moveInfo = {},
    to = player,
    toArea = Card.PlayerHand,
    moveReason = fk.ReasonDraw,
  }
  for _, id in ipairs(cardIds) do
    table.insert(move_to_notify.moveInfo, {
      cardId = id,
      fromArea = room:getCardArea(id),
    })
  end
  room:notifyMoveCards(nil, { move_to_notify })

  for _, id in ipairs(cardIds) do
    table.removeOne(room.draw_pile, id)
    room:setCardArea(id, Card.PlayerHand, player.id)
  end
  room:syncDrawPile()
  return cardIds
end

local function discardInit(room, player)
  local cardIds = player:getCardIds(Player.Hand)
  player:removeCards(Player.Hand, cardIds)

  local move_to_notify = {
    moveInfo = {},
    from = player,
    toArea = Card.DrawPile,
    moveReason = fk.ReasonJustMove,
  }
  local move_to_void_notify = {
    moveInfo = {},
    from = player,
    toArea = Card.Void,
    moveReason = fk.ReasonJustMove,
  }
  for _, id in ipairs(cardIds) do
    if id > 0 then
      table.insert(move_to_notify.moveInfo, {
        cardId = id,
        fromArea = Card.PlayerHand,
      })
      table.insert(room.draw_pile, id)
    else
      table.insert(move_to_void_notify.moveInfo, {
        cardId = id,
        fromArea = Card.PlayerHand,
      })
      table.insert(room.void, id)
    end
  end

  for _, id in ipairs(cardIds) do
    Fk:filterCard(id, nil)
  end

  local moves = {}
  if #move_to_notify.moveInfo > 0 then table.insert(moves, move_to_notify) end
  if #move_to_void_notify.moveInfo > 0 then table.insert(moves, move_to_void_notify) end
  room:notifyMoveCards(nil, moves)

  for _, id in ipairs(cardIds) do
    room:setCardArea(id, table.contains(room.draw_pile, id) and Card.DrawPile or Card.Void, nil)
  end
  room:syncDrawPile()
end

local function installSeatLuckCard()
  if GameEvent == nil or GameEvent.DrawInitial == nil or type(GameEvent.DrawInitial.main) ~= "function" then
    return
  end
  local original = GameEvent.DrawInitial.main
  GameEvent.DrawInitial.main = function(self)
    local room = self.room
    local data = self.data
    if not Modes.inRoom(room) or data == nil or data.disable_luck then
      return original(self)
    end

    data.who = data.who or room.alive_players
    local mode = room:getGameMode()
    local collection = mode.name == Modes.collection or Modes.isLocked(mode.name)
    local seatLuckEnabled = #room.players >= M.MIN_COMPENSATION_SEAT
      and (collection or room:getSettings(M.seatLuckSetting) == M.seatLuckCard)
    local baseLuck = collection and 0 or math.max(0, room:getSettings("luckTime") or 0)
    local luck_data = {
      discardInit = discardInit,
      playerList = table.map(data.who, Util.IdMapper),
    }
    -- Request 重抽时不使用返回值，在这里记录每次实际发出的牌。
    function luck_data.drawInit(room, player, n, fix_ids)
      luck_data[player.id].cards = drawInit(room, player, n, fix_ids)
    end

    local luckPlayers = {}
    for _, player in ipairs(data.who) do
      local adjusted = mode:getAdjustedProperty(player)
      local draw_data = DrawInitialData:new { num = 4 + (adjusted.draw_init or 0) }
      room.logic:trigger(fk.DrawInitialCards, player, draw_data)
      luck_data[player.id] = draw_data
      local extra = tonumber(draw_data.extra_luck_time) or 0
      local seatLuck = seatLuckEnabled and player.seat >= M.MIN_COMPENSATION_SEAT and 1 or 0
      local totalLuck = baseLuck + seatLuck + math.max(0, extra)
      if player.id < 0 then
        totalLuck = 0
      end
      luck_data[player.id].luckTime = totalLuck
      if totalLuck > 0 then
        table.insert(luckPlayers, player)
      end
      if draw_data.num > 0 then
        luck_data.drawInit(room, player, draw_data.num, draw_data.fix_ids)
      else
        draw_data.cards = Util.DummyTable
      end
    end

    if #luckPlayers > 0 then
      local request = Request:new(luckPlayers, "AskForSkillInvoke")
      for _, p in ipairs(luckPlayers) do
        local times = luck_data[p.id].luckTime
        request:setData(p, { "AskForLuckCard", "#AskForLuckCard:::" .. times })
      end
      request.focus_text = "AskForLuckCard"
      request.luck_data = luck_data
      request.accept_cancel = true
      request:ask()
    end

    room:shuffleTable(room.draw_pile)
    for _, id in ipairs(room.draw_pile) do
      room:setCardArea(id, Card.DrawPile, nil)
    end
    room:syncDrawPile()
    for _, player in ipairs(data.who) do
      local draw_data = luck_data[player.id]
      draw_data.luckTime = nil
      room.logic:trigger(fk.AfterDrawInitialCards, player, draw_data)
    end
  end
end

--- 先驱只须观看仍在场的其他角色。已移出游戏的角色仍在 alive_players 中。
local function hasVanguardTarget(room, player)
  return table.find(room:getPresentPlayers(), function(other)
    return other ~= player and (other.general == "anjiang" or other.deputyGeneral == "anjiang")
  end) ~= nil
end

local function installVanguardTargets()
  local vanguard = Fk.skills["vanguard_skill&"]
  local targetNum = vanguard.target_num
  vanguard.target_num = function(self, player)
    local room = Fk:currentRoom()
    if not Modes.inRoom(room) then return targetNum(self, player) end
    return hasVanguardTarget(room, player) and 1 or 0
  end

  local wild = Fk.skills["wild_skill&"]
  local minTargets, maxTargets = wild.min_target_num, wild.max_target_num
  local function choosingVanguard(skill)
    local choice = skill.interaction and skill.interaction.data
    return choice == nil or choice == "wild_vanguard"
  end
  wild.min_target_num = function(self, player)
    local room = Fk:currentRoom()
    if not Modes.inRoom(room) or Fk.currentResponsePattern then return minTargets end
    return choosingVanguard(self) and hasVanguardTarget(room, player) and 1 or 0
  end
  wild.max_target_num = function(self)
    if not Modes.inRoom(Fk:currentRoom()) or Fk.currentResponsePattern then return maxTargets end
    return choosingVanguard(self) and 1 or 0
  end
  local refresh = wild.refresh_interaction
  wild.refresh_interaction = function(self, player, cards, targets, ...)
    local choices = refresh(self, player, cards, targets, ...)
    local room = Fk:currentRoom()
    if Modes.inRoom(room) and not Fk.currentResponsePattern then
      if #targets > 0 or not hasVanguardTarget(room, player) then
        table.insertIfNeed(choices, "wild_vanguard")
      else
        table.removeOne(choices, "wild_vanguard")
      end
    end
    return choices
  end
end

function M.install()
  if M._installed then return end
  M._installed = true
  require("packages.qiao.pkg.qiao_mode.rules.heg_mark_cards").installCompanion()
  installYinyangCap()
  installVanguardTargets()
  local compareExpected = H.compareExpectedKingdomWith
  H.compareExpectedKingdomWith = function(from, to, diff, ...)
    if from ~= to and isUnknown(from.kingdom) and not isUnknown(to.kingdom) then
      local kingdom = M.guaranteed_kingdom(Fk:currentRoom(), from)
      if kingdom then return (kingdom == H.getKingdom(to)) ~= (diff == true) end
    end
    return compareExpected(from, to, diff, ...)
  end
end

-- 沿用国战标记原有的询问、支付、优先级和收益，只在汉晋房间放宽弃牌阶段的门槛。
local function installDiscardMark(name, mark)
  for _, effect in ipairs(Fk.skills[name]:getSkeleton().effects) do
    if effect.event == fk.EventPhaseStart then
      local upstream = effect.triggerable
      effect.triggerable = function(self, event, target, player, data)
        if not Modes.inRoom(player.room) then return upstream(self, event, target, player, data) end
        return target == player and player.phase == Player.Discard
          and player:hasSkill(name) and player:getMark(mark) > 0
      end
    end
  end
end

function M.installServer(room)
  if room == nil or not Modes.inRoom(room) then return end
  if not room.qiaoFirstShowGuard then
    room.qiaoFirstShowGuard = true
    local setTag = room.setTag
    function room:setTag(key, value)
      -- 死亡翻牌仍派发 GeneralShown；只拒绝上游给死者登记普通首亮资格。
      if key == "TheFirstToShowRewarded" and type(value) == "number" then
        local first = self:getPlayerById(value)
        if first and first.dead then return end
      end
      return setTag(self, key, value)
    end
  end
  if M._serverInstalled then return end
  M._serverInstalled = true
  installRevealOverflowGuard()
  installSeatLuckCard()
  installDiscardMark("yinyangfish_skill&", "@!!yinyangfish")
  installDiscardMark("wild_skill&", "@!!wild")
end

return M
