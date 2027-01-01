local T = __dofile("../../../tests/support/miaoxian.lua")
Testziqiao_miaoxian_zhouqun = T.suite()

local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
local run, ask = "ziqiao__skill_shu056_1", "ziqiao__skill_shu056_2"
local pile, general = "$ziqiao_qian", "ziqiao_heg__shu056"

local function checkPanel(room, p, shown, shownId)
  local Client = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.client"
  __dofile("../../../tests/support/client_room.lua").run(room, function(players)
    local client = Client:new(ClientInstance.client)
    client.players = players
    local original = Self
    Self = players[p.seat]
    local ok, err = pcall(function()
      local cards = client:qianCardsForDisplay(p.id)
      lu.assertEquals(#cards, #p:getPile(pile))
      for i, id in ipairs(p:getPile(pile)) do
        lu.assertEquals(cards[i], {
          id = id, shown = shown and Fk:getCardById(id, true).trueName == "slash",
          shownThisTurn = id == shownId,
        })
      end
      if shown then
        local refreshed
        function client:notifyUI(cmd, data)
          if cmd == "ZiqiaoSeatStatusChanged" then refreshed = data[1] end
        end
        client:handleSetPlayerMark { p.id, "ziqiao_qiuqian-round", 0 }
        lu.assertEquals(refreshed, p.id)
        lu.assertFalse(client:qianCardsForDisplay(p.id)[1].shown)
      end
      client.observing = true
      lu.assertEquals(client:qianCardsForDisplay(p.id), {})
      client.observing = false
      Self = players[2]
      lu.assertEquals(client:qianCardsForDisplay(p.id), {})
    end)
    Self = original
    if not ok then error(err, 0) end
  end)
end

local function reveal(room, p)
  room.logic:trigger(fk.GeneralShown, p, { m = general })
  room.logic:trigger(fk.GeneralRevealed, p, { m = general })
end

local function drawLot(room, p, id, target, expected)
  local original = room.tableRandomPick
  function room:tableRandomPick(items, n)
    if table.contains(items, id) and n == 1 then return { id } end
    return original(self, items, n)
  end
  local asks = 0
  T.with(room, "virtual_viewas", {
    askToUseActiveSkill = function(_, _, params)
      asks = asks + 1
      lu.assertFalse(params.extra_data.bypass_times)
      lu.assertEquals(params.extra_data.choices, { Fk:getCardById(id).name })
      return true, { targets = { target }, cards = {} }
    end,
  }, function()
    room:handleUseCardReply(p, { card = { skill = ask, subcards = {} }, targets = {} })
  end)
  room.tableRandomPick = original
  lu.assertEquals(asks, expected)
end

function Testziqiao_miaoxian_zhouqun:testOnlyFirstRevealAndDamageOnce()
  T.run(function(room, p, a)
    T.install(p, "shu056")
    local asked = {}
    T.with(room, run, {
      askToChooseCardsAndChoice = function(_, who, params)
        lu.assertEquals(who.id, p.id)
        table.insert(asked, { #params.cards, params.min_num })
        return table.slice(params.cards, 1, params.min_num + 1), "OK"
      end,
    }, function()
      reveal(room, p)
      reveal(room, p)
      lu.assertEquals(#p:getPile(pile), 5)
      for _, id in ipairs(p:getPile(pile)) do
        lu.assertEquals(Markers.sourceOf(room, id).general, general)
      end
      room:damage { from = a, to = p, damage = 2 }
      room:damage { from = p, to = a, damage = 1 }
      lu.assertEquals(asked, { { 8, 3 }, { 6, 1 }, { 6, 1 } })
      lu.assertEquals(#p:getPile(pile), 5)
    end)
  end, { "shu", "wei", "shu", "wei", "jin", "wu", "qun", "han" })
end

function Testziqiao_miaoxian_zhouqun:testSameSlashNameSeparateDisplayAndNormalUseLimit()
  T.run(function(room, p, a)
    T.install(p, "shu056")
    T.clear(a)
    room.current, p.phase = p, Player.Play
    local fire = T.give(p, "ziqiao__fire__slash", Card.Heart)
    local thunder = T.give(p, "ziqiao__thunder__slash", Card.Spade)
    local jink = T.give(p, "ziqiao__jink", Card.Diamond)
    p:addToPile(pile, { fire.id, thunder.id, jink.id }, false, run)
    local hp = a.hp
    drawLot(room, p, fire.id, a, 1)
    lu.assertEquals({ #p:getPile(pile), fire:getMark("@@ziqiao_qiuqian-turn"), thunder:getMark("@@ziqiao_qiuqian-turn") },
      { 4, 1, 0 }) -- 火杀造成伤害，再依运转补一张。
    lu.assertTrue(table.contains(p:getPile(pile), fire.id))
    checkPanel(room, p, true, fire.id)
    lu.assertEquals({ a.hp, p:usedCardTimes("slash", Player.HistoryPhase) }, { hp - 1, 1 })
    room:clearHistory(Player.HistoryTurn)
    lu.assertEquals(fire:getMark("@@ziqiao_qiuqian-turn"), 0)
    checkPanel(room, p, true)
    drawLot(room, p, thunder.id, a, 0)
    lu.assertFalse(p:hasSkill(ask))
    -- 失效后再收到这个出牌请求，也不能继续展示或登记牌名。
    drawLot(room, p, jink.id, a, 0)
    lu.assertEquals(jink:getMark("@@ziqiao_qiuqian-turn"), 0)
    room:clearHistory(Player.HistoryTurn)
    room:clearHistory(Player.HistoryRound)
    checkPanel(room, p, false)
    drawLot(room, p, jink.id, a, 0)
    lu.assertTrue(p:hasSkill(ask))
    drawLot(room, p, fire.id, a, 0)
    lu.assertTrue(p:hasSkill(ask))
    drawLot(room, p, jink.id, a, 0)
    lu.assertFalse(p:hasSkill(ask))
  end, { "shu", "wei", "shu", "wei", "jin", "wu", "qun", "han" })
end

return { name = "ziqiao_miaoxian_zhouqun" }
