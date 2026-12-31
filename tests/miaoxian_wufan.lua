local T = __dofile("../../../tests/support/miaoxian.lua")
Testziqiao_miaoxian_wufan = T.suite()

local name = "ziqiao__skill_wu100_1"

function Testziqiao_miaoxian_wufan:testPrivateViewMaskedDeclarationAndFiveGuesses()
  T.run(function(room, p, actor, victim)
    T.install(p, "wu100")
    T.clear(p)
    T.clear(actor)
    T.clear(victim)
    victim.maxHp, victim.hp = 15, 15
    room.current, actor.phase = actor, Player.Play
    local duels = {}
    for i = 1, 6 do table.insert(duels, T.give(actor, "ziqiao__duel", Card.Spade, 3)) end
    local material = T.give(actor)
    local peek, guesses, rewards, actual = 0, 0, 0, nil
    local original = room.sendLog
    local messages = {}
    function room:sendLog(msg)
      if actual then table.insert(messages, msg) end
      return original(self, msg)
    end
    T.with(room, name, {
      askToSkillInvoke = Util.TrueFunc,
      viewCards = function(_, who, params)
        peek = peek + 1
        lu.assertEquals(who.id, p.id)
        lu.assertEquals(params.cards, actor:getCardIds("h"))
      end,
      askToCustomDialog = function(_, who, params)
        guesses = guesses + 1
        local prop = params.component.prop
        lu.assertEquals(who.id, p.id)
        lu.assertEquals(prop.attempt, guesses)
        lu.assertEquals(prop.pending, { from = actor.seat, targets = { victim.seat } })
        lu.assertEquals(room:getBanner("ziqiao_yingyan_pending"), prop.pending)
        lu.assertEquals(room:getCardArea(actual.id), Card.PlayerHand)
        lu.assertNotNil(table.find(prop.names, function(row) return row.name == "duel" end))
        for _, msg in ipairs(messages) do
          lu.assertFalse(table.contains(msg.card or {}, actual.id))
          lu.assertNotEquals(msg.arg, "ziqiao__duel")
        end
        return { name = guesses == 1 and "duel" or "slash" }
      end,
      askToChoosePlayers = function(_, who, params)
        rewards = rewards + 1
        lu.assertNil(room:getBanner("ziqiao_yingyan_pending"))
        lu.assertEquals(room:getCardArea(actual.id), Card.Processing)
        lu.assertEquals(#params.targets, 2)
        return { who }
      end,
    }, function()
      room.logic:trigger(fk.EventPhaseStart, actor, { phase = Player.Play })
      room:useVirtualCard("ziqiao__duel", { material.id }, actor, { victim }, "test", true)
      lu.assertEquals(guesses, 0)
      for i = 1, 6 do
        messages, actual = {}, duels[i]
        T.play(room, actor, actual, { victim })
        lu.assertEquals(room:getCardArea(actual.id), Card.DiscardPile)
      end
    end)
    room.sendLog = original
    lu.assertEquals({ peek, guesses, rewards, p:getHandcardNum() }, { 1, 5, 1, 1 })
    lu.assertEquals(victim.hp, 8)
  end, { "wu", "wei", "shu", "qun", "han", "jin", "wu", "jin" })
end

function Testziqiao_miaoxian_wufan:testYingyanSlashFamilyResponsesAndRoundReset()
  T.run(function(room, p, actor, victim)
    T.install(p, "wu100")
    T.clear(actor)
    T.clear(victim)
    room.current, actor.phase = actor, Player.Play
    local fire = T.give(actor, "ziqiao__fire__slash", Card.Heart, 4)
    local jink = T.give(actor, "ziqiao__jink", Card.Diamond, 7)
    local peeks, guesses, rewards = 0, 0, 0
    T.with(room, name, {
      askToSkillInvoke = Util.TrueFunc,
      viewCards = function() peeks = peeks + 1 end,
      askToCustomDialog = function(_, who, params)
        guesses = guesses + 1
        local names = params.component.prop.names
        local slashes = table.filter(names, function(item) return item.name == "slash" end)
        lu.assertEquals(#slashes, 1)
        lu.assertEquals(slashes[1].category, "basic")
        return { name = "slash" }
      end,
      askToChoosePlayers = function(_, who, params)
        rewards = rewards + 1
        lu.assertTrue(table.contains(params.targets, actor))
        return { actor }
      end,
    }, function()
      local function start()
        room.logic:trigger(fk.EventPhaseStart, actor, { phase = Player.Play })
      end
      start()
      room:responseCard({ from = actor, card = jink })
      lu.assertEquals(guesses, 0)
      T.play(room, actor, fire, { victim })
      lu.assertEquals({ guesses, rewards, actor:getHandcardNum() }, { 1, 1, 1 })
      room:clearHistory(Player.HistoryTurn)
      start()
      lu.assertEquals(peeks, 1)
      room:clearHistory(Player.HistoryRound)
      start()
      lu.assertEquals(peeks, 2)
    end)
  end, { "wu", "wei", "shu", "qun", "han", "jin", "wu", "jin" })
end

function Testziqiao_miaoxian_wufan:testClientBackResumesAndClearsWithBanner()
  local Client = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
  local notices = {}
  local client = Client:new({
    notifyUI = function(_, command, data)
      if command == "ZiqiaoNewGame" or command == "ZiqiaoYingyan" then
        table.insert(notices, { command, data })
      end
    end,
  })
  local declaration = { from = 2, targets = { 1, 3, 7 } }
  client:handleSetBanner({ "ziqiao_yingyan_pending", declaration })
  lu.assertEquals(notices[#notices], { "ZiqiaoYingyan", { declaration } })
  notices = {}
  client:sendDataToUI({})
  lu.assertEquals(notices, { { "ZiqiaoNewGame", {} }, { "ZiqiaoYingyan", { declaration } } })
  client:handleSetBanner({ "ziqiao_yingyan_pending", 0 })
  lu.assertEquals(notices[#notices], { "ZiqiaoYingyan", { 0 } })
  notices = {}
  client:sendDataToUI({})
  lu.assertEquals(notices, { { "ZiqiaoNewGame", {} } })
end

return { name = "ziqiao_miaoxian_wufan" }
