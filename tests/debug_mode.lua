local support = __dofile("../../../tests/support/hegemony.lua")
local clientRoom = __dofile("../../../tests/support/client_room.lua")
local Debug = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.debug_mode"
local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local Ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local LORD = "ziqiao_heg__em_shu001"

Testziqiao_debug_mode = { tearDown = support.clearRoom }

local function run(fn, off)
  local backend = FkTest.createFakeRoom({ 1, 2, 3, 4, 5, 6, 7, 8 })
  backend:getPlayers():at(7):setState(fk.Player_Robot)
  local room = support.createRoom {
    mode = Modes.collection, backend = backend, realSelection = true,
    blankKingdoms = { "wei", "wei", "shu", "shu", "wu", "wu", "jin", "jin" },
    settings = { enableFreeAssign = true, ziqiao_debug_mode = not off, ziqiao_faction_ban_enabled = false },
  }
  FkTest.runInRoom(function()
    local p = room:getPlayerById(1)
    room.current, p.phase = p, Player.Play
    local function play(id, value, target)
      room:handleUseCardReply(p, {
        card = { skill = Debug.name, subcards = {} },
        targets = target and { target.id } or {}, interaction_data = { action = "ziqiao_debug_" .. id, value = value },
      })
    end
    fn(room, p, room:getPlayerById(2), play)
  end)
end

