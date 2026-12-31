-- 选将框的特殊操作走同一个 MiniGame 请求。这里只修改手牌和个人重摸进度；
-- 隐士是否仍在框内、移去哪张武将牌、何时确认双将由选将模块裁决。
local Initial = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.initial_hand"
local M = {}
local qianshi = "ziqiao__skill_ys004_1"

function M.install(logic)
  local prepare = logic.prepareDrawPile
  function logic:prepareDrawPile()
    -- 原生次序为选将、公布武将、准备牌堆、发牌。若已在选将框中发牌，
    -- 不能再建一副牌堆，否则留在手里的实体牌会回到牌堆。
    if self.ziqiaoEarlyDeck then return end
    return prepare(self)
  end
end

local function state(room, player)
  return room.ziqiaoOpeningHands and room.ziqiaoOpeningHands[player.id]
end

function M.early(room, player)
  local s = state(room, player)
  return s and s.draw
end

function M.canRedraw(room, player)
  local s = state(room, player)
  return s and s.granted and not s.ended and not s.fixed
end

local function fewBasics(player)
  local count = 0
  local ids = player:getCardIds(Player.Hand)
  for _, id in ipairs(ids) do
    if Fk:getCardById(id).type == Card.TypeBasic then
      count = count + 1
      if count == 2 then return false end
    end
  end
  return #ids > 0
end

local function remaining(room, player, s)
  -- 〖肇始〗可能刚刚调整了座次。按当前座次重算资格，已用次数不会清零。
  return math.max(0, Initial.luckTime(room, player, s.draw) - s.spent)
end

local function actions(room, player, s)
  if s.fixed then return {} end
  if s.running then return { "stop", "qianshi" } end
  local choices = {}
  if M.canRedraw(room, player) and fewBasics(player) then table.insert(choices, "qianshi") end
  if remaining(room, player, s) > 0 then table.insert(choices, "luck") end
  if #choices > 0 then table.insert(choices, 1, "keep") end
  return choices
end

-- 仅随本人的选将框发送。重连时取当前的整手牌及同一份进度，不重新随机发牌。
function M.view(room, player)
  local s = state(room, player)
  if not s or not s.draw then return end
  return {
    hand = player:getCardIds(Player.Hand), actions = actions(room, player, s),
    running = s.running, fixed = s.fixed, luck = remaining(room, player, s),
  }
end

local function redraw(room, player, s, show)
  local data = s.draw
  if show then
    player:showCards(player:getCardIds(Player.Hand))
  else
    s.spent = s.spent + 1
  end
  Initial.discard(room, player, show)
  data.cards = Initial.draw(room, player, data.num, data.fix_ids)
  data.luckTime = remaining(room, player, s)
  if show then
    s.running = fewBasics(player)
    s.ended = not s.running
  end
end

function M.act(room, player, action)
  local s = state(room, player)
  if action == "ys003" or action == "ys004" then
    if not s then
      s = { granted = false, running = false, ended = false, fixed = false, spent = 0 }
      room.ziqiaoOpeningHands = room.ziqiaoOpeningHands or {}
      room.ziqiaoOpeningHands[player.id] = s
    end
    if action == "ys004" then
      if s.granted or s.fixed then return false end
      s.granted = true
    else
      if s.draw then return false end
      room.logic:prepareDrawPile()
      room.logic.ziqiaoEarlyDeck = true
      s.draw = Initial.deal(room, player)
    end
    return true
  end
  if not s or not s.draw or not table.contains(actions(room, player, s), action) then return false end
  if action == "keep" then
    s.fixed = true
  elseif action == "stop" then
    s.running, s.ended = false, true
  else
    redraw(room, player, s, action == "qianshi")
  end
  return true
end

-- 仅移去高岱、未提前发牌的人在通常时点看牌后再选。发牌结束的通知仍由
-- 同一个 GameEvent.DrawInitial 处理，使用最后一手的实体 ID。
function M.ask(room, player, data)
  local s = state(room, player)
  s.draw = data
  while true do
    local available = actions(room, player, s)
    if #available == 0 then break end
    local labels, byLabel = {}, {}
    for _, action in ipairs(available) do
      local label = action == "qianshi" and s.running and "continue" or action
      label = "ziqiao_opening_" .. label
      table.insert(labels, label)
      byLabel[label] = action
    end
    -- 取消或超时按首项“保留／结束”处理，不替玩家公开手牌。
    local reply = room:askToChoice(player, {
      skill_name = qianshi, choices = labels, prompt = "#ziqiao-opening:::" .. remaining(room, player, s),
    })
    if not M.act(room, player, byLabel[reply]) then break end
  end
end

function M.finish(room)
  room.ziqiaoOpeningHands = nil
  room.logic.ziqiaoEarlyDeck = nil
end

Fk:loadTranslationTable {
  ["ziqiao_opening_qianshi"] = "发动〖谦示〗",
  ["ziqiao_opening_continue"] = "继续〖谦示〗",
  ["ziqiao_opening_stop"] = "结束〖谦示〗",
  ["ziqiao_opening_luck"] = "使用手气卡",
  ["ziqiao_opening_keep"] = "保留这手",
  ["#ziqiao-opening"] = "起始手牌：手气卡剩余 %arg 次，〖谦示〗重摸须展示整手牌",
}
return M
