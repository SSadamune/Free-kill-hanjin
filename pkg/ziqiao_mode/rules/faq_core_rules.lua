-- 汉晋 FAQ 公共硬规则：
-- 1. 10 人（及以上）局同势力上限 4 人（第 5 人起转野），统一明置、效忠与升变预演；
-- 2. 7 人及以上局按设置补偿后置位；斗地主可另给两名农民殿后标记；
-- 3. 4 人及以下局，君主不可普通升变或死亡继位，首亮角色不获得「先驱」标记；
-- 4. 阴阳鱼标记通用获得上限为 5 枚，统一约束所有来源。
--
-- 本模块仅在汉晋模式房间内生效，其他模式透明委托原生行为。
local H = require "packages.hegemony.util"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local Ban = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.faction_ban"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local Initial = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.initial_hand"
local Opening = require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi.opening"
local PromptSkip = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prompt_skip"
local M = {}

M.MAX_KINGDOM_PLAYERS = Ban.MAX_KINGDOM_PLAYERS
M.MIN_LORD_PLAYERS = 5
M.MIN_COMPENSATION_SEAT = Initial.MIN_COMPENSATION_SEAT
M.MAX_YINYANG_FISH = 5
M.seatLuckSetting = Initial.seatLuckSetting
M.seatLuckNone = "ziqiao_late_seat_none"
M.seatLuckCard = Initial.seatLuckCard
M.seatDianhou = "ziqiao_late_seat_dianhou"

function M.seat_compensation(value)
  if value == M.seatLuckCard or value == M.seatDianhou then return value end
  return M.seatLuckNone
end

function M.grant_seat_dianhou(room)
  if Locked.isLandlord(room) and room:getSettings(Locked.dianhouKey) == true then
    for seat = 2, 3 do Dianhou.grant(room, room.players[seat]) end
    return
  end
  if #room.players < M.MIN_COMPENSATION_SEAT or Initial.seatCompensation(room) ~= M.seatDianhou then return end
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
  return Ban.populationLimit(total)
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
      if player:getMark("@!!companion") > 0 then player.tag.ziqiao_fa_companion_received = true end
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
    local luck_data = {
      discardInit = Initial.discard,
      playerList = table.map(data.who, Util.IdMapper),
    }
    -- Request 重抽时不使用返回值，在这里记录每次实际发出的牌。
    function luck_data.drawInit(room, player, n, fix_ids)
      luck_data[player.id].cards = Initial.draw(room, player, n, fix_ids)
    end

    local luckPlayers, qianshi = {}, {}
    for _, player in ipairs(data.who) do
      local early = Opening.early(room, player)
      local draw = early or Initial.deal(room, player)
      luck_data[player.id] = draw
      -- 提前发牌者已在选将框内完成全部选择；仅移去高岱者留到通常时点合并询问。
      if not early then
        if Opening.canRedraw(room, player) then
          table.insert(qianshi, player)
        elseif draw.luckTime > 0 then
          table.insert(luckPlayers, player)
        end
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

    for _, player in ipairs(qianshi) do
      Opening.ask(room, player, luck_data[player.id])
    end
    Opening.finish(room)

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
  require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards").installCompanion()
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

local FISH = "yinyangfish_skill&"

-- 与弃牌阶段的实际计数一致，例外手牌（如〖敏思〗的红桃）不占上限。
-- 客户端显示按钮与服务端接受点击、抑制询问时都按当前状态判断。
local function withinHandLimit(player)
  local limit = player:getMaxCards()
  if player:getHandcardNum() <= limit then return true end
  local skills = Fk:currentRoom().status_skills[MaxCardsSkill] or Util.DummyTable
  local count = 0
  for _, id in ipairs(player:getCardIds(Player.Hand)) do
    local card = Fk:getCardById(id)
    if table.every(skills, function(skill) return not skill:excludeFrom(player, card) end) then
      count = count + 1
      if count > limit then return false end
    end
  end
  return true
end

PromptSkip.register({
  id = FISH,
  skill_name = FISH,
  prompt_prefix = "#yinyangfish_max-ask",
  scope = "game",
  phase = Player.Discard,
  clear_on_hide_skill = false,
  can_skip = withinHandLimit,
  skip_label = "#ziqiao_yinyangfish-skip",
  setting_label = "#ziqiao_yinyangfish-setting",
})

Fk:loadTranslationTable {
  ["#ziqiao_yinyangfish-skip"] = "手牌未溢出则不再询问",
  ["#ziqiao_yinyangfish-setting"] = "阴阳鱼 · 本局手牌未溢出则不再询问",
}

-- 沿用国战标记原有的询问、支付、优先级和收益，仅在汉晋房间调整触发条件。
local function installDiscardMark(name, mark)
  for _, effect in ipairs(Fk.skills[name]:getSkeleton().effects) do
    if effect.event == fk.EventPhaseStart then
      local upstream = effect.triggerable
      effect.triggerable = function(self, event, target, player, data)
        if not Modes.inRoom(player.room) then return upstream(self, event, target, player, data) end
        return target == player and player.phase == Player.Discard
          and player:hasSkill(name) and player:getMark(mark) > 0
          and (name ~= FISH or not PromptSkip.isSkipped(player, FISH))
      end
    end
  end
end

function M.installServer(room)
  if room == nil or not Modes.inRoom(room) then return end
  if not room.ziqiaoFirstShowGuard then
    room.ziqiaoFirstShowGuard = true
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
  installDiscardMark(FISH, "@!!yinyangfish")
  installDiscardMark("wild_skill&", "@!!wild")
end

return M
