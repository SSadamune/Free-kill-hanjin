local T = __dofile("../../../tests/support/miaoxian.lua")
Testziqiao_miaoxian_scry = T.suite()

local Scry = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.scry"
local Dialog = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.card_selection_dialog"
local factions = { "wei", "wei", "shu", "wu", "jin", "qun", "han", "han" }
local function privateChoice(room, who, name, fn, run)
  T.with(room, name, {
    askToArrangeCards = function(_, p, params)
      lu.assertEquals(p.id, who.id)
      lu.assertStrContains(Fk:translate(params.prompt), "牌堆顶在左")
      local cards = params.card_map[1]
      return { { cards[1] }, { table.unpack(cards, 2) } }
    end,
    askToPoxi = function(_, p, params)
      lu.assertEquals(p.id, who.id)
      local prop = Dialog.properties("AskForPoxi", {
        type = params.poxi_type, data = params.data, extra_data = params.extra_data, cancelable = params.cancelable,
      })
      local prompt = Fk.poxi_methods[prop.poxiType].prompt(prop.groups, prop.extra)
      lu.assertStrContains(Fk:translate(prompt), "牌堆底在右")
      return fn(prop)
    end,
  }, run)
end

function Testziqiao_miaoxian_scry:testTuiyanOnlyOwnerCanPrelight()
  T.run(function(room, p, friend)
    local name = "ziqiao__skill_wei059_1"
    T.install(p, "wei059")
    p:hideGeneral(false)
    p:prelightSkill(name, true)
    T.give(friend)
    lu.assertTrue(p:hasSkill(name))
    lu.assertFalse(p:hasShownSkill(name))
    local gifts, own = 0, 0
    T.with(room, name, {
      askToCards = function() gifts = gifts + 1 return {} end,
      askToSkillInvoke = function(_, who)
        lu.assertIs(who, p)
        own = own + 1
        return false
      end,
    }, function()
      room.current, friend.phase = friend, Player.Start
      room.logic:trigger(fk.EventPhaseStart, friend, { phase = Player.Start })
      lu.assertEquals({ gifts, own, p.general }, { 0, 0, "anjiang" })
      room.current, p.phase = p, Player.Start
      room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start })
      lu.assertEquals({ gifts, own }, { 0, 1 })
      p:revealGeneral(false)
      room.current = friend
      room.logic:trigger(fk.EventPhaseStart, friend, { phase = Player.Start })
      lu.assertEquals({ gifts, own }, { 1, 1 })
    end)
  end, { "wei", "wei", "shu", "shu", "wu", "qun", "han", "jin" })
end

