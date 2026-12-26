local support = __dofile("../../../tests/support/hegemony.lua")
local Opening = require "packages.qiao.pkg.qiao_yinshi.opening"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.selection"
local Draft = require "packages.qiao.pkg.qiao_yinshi.draft"
local Hermit = require "packages.qiao.pkg.qiao_yinshi.catalog"
local playerChoice = "qiao__skill_ys004_1"

Testqiao_yinshi_opening = { tearDown = support.clearRoom }

-- 仅控制本人的起手牌构成。取的仍是本局真实牌堆里的牌。
local function handWith(pile, n, basics)
  local hand = {}
  for _, id in ipairs(pile) do
    local basic = Fk:getCardById(id).type == Card.TypeBasic
    if (basic and basics > 0) or (not basic and n - #hand > basics) then
      table.insert(hand, id)
      if basic then basics = basics - 1 end
      if #hand == n then return hand end
    end
  end
  error("牌堆无法提供预定的起手牌")
end

-- 在真实选将时点调用操作；继续执行原生建堆、挂载技能、起始发牌及手气卡。
local function run(spec)
  local h = { decks = 0, initial = 0, shown = {}, prompts = {}, hands = {} }
  local ask, request, deal = Selection.ask, Request.ask, Draft.deal
  if spec.live then
    -- 只固定隐士在发框洗牌中的位置，正常执行替换、回收和选将请求。
    function Draft.deal(room, offers, hermits)
      local shuffle = room.shuffleTable
      function room:shuffleTable(slots)
        self.shuffleTable = shuffle
        local last = #slots
        for seat = 1, (spec.seat or 7) - 1 do last = last - #offers[self.players[seat]] end
        for _, name in ipairs({ Hermit.ys003, Hermit.ys004 }) do
          local index = table.indexOf(slots, name)
          assert(index > 0)
          slots[index], slots[last] = slots[last], slots[index]
          last = last - 1
        end
      end
      return deal(room, offers, hermits)
    end
  end
  function Selection.ask(room, players, ...)
    local player = players[spec.seat or 7]
    h.player, h.other = player, players[3]
    local notify, trigger = room.doBroadcastNotify, room.logic.trigger
    local drawNext = false
    function room:doBroadcastNotify(cmd, data, ...)
      if cmd == "PrepareDrawPile" then
        h.decks = h.decks + 1
        h.deckSize = #data
      elseif cmd == "ShowCard" and data[2] == player.id then
        table.insert(h.shown, table.simpleClone(data[1]))
      end
      return notify(self, cmd, data, ...)
    end
    function room.logic:trigger(event, target, data, ...)
      local ret, obj = trigger(self, event, target, data, ...)
      if target == player and event == fk.DrawInitialCards then
        h.initial = h.initial + 1
        if spec.adjust then spec.adjust(data, room) end
        drawNext = true
      elseif target == player and event == fk.AfterDrawInitialCards then
        h.after = table.simpleClone(data.cards)
      end
      return ret, obj
    end
    local pick, notifyMove = room.tableRandomPick, room.notifyMoveCards
    function room:notifyMoveCards(recipients, moves, ...)
      if moves[1] and moves[1].from == player and moves[1].toArea == Card.DrawPile then drawNext = true end
      return notifyMove(self, recipients, moves, ...)
    end
    function room:tableRandomPick(pile, n)
      if drawNext and pile == room.draw_pile then
        drawNext = false
        local cards = handWith(pile, n, assert(spec.basics[#h.hands + 1], "意外的重复发牌"))
        table.insert(h.hands, table.simpleClone(cards))
        return cards
      end
      return pick(self, pile, n)
    end
    local choose = room.askToChoice
    function room:askToChoice(who, params)
      if params.skill_name == playerChoice then
        lu.assertIs(who, player)
        table.insert(h.prompts, table.map(params.choices, function(key) return Fk:translate(key) end))
        local answer = (spec.replies or {})[#h.prompts]
        return answer and ("qiao_opening_" .. answer) or params.choices[1]
      end
      return choose(self, who, params)
    end
    if spec.select then spec.select(room, player, h) end
    return ask(room, players, ...)
  end
  function Request:ask(...)
    if spec.live and self.focus_text == "AskForGeneral" then
      local send = self._sendPacket
      function self:_sendPacket(p)
        send(self, p)
        if p == self.players[#self.players] then spec.live(self, h) end
      end
    elseif self.focus_text == "AskForLuckCard" then
      h.regular = table.map(self.players, Util.IdMapper)
    end
    return request(self, ...)
  end
  local backend
  if spec.mode == "qiao_locked_2v2" then
    for id = 5, 8 do ClientInstance:removePlayer({ id }) end
    backend = FkTest.createFakeRoom({ 1, 2, 3, 4 })
  end
  local ok, room = pcall(support.createRoom, {
    mode = spec.mode or "qiao_heg_mode", realSelection = true, settings = spec.settings, backend = backend,
  })
  Selection.ask, Request.ask, Draft.deal = ask, request, deal
  assert(ok, room)
  local p = h.player
  lu.assertEquals({ h.decks, h.initial, #h.hands }, { 1, 1, #spec.basics })
  lu.assertEquals(table.contains(h.regular or {}, p.id), spec.expectRegular == true)
  lu.assertEquals(p:getCardIds("h"), h.hands[#h.hands])
  lu.assertEquals(h.after, p:getCardIds("h"))
  lu.assertNil(Opening.view(room, p))
  local deck = table.simpleClone(room.draw_pile)
  for _, who in ipairs(room.players) do
    for _, id in ipairs(who:getCardIds("h")) do
      lu.assertEquals(room:getCardArea(id), Card.PlayerHand)
      lu.assertIs(room:getCardOwner(id), who)
      lu.assertFalse(table.contains(deck, id))
      table.insert(deck, id)
    end
  end
  lu.assertEquals(#deck, h.deckSize)
  return h
end

function Testqiao_yinshi_opening:testEarlyLuckThenGaodaiBeforePairing()
  local h = run {
    basics = { 2, 1, 2 }, settings = { luckTime = 3 },
    select = function(room, p, flow)
      lu.assertNil(Opening.view(room, p))
      lu.assertFalse(Opening.act(room, p, "luck"))
      lu.assertTrue(Opening.act(room, p, "ys003"))
      lu.assertFalse(Opening.act(room, p, "ys003"))
      lu.assertNil(Opening.view(room, flow.other))
      local first = Opening.view(room, p)
      lu.assertEquals({ first.luck, first.actions }, { 1, { "keep", "luck" } })
      lu.assertEquals(first.hand, p:getCardIds("h"))
      for _, id in ipairs(first.hand) do
        lu.assertTrue(p:cardVisible(id))
        lu.assertFalse(flow.other:cardVisible(id))
      end
      lu.assertTrue(Opening.act(room, p, "luck"))
      lu.assertFalse(Opening.act(room, p, "luck"))
      lu.assertTrue(Opening.act(room, p, "ys004"))
      lu.assertFalse(Opening.act(room, p, "ys004"))
      lu.assertEquals(Opening.view(room, p).actions, { "keep", "qianshi" })
      lu.assertTrue(Opening.act(room, p, "qianshi"))
      lu.assertFalse(Opening.act(room, p, "qianshi"))
      lu.assertEquals(Opening.view(room, p).hand, flow.hands[3])
      lu.assertEquals(flow.other.card_tracker:getPlayerKnownCards(p, Player.Hand).known_cards, {})
    end,
  }
  lu.assertEquals(h.shown, { h.hands[2] })
  lu.assertEquals(h.prompts, {})
end

function Testqiao_yinshi_opening:testReplacedEquipmentSlotSurvivesQianshi()
  local printed
  local h = run {
    mode = "qiao_free_mode", seat = 2, basics = { 0, 2 },
    settings = { qiao_candidate_kingdoms = { "wei", "shu" }, qiao_kingdom_limit = 2 },
    adjust = function(_, room)
      -- 禁汉后四海流钱的位置补印过河拆桥，固定把它发到第一手。
      printed = assert(table.find(room.draw_pile, function(id)
        return id < 0 and Fk:getCardById(id).name == "qiao__dismantlement"
      end))
      table.removeOne(room.draw_pile, printed)
      table.insert(room.draw_pile, 1, printed)
    end,
    select = function(room, p)
      lu.assertTrue(Opening.act(room, p, "ys003"))
      lu.assertTrue(Opening.act(room, p, "ys004"))
      lu.assertTrue(table.contains(p:getCardIds("h"), printed))
      lu.assertTrue(Opening.act(room, p, "qianshi"))
      lu.assertEquals(room:getCardArea(printed), Card.DrawPile)
      lu.assertTrue(table.contains(room.draw_pile, printed))
      lu.assertFalse(table.contains(room.void, printed))
    end,
  }
  lu.assertTrue(table.contains(h.shown[1], printed))
end

function Testqiao_yinshi_opening:testEarlyGaodaiStopsBeforeLastLuck()
  local h = run {
    mode = "qiao_free_mode", seat = 2, basics = { 1, 0, 0 }, settings = { luckTime = 1 },
    select = function(room, p, flow)
      lu.assertTrue(Opening.act(room, p, "ys004"))
      lu.assertNil(Opening.view(room, p))
      lu.assertFalse(Opening.act(room, p, "qianshi"))
      lu.assertTrue(Opening.act(room, p, "ys003"))
      lu.assertTrue(Opening.act(room, p, "qianshi"))
      local saved = Opening.view(room, p)
      lu.assertTrue(saved.running)
      lu.assertEquals(saved.actions, { "stop", "qianshi" })
      lu.assertFalse(Opening.act(room, p, "luck"))
      lu.assertEquals(Opening.view(room, p), saved)
      lu.assertTrue(Opening.act(room, p, "stop"))
      lu.assertTrue(Opening.act(room, p, "luck"))
      lu.assertFalse(Opening.act(room, p, "qianshi"))
      lu.assertEquals(Opening.view(room, p).actions, {})
    end,
  }
  lu.assertEquals(h.shown, { h.hands[1] })
  lu.assertEquals(h.prompts, {})
end

local function onlyGaodai(room, p)
  lu.assertTrue(Opening.act(room, p, "ys004"))
  lu.assertNil(Opening.view(room, p))
  lu.assertEquals(p:getHandcardNum(), 0)
end

function Testqiao_yinshi_opening:testRegularQianshiRepeatsAndDoesNotSpendSeatLuck()
  local h = run {
    basics = { 1, 0, 2, 1 }, select = onlyGaodai, replies = { "qianshi", "continue", "luck" },
  }
  lu.assertEquals(h.prompts, {
    { "保留这手", "发动〖谦示〗", "使用手气卡" }, { "结束〖谦示〗", "继续〖谦示〗" },
    { "保留这手", "使用手气卡" },
  })
  lu.assertEquals(h.shown, { h.hands[1], h.hands[2] })
end

function Testqiao_yinshi_opening:testRegularFreeLuckOnBothSidesOfQianshi()
  local h = run {
    mode = "qiao_free_mode", settings = { luckTime = 2 }, select = onlyGaodai,
    basics = { 2, 1, 0, 0 }, replies = { "luck", "qianshi", "stop", "luck" },
  }
  lu.assertEquals(h.prompts, {
    { "保留这手", "使用手气卡" }, { "保留这手", "发动〖谦示〗", "使用手气卡" },
    { "结束〖谦示〗", "继续〖谦示〗" }, { "保留这手", "使用手气卡" },
  })
  lu.assertEquals(h.shown, { h.hands[2] })
end

function Testqiao_yinshi_opening:testKeepPublishesNothing()
  local h = run { select = onlyGaodai, basics = { 0 }, replies = { "keep" } }
  lu.assertEquals(h.shown, {})
  lu.assertEquals(#h.prompts, 1)
end

function Testqiao_yinshi_opening:testInitialAdjustmentsAndSeatRotationDoNotResetLuck()
  local h = run {
    basics = { 2, 0 }, adjust = function(data) data.num, data.extra_luck_time = 5, 1 end,
    select = function(room, p, flow)
      lu.assertTrue(Opening.act(room, p, "ys003"))
      lu.assertEquals({ #Opening.view(room, p).hand, Opening.view(room, p).luck }, { 5, 2 })
      lu.assertTrue(Opening.act(room, p, "luck"))
      local old = room.players
      room:arrangeSeats(table.connect(table.slice(old, 7), table.slice(old, 1, 7)))
      lu.assertEquals(Opening.view(room, p).luck, 0)
      room:arrangeSeats(old)
      lu.assertEquals(Opening.view(room, p).luck, 1)
      lu.assertTrue(Opening.act(room, p, "keep"))
      lu.assertTrue(Opening.view(room, p).fixed)
      lu.assertFalse(Opening.act(room, p, "ys004"))
      lu.assertFalse(Opening.act(room, p, "luck"))
    end,
  }
  lu.assertEquals(h.shown, {})
end

function Testqiao_yinshi_opening:testDecliningBothHermitsKeepsNormalOpeningAndSeatLuck()
  local h = run {
    basics = { 1 }, expectRegular = true,
    live = function(req, flow)
      local p = flow.player
      local prop = req.data[p.id].component.model.prop
      lu.assertEquals(#prop.generals, 7)
      lu.assertTrue(table.contains(prop.extraData.yinshi.actions, "ys003"))
      lu.assertTrue(table.contains(prop.extraData.yinshi.actions, "ys004"))
      lu.assertNil(prop.extraData.yinshi.opening)
      lu.assertEquals({ flow.decks, p:getHandcardNum() }, { 0, 0 })
      lu.assertEquals(#req.default_reply[p.id], 2)
      FkTest.setNextReplies(p, { req.default_reply[p.id] })
    end,
  }
  lu.assertEquals(h.player:getHandcardNum(), 4)
  lu.assertEquals({ h.prompts, h.shown }, { {}, {} })
end

function Testqiao_yinshi_opening:testPrivateDraftUpdatesAndReconnect()
  local h = run {
    basics = { 0, 0, 2 },
    live = function(req, flow)
      local p = flow.player
      local function update(action)
        req.room:handleUpdateMini(p.id, { "UpdateMiniGame", p.id, "yinshi", action })
        lu.assertIs(req.room.current_request, req)
        lu.assertNil(req.data[flow.other.id].component.model.prop.extraData.yinshi.opening)
        return req.data[p.id].component.model.prop.extraData.yinshi
      end
      local first = update("ys003")
      lu.assertTrue(first.removed[Hermit.ys003])
      lu.assertTrue(table.contains(first.actions, "ys004"))
      lu.assertEquals(first.opening.hand, flow.hands[1])
      lu.assertEquals(update("ys003").opening.hand, flow.hands[1])
      lu.assertTrue(update("ys004").removed[Hermit.ys004])
      local running = update("qianshi")
      lu.assertEquals(running.actions, { "stop", "qianshi" })
      lu.assertEquals(update("luck").opening.hand, flow.hands[2])
      local done = update("qianshi")
      lu.assertEquals(done.opening.actions, { "keep", "luck" })
      lu.assertTrue(update("keep").opening.fixed)
      -- 重发选将请求时，读取的是本人最后手牌和已经确定的重摸状态。
      local data = cbor.decode(cbor.encode(req.data[p.id]))
      lu.assertEquals(data.component.model.prop.extraData.yinshi.opening.hand, flow.hands[3])
      lu.assertTrue(data.component.model.prop.extraData.yinshi.opening.fixed)
    end,
  }
  lu.assertEquals(h.shown, { h.hands[1], h.hands[2] })
  lu.assertEquals(h.prompts, {})
end

function Testqiao_yinshi_opening:testTwoVsTwoEarlyAndRegularHandSize()
  local h = run {
    mode = "qiao_locked_2v2", seat = 4, basics = { 1, 2 },
    select = function(room, p, flow)
      lu.assertTrue(Opening.act(room, p, "ys004"))
      lu.assertTrue(Opening.act(room, p, "ys003"))
      lu.assertEquals({ #Opening.view(room, p).hand, Opening.view(room, p).luck }, { 5, 0 })
      lu.assertTrue(Opening.act(room, p, "qianshi"))
      lu.assertEquals(#Opening.view(room, p).hand, 5)
    end,
  }
  lu.assertEquals(h.player.room.players[1]:getHandcardNum(), 3)
  lu.assertEquals(h.shown, { h.hands[1] })
end

return { name = "qiao_yinshi_opening" }
