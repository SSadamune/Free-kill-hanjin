local support = __dofile("../../../tests/support/hegemony.lua")
local clientRoom = __dofile("../../../tests/support/client_room.lua")
local Debug = require "packages.qiao.pkg.qiao_mode.rules.debug_mode"
local Change = require "packages.qiao.pkg.qiao_mode.rules.general_change"
local Commander = require "packages.qiao.pkg.qiao_mode.rules.commander_retinue"
local Ci = require "packages.qiao.pkg.qiao_generals.util.jin_ci"
local SP = require "packages.qiao.pkg.qiao_sp.common"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"
local LORD = "qiao_heg__em_shu001"

Testqiao_debug_mode = { tearDown = support.clearRoom }

local function run(fn, off)
  local backend = FkTest.createFakeRoom({ 1, 2, 3, 4, 5, 6, 7, 8 })
  backend:getPlayers():at(7):setState(fk.Player_Robot)
  local room = support.createRoom {
    mode = Modes.collection, backend = backend, realSelection = true,
    blankKingdoms = { "wei", "wei", "shu", "shu", "wu", "wu", "jin", "jin" },
    settings = { enableFreeAssign = true, qiao_debug_mode = not off, qiao_faction_ban_enabled = false },
  }
  FkTest.runInRoom(function()
    local p = room:getPlayerById(1)
    room.current, p.phase = p, Player.Play
    local function play(id, value, target)
      room:handleUseCardReply(p, {
        card = { skill = Debug.name, subcards = {} },
        targets = target and { target.id } or {}, interaction_data = { action = "qiao_debug_" .. id, value = value },
      })
    end
    fn(room, p, room:getPlayerById(2), play)
  end)
end

function Testqiao_debug_mode:testOldPreferenceDoesNotAuthorize()
  run(function(room, p, other, play)
    lu.assertFalse(room:getSettings("enableFreeAssign"))
    lu.assertFalse(p:hasSkill(Debug.name))
    function room:askToCustomDialog() error("关闭时不应请求隐藏信息") end
    play("cards")
    play("draw", 2)
    lu.assertEquals(#p:getCardIds("h"), 4)
    lu.assertFalse(Change.changeTo(room, p, false, LORD, { debug_change = true }))
    lu.assertEquals(p:usedSkillTimes(Debug.name), 0)
  end, true)
end

function Testqiao_debug_mode:testClientInteractionsAndSeats()
  run(function(room, p, other, play)
    lu.assertTrue(room:getSettings("enableFreeAssign"))
    for _, who in ipairs(room.players) do
      lu.assertEquals(who:hasSkill(Debug.name), who.id ~= 8)
    end
    clientRoom.run(room, function(players)
      local client = Fk:getBoardGame(Modes.collection).client_klass:new(ClientInstance.client)
      local me = players[p.seat]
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
        lu.assertEquals(item.name, "qiao_debug_" .. id)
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

function Testqiao_debug_mode:testDamageRecoveryAndDeck()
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

function Testqiao_debug_mode:testMarkRegistrationAndChanges()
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
    local wing = table.find(table.map(Fk.packages.qiao_generals.generals, function(g) return g.name end),
      function(name) return Commander.isRetinue(name) end)
    lu.assertNotNil(wing)
    local action, choice = "qiao_debug_main", LORD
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
    lu.assertFalse(Change.changeTo(room, p, false, "qiao_heg__wei001"))
    choice = "qiao_heg__wei001"
    play("change")
    lu.assertEquals(p.general, choice)
    choice, action = wing, "qiao_debug_deputy"
    play("change")
    lu.assertEquals(p.deputyGeneral, wing)
    play("hide", "qiao_debug_hide_deputy")
    play("hide", "qiao_debug_hide_main")
    lu.assertEquals(p.deputyGeneral, "anjiang")
    lu.assertEquals(p.general, "anjiang")
    lu.assertEquals(p:getMark("__heg_deputy"), wing)
    lu.assertTrue(p:hasSkill(Debug.name))
  end)
end

function Testqiao_debug_mode:testRefreshRestartsPrivateRequestWithoutCommitting()
  run(function(room, p, other, play)
    local id = table.find(room.draw_pile, function(cid)
      return Fk:getCardById(cid).package == Fk.packages.qiao_cards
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
      { refresh = true, query = "刘", general = LORD, action = "qiao_debug_main", offset = 70 },
      { general = LORD, action = "qiao_debug_main" },
    })
    play("change")
    lu.assertEquals(#requests, 5)
    lu.assertEquals(p.general, LORD)
    lu.assertEquals(p:usedSkillTimes(Debug.name), 2)
  end)
end

function Testqiao_debug_mode:testPrivateCatalogAndCrossAreaMoves()
  run(function(room, p, other, play)
    local cards = require "packages.qiao.pkg.qiao_mode.rules.cards"
    local ids = table.filter(room.draw_pile, function(id) return Fk:getCardById(id).package == Fk.packages.qiao_cards end)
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
        lu.assertIs(card.package, Fk.packages.qiao_cards)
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

return { name = "qiao_debug_mode" }