function Testziqiao_miaoxian_scry:testTuiyanGiftExchangeAndClientFilter()
  T.run(function(room, p, friend)
    T.install(p, "wei059")
    T.clear(p)
    friend.phase = Player.Start
    local gift = T.give(friend, "ziqiao__jink", Card.Heart)
    local ids = room:getNCards(2)
    local name = "ziqiao__skill_wei059_1"
    privateChoice(room, p, name, function(prop)
      lu.assertEquals({ prop.minimum, prop.maximum, prop.cancelable }, { 2, 2, true })
      local filter = Fk.poxi_methods[prop.poxiType]
      lu.assertEquals(prop.groups[3][2], { gift.id })
      lu.assertFalse(filter.card_filter(ids[2], { ids[1] }, prop.groups))
      lu.assertTrue(filter.card_filter(ids[2], { gift.id }, prop.groups))
      lu.assertTrue(filter.feasible({ gift.id, ids[2] }, prop.groups))
      return { gift.id, ids[2] }
    end, function()
      T.with(room, name, {
        askToCards = function(_, who)
          lu.assertEquals(who.id, friend.id)
          return { gift.id }
        end,
      }, function() room.logic:trigger(fk.EventPhaseStart, friend, { phase = Player.Start }) end)
    end)
    lu.assertEquals(p:getCardIds("h"), { ids[2] })
    lu.assertEquals({ room.draw_pile[1], room.draw_pile[#room.draw_pile] }, { ids[1], gift.id })
  end, factions)
end

function Testziqiao_miaoxian_scry:testMingjieAnyScryAndDuplicate()
  T.run(function(room, p)
    T.install(p, "wei059")
    T.clear(p)
    local black, another = T.give(p), T.give(p)
    local bolt = T.give(p, "ziqiao__lightning", Card.Spade, 1)
    local pick, asks = black, 0
    T.with(room, "ziqiao__skill_wei059_2", {
      askToCards = function(_, _, params)
        asks = asks + 1
        if asks == 2 then lu.assertFalse(Exppattern:Parse(params.pattern):match(another)) end
        return { pick.id }
      end,
    }, function()
      lu.assertEquals(#Scry.cards(room, p, 2), 5)
      lu.assertTrue(p:hasDelayedTrick("ziqiao__supply_shortage"))
      pick = bolt
      lu.assertEquals(#Scry.cards(room, p, 4), 7)
      lu.assertTrue(p:hasDelayedTrick("ziqiao__lightning"))
      lu.assertEquals(#Scry.cards(room, p, 3), 3)
      lu.assertEquals(asks, 2)
    end)
  end, factions)
end

function Testziqiao_miaoxian_scry:testQirangEquipmentKeepsSlotAndOriginalProperties()
  T.run(function(room, a, b, p)
    T.install(p, "shu061")
    T.clear(p)
    room.current, a.phase = a, Player.Play
    local weapon = T.give(p, "ziqiao__crossbow", Card.Spade, 12)
    room:moveCardIntoEquip(p, weapon.id, "test", true)
    local ids = room:getNCards(3)
    local name = "ziqiao__skill_shu061_1"
    privateChoice(room, p, name, function(prop)
      lu.assertFalse(prop.cancelable)
      lu.assertEquals(prop.groups[2][2], { ids[2], ids[3] })
      lu.assertEquals(p:getMark("ziqiao_qirang-turn").label, "黑Q装备")
      return { ids[3] }
    end, function()
      T.with(room, name, {
        askToCards = function() return { weapon.id } end,
      }, function() room.logic:trigger(fk.EventPhaseStart, a, { phase = Player.Play }) end)
    end)
    lu.assertEquals(p:getCardIds("h"), { ids[3] })
    lu.assertEquals({ room.draw_pile[1], room.draw_pile[#room.draw_pile-1], room.draw_pile[#room.draw_pile] },
      { ids[1], ids[2], weapon.id })
    local compare = T.top(room, { { "ziqiao__crossbow", Card.Club, 2 } })
    room.logic:trigger(fk.TurnEnd, a, {})
    lu.assertEquals(p:getHandcardNum(), 3)
    lu.assertEquals(room:getCardArea(compare[1]), Card.DiscardPile)
    lu.assertEquals(p:getMark("ziqiao_qirang-turn"), 0)
  end, factions)
end

function Testziqiao_miaoxian_scry:testYuhuaNeedsLossAndCancelsOnlySelf()
  T.run(function(room, a, other, p)
    T.install(p, "shu061")
    T.clear(p)
    T.clear(other)
    room.current, a.phase = a, Player.Play
    local card = T.give(p)
    room:clearHistory(Player.HistoryTurn)
    local asks = 0
    local function volley()
      room:useVirtualCard("ziqiao__archery_attack", nil, a, { p, other }, "test", true)
    end
    T.with(room, "ziqiao__skill_shu061_2", {
      askToSkillInvoke = function() asks = asks + 1 return true end,
    }, function()
      p:showCards(card.id)
      volley()
      lu.assertEquals(asks, 0)
      local hp, hp2 = p.hp, other.hp
      room:throwCard(card, "test", p)
      T.top(room, { { "ziqiao__jink", Card.Club, 5 } })
      volley()
      lu.assertEquals({ asks, p.hp, other.hp }, { 1, hp, hp2-1 })
    end)
  end, factions)
end

function Testziqiao_miaoxian_scry:testForesightInvokesMingjieBeforeArrangingAndDrawing()
  T.run(function(room, p)
    T.install(p, "wei059")
    T.clear(p)
    room.current, p.phase = p, Player.Play
    local red = T.give(p, "ziqiao__jink", Card.Heart, 4)
    local ids, asks = room:getNCards(5), 0
    T.with(room, "ziqiao__skill_wei059_2", {
      askToCards = function() return { red.id } end,
    }, function()
      T.with(room, "ziqiao__foresight_skill", {
        askToArrangeCards = function(_, who, params)
          asks = asks + 1
          lu.assertTrue(who:hasDelayedTrick("ziqiao__indulgence"))
          lu.assertEquals(params.card_map[1], ids)
          lu.assertStrContains(Fk:translate(params.prompt), "牌堆顶在左，牌堆底在右")
          return { { ids[4], ids[2], ids[1] }, { ids[5], ids[3] } }
        end,
      }, function() room:useVirtualCard("ziqiao__foresight", nil, p, { p }, "test", true) end)
    end)
    lu.assertEquals(asks, 1)
    lu.assertEquals(p:getCardIds("h"), { ids[4], ids[2] })
    lu.assertEquals({ room.draw_pile[1], room.draw_pile[#room.draw_pile-1], room.draw_pile[#room.draw_pile] },
      { ids[1], ids[5], ids[3] })
  end, factions)
end

function Testziqiao_miaoxian_scry:testTuiyanMingjieReordersThenReplacesMiddleTopCard()
  T.run(function(room, p)
    T.install(p, "wei059")
    T.clear(p)
    room.current, p.phase = p, Player.Start
    local black, gift = T.give(p), T.give(p, "ziqiao__jink", Card.Heart)
    local ids = room:getNCards(5)
    T.with(room, "ziqiao__skill_wei059_2", {
      askToCards = function() return { black.id } end,
    }, function()
      T.with(room, "ziqiao__skill_wei059_1", {
        askToSkillInvoke = Util.TrueFunc,
        askToArrangeCards = function(_, _, params)
          lu.assertEquals(params.card_map[1], ids)
          return { { ids[4], ids[2], ids[1] }, { ids[5], ids[3] } }
        end,
        askToPoxi = function(_, _, params)
          lu.assertEquals(params.data[1][2], { ids[4], ids[2], ids[1] })
          lu.assertEquals(params.data[2][2], { ids[5], ids[3] })
          lu.assertEquals(params.data[3][2], { gift.id })
          return { ids[2], gift.id }
        end,
      }, function() room.logic:trigger(fk.EventPhaseStart, p, { phase = Player.Start }) end)
    end)
    lu.assertEquals(p:getCardIds("h"), { ids[2] })
    lu.assertEquals(room:getNCards(3), { ids[4], gift.id, ids[1] })
    lu.assertEquals({ room.draw_pile[#room.draw_pile-1], room.draw_pile[#room.draw_pile] }, { ids[5], ids[3] })
  end, factions)
end

return { name = "ziqiao_miaoxian_scry" }
