local rooms = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_simayi"
local W = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.wild_lord"
local Battle = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local suite = {setup = rooms.initZiqiaoRoom, tearDown = rooms.clearRoom}
Testziqiao_robot_wild = suite

local function scenario(fn, main, deputy)
  local ok, err
  FkTest.runInRoom(function()
    ok, err = xpcall(function()
      local room = FkTest.room
      fixture.installBlankGenerals(room, {"wei","jin","shu","wu","han","qun","shu","wei"})
      local p = room.players[1]
      fixture.installDualGenerals(room, p, {main = main or W.general, deputy = deputy or "ziqiao_test__wei_2", kingdom = "wild"})
      room:setPlayerProperty(p, "role", "wild")
      for _, who in ipairs(room.players) do
        who:throwAllCards("h")
        who.ai.personalityAxes = nil
      end
      room.current, p.phase = p, Player.Play
      p.serverplayer:setState(fk.Player_Robot)
      fn(room, table.unpack(room.players))
    end, debug.traceback)
  end)
  assert(ok, err or "Robot scenario did not complete")
end

local function give(room, p, name)
  local id = room:printCard("ziqiao__" .. name, Card.Heart, 6).id
  room:obtainCard(p, id, true)
  return id
end

local function bottom(room, name)
  local id = room:printCard("ziqiao__" .. name, Card.Heart, 7).id
  room:moveCards {ids = {id}, toArea = Card.DrawPile, drawPilePosition = -1, moveReason = fk.ReasonPut}
  return id
end

local function play(room, p, skill)
  local reply = Request:new(p, "PlayCard"):getResult(p)
  lu.assertIsTable(reply)
  lu.assertEquals(reply.card.skill, skill)
  room:handleUseCardReply(p, reply)
  return reply
end

function suite:testBottomHealsAndStopsAtLimit()
  scenario(function(room, p)
    room:loseHp(p, 2)
    room:setPlayerMark(p, S.decrease, 2)
    bottom(room, "peach")
    local id = bottom(room, "peach")
    local hp = p.hp
    lu.assertEquals(play(room, p, S.bottom).card.subcards, {id})
    lu.assertEquals(p.hp, hp + 1)
    lu.assertEquals(p:getMark(S.used), 1)
    lu.assertEquals(Request:new(p, "PlayCard"):getResult(p), "")
  end)
end

function suite:testBottomJinkAndPureResponse()
  scenario(function(room, p, other)
    room.current, p.phase, other.phase = other, Player.NotActive, Player.Play
    for _ = 1, 3 do bottom(room, "lightning") end
    bottom(room, "slash")
    bottom(room, "jink")
    local hp = p.hp
    room:useCard {from = other, tos = {p}, card = Fk:cloneCard("ziqiao__slash")}
    lu.assertEquals(p.hp, hp)
    lu.assertEquals(p:getMark(S.used), 1)
    room:useCard {from = other, tos = {p}, card = Fk:cloneCard("ziqiao__duel")}
    lu.assertEquals(p.hp, hp - 1)
    lu.assertEquals(p:getMark(S.used), 1)
  end)
end

function suite:testBattlePeachAttacksAndDodges()
  scenario(function(room, p, other)
    Battle.enter(room)
    for _ = 1, 3 do bottom(room, "peach") end
    local reply = play(room, p, S.bottom)
    local to = room:getPlayerById(reply.targets[1])
    lu.assertEquals(to.hp, to.maxHp - 1)
    room.current, p.phase, other.phase = other, Player.NotActive, Player.Play
    local hp = p.hp
    room:useCard {from = other, tos = {p}, card = Fk:cloneCard("ziqiao__slash")}
    lu.assertEquals(p.hp, hp)
    lu.assertEquals(p:getMark(S.used), 2)
  end)
end

local Sun = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.sunchen"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local shilu = "ziqiao__skill_am_wu122_1"
local sunchen = "ziqiao_heg__am_wu122"

function suite:testXiongnueForecastFromBothSeats()
  scenario(function(room, p, other, unlisted)
    room:setPlayerMark(p, Sun.factions, {other.kingdom})
    local function hit(from, to, card, value)
      local hp = to.hp
      for _, who in ipairs({from, to}) do
        local result = Damage.assess(who.ai, to, 1, fk.NormalDamage, {source = from, card = card})
        lu.assertEquals(result.direct, value)
      end
      room:damage {from = from, to = to, damage = 1, card = card}
      lu.assertEquals(hp - to.hp, value)
    end
    hit(p, other, Fk:cloneCard("ziqiao__slash"), 2)
    hit(other, p, nil, 0)
    hit(other, p, Fk:cloneCard("ziqiao__slash"), 2)
    hit(p, unlisted, Fk:cloneCard("ziqiao__slash"), 1)
  end, sunchen)
end