function Testziqiao_debug_mode:testOldPreferenceDoesNotAuthorize()
  run(function(room, p, other, play)
    lu.assertFalse(room:getSettings("enableFreeAssign"))
    lu.assertFalse(p:hasSkill(Debug.name))
    lu.assertEquals(Debug.buttons(p), {})
    function room:askToCustomDialog() error("关闭时不应请求隐藏信息") end
    play("cards")
    play("draw", 2)
    lu.assertEquals(#p:getCardIds("h"), 4)
    lu.assertFalse(Change.changeTo(room, p, false, LORD, { debug_change = true }))
    lu.assertEquals(p:usedSkillTimes(Debug.name), 0)
  end, true)
end

function Testziqiao_debug_mode:testClientInteractionsAndSeats()
  run(function(room, p, other, play)
    lu.assertTrue(room:getSettings("enableFreeAssign"))
    for _, who in ipairs(room.players) do
      lu.assertTrue(who:hasSkill(Debug.name))
    end
    clientRoom.run(room, function(players)
      local client = Fk:getBoardGame(Modes.collection).client_klass:new(ClientInstance.client)
      local me = players[p.seat]
      local saved = Self
      Self = me
      local controls = client:promptControls()
      Self = saved
      lu.assertEquals(controls.seat, p.id)
      lu.assertEquals(#controls.debug, 4)
      lu.assertTrue(controls.debug[1].muted)
      for index, id in ipairs({ "damage", "recover", "scry", "draw", "cards", "mark", "change", "hide" }) do
        local handler = client.request_handlers.PlayCard:new(me)
        handler:setup()
        lu.assertTrue(handler:skillButtonValidity(Debug.name))
        handler:selectSkill(Debug.name, { selected = true })
        lu.assertFalse(handler:feasible())
        local spec = handler.scene:getAllItems("Interaction")["1"].spec
        lu.assertStrContains(spec.qml.url, "DebugMenu.qml")
        local items = spec.qml.prop.actions
        lu.assertEquals(#items, 8)
        local item = items[index]
        lu.assertEquals(item.name, "ziqiao_debug_" .. id)
        lu.assertTrue(item.enabled)
        lu.assertNil(handler.scene:getAllItems("SkillButton")[item.name])
        local choice = { action = item.name }
        if item.maximum then
          choice.value = item.damage and { nature = 1, amount = 1 } or 1
          handler:update("Interaction", "1", "update", choice)
        end
        if id == "damage" or id == "recover" then
          lu.assertTrue(handler:targetValidity(p.id))
          lu.assertTrue(handler:targetValidity(other.id))
          handler:update("Photo", other.id, "click", { selected = true })
          choice = { action = item.name, value = id == "damage" and { nature = 4, amount = 2 } or 2 }
        elseif id == "mark" or id == "hide" then
          lu.assertEquals(#item.options, id == "mark" and 6 or 2)
          choice.value = item.options[1]
        elseif id == "scry" or id == "draw" then
          lu.assertEquals(item.maximum, #room.draw_pile + #room.discard_pile)
        end
        handler:update("Interaction", "1", "finish", choice)
        lu.assertTrue(handler:feasible(), id)
        local reply
        local notify = ClientInstance.notifyUI
        ClientInstance.notifyUI = function(_, command, payload)
          if command == "ReplyToServer" then reply = payload end
        end
        local ok, err = pcall(handler.doOKButton, handler)
        ClientInstance.notifyUI = notify
        if not ok then error(err) end
        lu.assertEquals(reply.card.skill, Debug.name)
        lu.assertEquals(reply.interaction_data, choice)
        lu.assertEquals(reply.targets, (index <= 2) and { other.id } or {})
      end
    end)
    play("unknown")
    play("draw", 2, other)
    play("mark", "@!!unknown")
    lu.assertEquals(p:usedSkillTimes(Debug.name), 0)
    p.phase = Player.Finish
    play("draw", 2)
    p.phase = Player.Play
    p.serverplayer:setState(fk.Player_Robot)
    play("draw", 2)
    lu.assertEquals(#p:getCardIds("h"), 4)
  end)
end

function Testziqiao_debug_mode:testDamageRecoveryAndDeck()
  run(function(room, p, other, play)
    play("damage", { nature = 5, amount = 1 }, other)
    play("damage", { nature = 1, amount = -1 }, other)
    lu.assertEquals(p:usedSkillTimes(Debug.name), 0)
    for i = 1, 4 do
      local hp = other.hp
      play("damage", { nature = i, amount = 2 }, other)
      lu.assertEquals(other.hp, hp - 2)
      play("recover", 2, other)
      lu.assertEquals(other.hp, hp)
    end
    local top = room:getNCards(3)
    local count = 0
    function room:askToGuanxing(who, params)
      lu.assertIs(who, p)
      lu.assertEquals(params.cards, top)
      count = count + 1
    end
    play("scry", 3)
    lu.assertEquals(count, 1)
    play("draw", 0.5)
    play("draw", 99999)
    play("draw", 3)
    lu.assertEquals(#p:getCardIds("h"), 7)
  end)
end

function Testziqiao_debug_mode:testMarkRegistrationAndChanges()
  run(function(room, p, other, play)
    for _, kind in ipairs(SP.HEG_MARKS) do
      local key = SP.hegMarkKey(kind)
      local before = p:getMark(key)
      play("mark", key)
      lu.assertEquals(p:getMark(key), before + 1, key)
    end
    play("mark", Ci.MARK)
    lu.assertEquals(#Ci.cards(p), 1)
    lu.assertTrue(p:hasSkill(Ci.CONSUME))
    lu.assertFalse(table.contains(room.general_pile, Ci.cards(p)[1]))
    local wing = table.find(table.map(Fk.packages.ziqiao_generals.generals, function(g) return g.name end),
      function(name) return Commander.isRetinue(name) end)
    lu.assertNotNil(wing)
    local action, choice = "ziqiao_debug_main", LORD
    function room:askToCustomDialog(who, params)
      local props = params.component.prop
      lu.assertTrue(props.searchable)
      lu.assertTrue(table.contains(props.candidates, LORD))
      lu.assertTrue(table.contains(props.candidates, wing))
      lu.assertFalse(table.contains(props.candidates, "hs__caocao"))
      return { general = choice, action = action }
    end
    local original = p.general
    choice = "hs__caocao"
    play("change")
    lu.assertEquals(p.general, original)
    choice = LORD
    play("change")
    lu.assertEquals(p.general, LORD)
    lu.assertFalse(Change.changeTo(room, p, false, "ziqiao_heg__wei001"))
    choice = "ziqiao_heg__wei001"
    play("change")
    lu.assertEquals(p.general, choice)
    choice, action = wing, "ziqiao_debug_deputy"
    play("change")
    lu.assertEquals(p.deputyGeneral, wing)
    play("hide", "ziqiao_debug_hide_deputy")
    play("hide", "ziqiao_debug_hide_main")
    lu.assertEquals(p.deputyGeneral, "anjiang")
    lu.assertEquals(p.general, "anjiang")
    lu.assertEquals(p:getMark("__heg_deputy"), wing)
    lu.assertTrue(p:hasSkill(Debug.name))
  end)
end

function Testziqiao_debug_mode:testRefreshRestartsPrivateRequestWithoutCommitting()
  run(function(room, p, other, play)
    local id = table.find(room.draw_pile, function(cid)
      return Fk:getCardById(cid).package == Fk.packages.ziqiao_cards
    end)
    local before, requests = p.general, {}
    FkTest.setRoomBreakpoint(p, "CustomDialog", function(data)
      local req = room.current_request
      lu.assertNotIs(req, requests[#requests])
      table.insert(requests, req)
      lu.assertEquals(req.timeout, room.timeout)
      lu.assertEquals(#req.players, 1)
      lu.assertIs(req.players[1], p)
      lu.assertEquals(p.general, before)
      lu.assertEquals(room:getCardArea(id), Card.DrawPile)
      local state = data.component.prop.refreshState
      if #requests == 2 then
        lu.assertEquals(state, { query = "杀", ids = { id }, offset = 125 })
      elseif #requests == 3 then
        lu.assertEquals(state, { query = "桃", ids = { id }, offset = 0 })
      elseif #requests == 5 then
        lu.assertEquals(state, { query = "刘", general = LORD, offset = 70 })
      else
        lu.assertEquals(state, { query = "", offset = 0 })
      end
      return false
    end)
    FkTest.setNextReplies(p, {
      { refresh = true, ids = { id, id, 999999 }, query = "杀", offset = 125 },
      { refresh = true, ids = { id }, query = "桃", offset = 0 },
      "__cancel",
    })
    play("cards")
    lu.assertEquals(#requests, 3)
    lu.assertEquals(room:getCardArea(id), Card.DrawPile)
    FkTest.setNextReplies(p, {
      { refresh = true, query = "刘", general = LORD, action = "ziqiao_debug_main", offset = 70 },
      { general = LORD, action = "ziqiao_debug_main" },
    })
    play("change")
    lu.assertEquals(#requests, 5)
    lu.assertEquals(p.general, LORD)
    lu.assertEquals(p:usedSkillTimes(Debug.name), 2)
  end)
end

function Testziqiao_debug_mode:testPrivateCatalogAndCrossAreaMoves()
  run(function(room, p, other, play)
    local cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.cards"
    local ids = table.filter(room.draw_pile, function(id) return Fk:getCardById(id).package == Fk.packages.ziqiao_cards end)
    local field, hand, discard, top = table.unpack(ids, 1, 4)
    other:addToPile(SP.TIAN_PILE, { field }, false, "test")
    room:obtainCard(other, hand, false)
    room:moveCardTo(discard, Card.DiscardPile, nil, fk.ReasonJustMove)
    local reply, seen, trick = "__cancel"
    function room:askToCustomDialog(who, params)
      lu.assertIs(who, p)
      seen = {}
      local keywords = ""
      for _, item in ipairs(params.component.prop.cards) do
        local card = Fk:getCardById(item.id, true)
        lu.assertIs(card.package, Fk.packages.ziqiao_cards)
        lu.assertNil(seen[item.id])
        seen[item.id] = item.location
        if cards.tricks[card.name] then trick = item.id end
        keywords = keywords .. item.keywords
      end
      for _, word in ipairs({ "杀", "合纵", "残躯" }) do lu.assertStrContains(keywords, word) end
      return reply
    end
    play("cards")
    lu.assertEquals(seen[trick], "游戏外")
    lu.assertEquals(seen[discard], "弃牌堆")
    lu.assertStrContains(seen[field], "号位“田”")
    lu.assertStrContains(seen[hand], "号位手牌区")
    reply = { ids = { top, top } }
    play("cards")
    reply = { ids = { top, 999999 } }
    play("cards")
    lu.assertEquals(#p:getCardIds("h"), 4)
    reply = { ids = { top, discard, hand, field, trick } }
    play("cards")
    for _, id in ipairs(reply.ids) do
      lu.assertEquals(room:getCardArea(id), Card.PlayerHand)
      lu.assertIs(room:getCardOwner(id), p)
    end
    lu.assertEquals(#p:getCardIds("h"), 9)
    lu.assertEquals(#other:getPile(SP.TIAN_PILE), 0)
  end)
end

local Skip = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prompt_skip"
local function toggle(p, name, muted, target)
  local callbacks = p.room.client_callbacks or p.room.callbacks
  return callbacks[Skip.BUTTON_COMMAND](p.room, p.id, {
    tostring(p.id), Skip.BUTTON_COMMAND, name, tostring(muted), tostring((target or p).id),
  })
end

function Testziqiao_debug_mode:testTriggerButtonsAndDying()
  run(function(room, p, other)
    local buttons = Debug.buttons(p)
    lu.assertEquals(#buttons, 4)
    for _, button in ipairs(buttons) do
      lu.assertTrue(button.muted)
      lu.assertFalse(Debug.enabled(p, button.id))
      lu.assertFalse(toggle(other, button.id, false, p))
    end
    lu.assertTrue(toggle(p, Debug.fuhuo, false))
    lu.assertTrue(Debug.enabled(p, Debug.fuhuo))
    local wait = p._splayer.waitForReply
    local asked = false
    p._splayer.waitForReply = function()
      local req = room.current_request
      lu.assertEquals(req.command, "AskForSkillInvoke")
      local payload = req.data[p.id]
      lu.assertEquals(payload[1], Debug.fuhuo)
      local offer = Skip.matchInvoke(p, payload[1], payload[2])
      lu.assertEquals(offer.label, "不再询问")
      lu.assertTrue(offer.checkbox)
      asked = true
      return cbor.encode("1")
    end
    room:loseHp(p, p.hp + 1, "test")
    p._splayer.waitForReply = wait
    lu.assertTrue(asked)
    lu.assertFalse(p.dead)
    lu.assertEquals(p.hp, p.maxHp)
    -- 在真实等待中的复选框请求里关闭，后续询问直接返回；恢复不需要活跃请求。
    local skipped = false
    p._splayer.waitForReply = function()
      skipped = Skip.handlePushRequest(room, p.id, { tostring(p.id), Skip.COMMAND, Debug.fuhuo, "true", tostring(p.id) })
      return cbor.encode("")
    end
    lu.assertFalse(room:askToSkillInvoke(p, { skill_name = Debug.fuhuo }))
    p._splayer.waitForReply = wait
    lu.assertTrue(skipped)
    lu.assertFalse(Debug.enabled(p, Debug.fuhuo))
    lu.assertTrue(Debug.buttons(p)[2].muted)
    local states = {}
    Skip.appendStates(states, p, true)
    lu.assertEquals(states[1].options, { {id = Debug.fuhuo, label = "复活 · 不再询问"} })
    lu.assertTrue(Skip.handlePushRequest(room, p.id, { tostring(p.id), Skip.COMMAND, Debug.fuhuo, "false", tostring(p.id) }))
    lu.assertTrue(Debug.enabled(p, Debug.fuhuo))
  end)
end

function Testziqiao_debug_mode:testControlRobotAndReturn()
  run(function(room, p)
    local bot = room:getPlayerById(8)
    bot.phase = Player.Play
    lu.assertFalse(Debug.authorized(room, bot))
    lu.assertFalse(Fk.skills[Debug.name]:canUse(bot))
    bot.phase = Player.NotActive
    lu.assertTrue(toggle(p, Debug.jingkong, false))
    local acted = false
    local trigger = room.logic.trigger
    room.logic.trigger = function(self, event, target, data, refresh)
      local result = trigger(self, event, target, data, refresh)
      if target == bot and event == fk.EventPhaseStart and bot.phase == Player.Play and not refresh then
        lu.assertTrue(p:isControlling(bot))
        lu.assertTrue(Debug.authorized(room, bot))
        lu.assertTrue(toggle(p, Debug.fuhuo, false, bot))
        local before = bot:getHandcardNum()
        room:handleUseCardReply(bot, {
          card = { skill = Debug.name, subcards = {} }, targets = {},
          interaction_data = { action = "ziqiao_debug_draw", value = 1 },
        })
        lu.assertEquals(bot:getHandcardNum(), before + 1)
        acted = true
      end
      return result
    end
    p.phase = Player.NotActive
    FkTest.setNextReplies(p, { "1", "" })
    GameEvent.Turn:create(TurnData:new(bot, "game_rule", { Player.Play })):exec()
    room.logic.trigger = trigger
    lu.assertTrue(acted)
    lu.assertFalse(p:isControlling(bot))
    lu.assertFalse(Debug.enabled(bot, Debug.fuhuo))
    lu.assertFalse(toggle(p, Debug.fuhuo, false, bot))
  end)
end

function Testziqiao_debug_mode:testTopAndScryTen()
  run(function(room, p, other)
    room.current, p.phase, other.phase = other, Player.NotActive, Player.Judge
    local hand = p:getCardIds("h")
    local count = 0
    function room:askToGuanxing(who, params)
      lu.assertIs(who, p)
      lu.assertEquals(#params.cards, 10)
      if count == 0 then lu.assertEquals({params.cards[1], params.cards[2]}, {hand[1], hand[2]}) end
      count = count + 1
    end
    lu.assertTrue(toggle(p, Debug.kongding, false))
    FkTest.setNextReplies(p, { "1", FkTest.ReplyChooseCards({hand[1], hand[2]}), "1" })
    room.logic:trigger(fk.EventPhaseStart, other, { who = other, phase = Player.Judge })
    lu.assertEquals(count, 1)
    lu.assertEquals(p:getHandcardNum(), #hand - 2)
    -- 也可以不置牌，直接卜算。
    FkTest.setNextReplies(p, { "1", "", "1" })
    room.logic:trigger(fk.EventPhaseStart, other, { who = other, phase = Player.Judge })
    lu.assertEquals(count, 2)
    lu.assertEquals(p:getHandcardNum(), #hand - 2)
  end)
end

function Testziqiao_debug_mode:testPrintUseResponseAndNullification()
  run(function(room, p, other)
    lu.assertTrue(toggle(p, Debug.yinpai, false))
    local before = p:getHandcardNum()
    local function request(pattern)
      return room:askToUseCard(p, { skill_name = "test", pattern = pattern, cancelable = true })
    end
    local ask = room.askToSkillInvoke
    local asked = 0
    function room:askToSkillInvoke(who, params)
      if params.skill_name ~= Debug.yinpai then return ask(self, who, params) end
      asked = asked + 1
      return true
    end
    FkTest.setNextReplies(p, { "" })
    lu.assertNil(request("jink"))
    lu.assertEquals(asked, 0)
    room.current, p.phase = other, Player.NotActive
    local hp = p.hp
    room:useCard { from = other, tos = { p }, card = Fk:cloneCard("ziqiao__slash") }
    lu.assertEquals(asked, 1)
    lu.assertEquals(p.hp, hp)
    local jink = request("jink")
    lu.assertEquals(jink.card.name, "ziqiao__jink")
    lu.assertEquals(jink.tos, {})
    local trick = request("god_salvation")
    lu.assertEquals(trick.card.name, "ziqiao__god_salvation")
    lu.assertTrue(table.contains(trick.tos, p))
    FkTest.setNextReplies(p, { FkTest.ReplyUseSkill("virtual_viewas", { other }, {}) })
    local selected = request("duel")
    lu.assertEquals(selected.card.name, "ziqiao__duel")
    lu.assertEquals(selected.card.skillName, Debug.yinpai)
    lu.assertEquals(#selected.card.subcards, 0)
    lu.assertEquals(#selected.tos, 1)
    lu.assertIs(selected.tos[1], other)
    local duel = room:askToResponse(p, { skill_name = "test", pattern = "duel" })
    lu.assertEquals(duel.card.name, "ziqiao__duel")
    lu.assertNil(duel.tos)
    local effect = CardEffectData:new { from = other, to = p, card = Fk:cloneCard("ziqiao__duel") }
    local choose = room.askToChoice
    function room:askToChoice(who, params)
      if params.skill_name ~= Debug.yinpai then return choose(self, who, params) end
      lu.assertTrue(table.contains(params.choices, "ziqiao__nullification"))
      return "ziqiao__nullification"
    end
    local null = room:askToNullification({}, { pattern = "nullification", event_data = effect })
    lu.assertEquals(null.card.name, "ziqiao__nullification")
    lu.assertIs(null.responseToEvent, effect)
    effect.disresponsive = true
    lu.assertNil(room:askToNullification({}, { pattern = "nullification", event_data = effect }))
    FkTest.setNextReplies(p, { "" })
    lu.assertNil(request("indulgence"))
    lu.assertEquals(asked, 6)
    lu.assertEquals(p:getHandcardNum(), before)
  end)
end

return { name = "ziqiao_debug_mode" }