local function pool(room)
  room.disabled_generals = {}
  require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_discard").reset(room)
  room:setTag(require("packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.guest_factions").key, nil)
  room:setBanner("all_kingdoms", {"wei", "shu", "wu", "qun"})
end

function suite:testShiluKeepsMultipleFactionsAndCycles()
  scenario(function(room, p)
    pool(room)
    local multi = "ziqiao_heg__weishujin028"
    Sun.store(room, p, {"ziqiao_test__wei_1", "ziqiao_test__wei_2", multi}, shilu)
    lu.assertEquals(p:getTableMark(Sun.pile), {multi})
    lu.assertItemsEquals(p:getTableMark(Sun.factions), {"wei", "shu"})
    room.general_pile = {"ziqiao_heg__shu004", "ziqiao_heg__wu012", "ziqiao_heg__qun004"}
    give(room, p, "jink")
    lu.assertEquals(play(room, p, shilu).interaction_data, "ziqiao_shilu_change")
    lu.assertEquals(p.deputyGeneral, "ziqiao_heg__shu004")
    lu.assertEquals(#p:getTableMark(Sun.factions), 4)
    lu.assertEquals(play(room, p, shilu).interaction_data, "ziqiao_shilu_draw")
    lu.assertEquals(p:getHandcardNum(), 4)
  end, sunchen, "ziqiao_heg__wei002")
end

function suite:testShiluKeepsValuableDeputyWhenPileIsFull()
  scenario(function(room, p)
    pool(room)
    Sun.store(room, p, {"ziqiao_heg__weishujin028", "ziqiao_heg__wu012", "ziqiao_heg__qun004"}, shilu)
    lu.assertEquals(Request:new(p, "PlayCard"):getResult(p), "")
  end, sunchen, "ziqiao_heg__wei002")
end

local function deathTurn(room, p, current, victim)
  room.current, p.phase = current, Player.NotActive
  local turn = GameEvent.Turn:create(TurnData:new(current, "game_rule", {}))
  function turn:main() room:killPlayer {who = victim} end
  turn:exec()
end

function suite:testZhibianTakesCrownAndTurn()
  scenario(function(room, p, current, victim)
    for _ = 1, 3 do bottom(room, "lightning") end
    local id = table.find(Fk:getAllCardIds(), function(i) return Fk:getCardById(i).name == "ziqiao__xuwang_zhimian" end)
    room:moveCardTo(id, Card.DiscardPile, nil, fk.ReasonJustMove)
    deathTurn(room, p, current, victim)
    lu.assertEquals(S.limit(p), 2)
    lu.assertIs(room:getCardOwner(id), p)
    lu.assertEquals(room.extra_turn_list[1].reason, "ziqiao__skill_em_am_wei002_jin009_3")
  end)
end

function suite:testZhibianPreservesLastPeachWithoutCrown()
  scenario(function(room, p, current, victim)
    room:setPlayerMark(p, S.decrease, 2)
    bottom(room, "peach")
    deathTurn(room, p, current, victim)
    lu.assertEquals(S.limit(p), 1)
  end)
end

local function noBottom(room, p)
  room:setPlayerMark(p, S.decrease, 3)
end

function suite:testFlagBorrowsZhihengAndKeepsPaymentSeparate()
  scenario(function(room, p)
    noBottom(room, p)
    for _ = 1, 3 do give(room, p, "lightning") end
    local payment = play(room, p, S.banner).card.subcards[1]
    lu.assertEquals(room.draw_pile[#room.draw_pile], payment)
    lu.assertEquals(p:usedSkillTimes(S.gifts.wu, Player.HistoryPhase), 1)
    lu.assertEquals(p:getHandcardNum(), 3)
  end)
end

function suite:testFlagBorrowsLianjiAndPreservesSlash()
  scenario(function(room, p, other)
    for _, to in ipairs(room:getOtherPlayers(p)) do room:setPlayerProperty(to, "kingdom", "han") end
    for _ = 1, 3 do bottom(room, "jink") end
    room:setPlayerProperty(other, "hp", 2)
    give(room, p, "lightning")
    give(room, p, "lightning")
    local slash = give(room, p, "slash")
    local payment = play(room, p, S.banner).card.subcards[1]
    lu.assertEquals(S.window(room, p)[1], payment)
    lu.assertEquals(other:getMark("ziqiao_skill_han006_1_next_damage-turn"), 1)
    lu.assertEquals(other:getHandcardNum(), 1)
    lu.assertEquals(p:getCardIds("h"), {slash})
  end)
end

function suite:testFlagJizhiPaysThenUsesBottom()
  scenario(function(room, p)
    for _ = 1, 3 do bottom(room, "lightning") end
    local id = give(room, p, "peach")
    room:loseHp(p, 1)
    local trick = room:printCard("ex_nihilo", Card.Heart, 7)
    room:obtainCard(p, trick, true)
    room:useCard {from = p, tos = {p}, card = trick}
    lu.assertEquals(p:getHandcardNum(), 3)
    lu.assertEquals(S.window(room, p)[1], id)
    p:throwAllCards("h")
    lu.assertEquals(play(room, p, S.bottom).card.subcards, {id})
    lu.assertEquals(p.hp, p.maxHp)
  end)
end

function suite:testFlagFangzhuPaysOnlyForAValidTarget()
  scenario(function(room, p, other)
    local id = give(room, p, "lightning")
    for _, to in ipairs(room:getOtherPlayers(p)) do
      room:setPlayerProperty(to, "kingdom", "wei")
      room:setPlayerProperty(to, "faceup", false)
    end
    room:damage {from = other, to = p, damage = 1}
    lu.assertEquals(p:getCardIds("h"), {id})
    room:setPlayerProperty(other, "faceup", true)
    room:damage {from = other, to = p, damage = 1}
    lu.assertFalse(other.faceup)
    lu.assertEquals(S.window(room, p)[1], id)
  end)
end

function suite:testFlagLangguTakesEnemyCard()
  scenario(function(room, p, other, hidden)
    room:setPlayerProperty(hidden, "kingdom", "unknown")
    room:setPlayerProperty(room.players[8], "kingdom", "shu")
    local id = give(room, p, "lightning")
    local loot = give(room, other, "peach")
    room:damage {from = other, to = p, damage = 1}
    lu.assertEquals(S.window(room, p)[1], id)
    lu.assertEquals(p:getCardIds("h"), {loot})
  end)
end

function suite:testFlagYingshiReservesRetrialCard()
  scenario(function(room, p)
    noBottom(room, p)
    local pay = room:printCard("ziqiao__lightning", Card.Spade, 6).id
    room:obtainCard(p, pay, true)
    local heart = give(room, p, "lightning")
    local top = room:printCard("ziqiao__slash", Card.Spade, 3).id
    room:moveCards {ids = {top}, toArea = Card.DrawPile, drawPilePosition = 1, moveReason = fk.ReasonPut}
    local judge = {who = p, reason = "lightning_skill", pattern = "."}
    room:judge(judge)
    lu.assertEquals(judge.card.id, heart)
    lu.assertEquals(room.draw_pile[#room.draw_pile], pay)
  end)
end

function suite:testFlagChuitongMovesOnlyLegalEquipment()
  scenario(function(room, p, other)
    room.current, p.phase = other, Player.NotActive
    local pay = give(room, p, "lightning")
    local id = give(room, other, "vine")
    room:moveCardTo(id, Card.PlayerEquip, other, fk.ReasonJustMove)
    room:loseHp(other, other.hp)
    lu.assertEquals(room:getCardArea(id), Card.PlayerEquip)
    lu.assertIs(room:getCardOwner(id), p)
    lu.assertEquals(S.window(room, p)[1], pay)
  end)
end

function suite:testFlagWanshaDeniesRescue()
  scenario(function(room, p, other, third)
    local dying = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.qun_dying"
    local ask, restricted = room.askToUseCard, false
    function room:askToUseCard(who, params)
      if (params.pattern or ""):find("peach", 1, true) then
        restricted = restricted or table.contains(other:getTableMark(dying.WANSHA_MARK), p.id)
      end
      return ask(self, who, params)
    end
    local pay = give(room, p, "lightning")
    give(room, third, "peach")
    room:loseHp(other, other.hp)
    room.askToUseCard = ask
    lu.assertTrue(restricted)
    lu.assertEquals(S.window(room, p)[1], pay)
    lu.assertTrue(other.dead)
  end)
end

function suite:testBottomSurvivesLethalDuelWithNullification()
  scenario(function(room, p, other)
    room.current, p.phase, other.phase = other, Player.NotActive, Player.Play
    room:setPlayerProperty(p, "hp", 1)
    room:setPlayerMark(p, S.decrease, 2)
    local id = bottom(room, "nullification")
    room:useCard {from = other, tos = {p}, card = Fk:cloneCard("ziqiao__duel")}
    lu.assertEquals(room:getCardArea(id), Card.DiscardPile)
    lu.assertEquals(p:getMark(S.used), 1)
    lu.assertEquals(p.hp, 1)
  end)
end

function suite:testBottomPeachSavesDyingLord()
  scenario(function(room, p)
    room:setPlayerMark(p, S.decrease, 2)
    local id = bottom(room, "peach")
    room:setPlayerProperty(p, "hp", 0)
    room:enterDying {who = p}
    lu.assertEquals(p.hp, 1)
    lu.assertEquals(room:getCardArea(id), Card.DiscardPile)
    lu.assertEquals(p:getMark(S.used), 1)
  end)
end

return {name = "ziqiao_robot_wild"}
