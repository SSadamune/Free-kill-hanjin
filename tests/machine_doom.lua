local rooms = __dofile("../../../tests/support/hegemony.lua")
local clients = __dofile("../../../tests/support/client_room.lua")
local Status = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.skill_status"
local mark = "ziqiao_machine_doom"
Testziqiao_machine_doom = { tearDown = rooms.clearRoom }

local function scenario(withHuman, fn)
  local backend = FkTest.createFakeRoom({ 1, 2, 3, 4, 5, 6, 7, 8 })
  for i = withHuman and 1 or 0, 7 do backend:getPlayers():at(i):setState(fk.Player_Robot) end
  local room = rooms.createRoom {
    mode = "ziqiao_heg_mode", realSelection = true, backend = backend,
    -- 原生服务器无人连接会直接结束房间。仅在全机器人夹具中模拟保持连接的战报宿主。
    configure = function(current)
      if not withHuman then current.checkNoHuman = Util.FalseFunc end
    end,
    blankKingdoms = { "wei", "shu", "wu", "qun", "han", "jin", "shu", "wei" },
    settings = { ziqiao_faction_ban_enabled = false },
  }
  local done = false
  FkTest.runInRoom(function()
    local player = room:getPlayerById(2)
    room:setCurrent(player)
    fn(room, player, room:getPlayerById(1))
    done = true
  end)
  lu.assertTrue(done)
end

local function round(room, n)
  room:setBanner("RoundCount", n)
  room.logic:trigger(fk.RoundStart, room.current, {})
end

local function checkAll(room, n)
  for _, p in ipairs(room.alive_players) do lu.assertEquals(p:getMark(mark), n) end
end

function Testziqiao_machine_doom:testSevenCompleteRoundsThenStackAndShowToClient()
  scenario(false, function(room, actor)
    for n = 1, 15 do
      round(room, n)
      checkAll(room, (n-1) // 7)
      room.logic:trigger(fk.RoundEnd, actor, {})
      checkAll(room, (n-1) // 7)
    end
    lu.assertTrue(Status.watches(mark))
    clients.run(room, function(players)
      local state = table.find(Status.forPlayer(players[actor.seat]), function(s) return s.id == mark end)
      lu.assertEquals(state.title, "智械末日")
      lu.assertEquals(state.value, "2")
      lu.assertStrContains(state.description, "准备阶段，摸X张牌")
      lu.assertStrContains(state.description, "如果你本回合造成过的伤害小于X，你失去二者差值的体力")
    end)
  end)
end

function Testziqiao_machine_doom:testHumanTrustAndMidRoundDeath()
  scenario(true, function(room, actor, human)
    human._splayer:setState(fk.Player_Trust)
    round(room, 1)
    round(room, 17)
    checkAll(room, 0)
    room:killPlayer { who = human }
    lu.assertTrue(human.dead)
    room.logic:trigger(fk.RoundEnd, actor, {})
    for n = 18, 24 do round(room, n) end
    checkAll(room, 0)
    round(room, 25)
    checkAll(room, 1)
    room:revivePlayer(human)
    checkAll(room, 0)
  end)
end

local function turnWithDamage(room, actor, action)
  local original = room.logic.trigger
  local ran = false
  function room.logic:trigger(event, target, data, ...)
    if event == fk.EventPhaseProceeding and target == actor and data.phase == Player.Start then
      ran = true
      action()
    end
    return original(self, event, target, data, ...)
  end
  GameEvent.Turn:create(TurnData:new(actor, "game_rule", {Player.Start})):exec()
  room.logic.trigger = original
  lu.assertTrue(ran)
end

function Testziqiao_machine_doom:testPreparationAndTurnDamageResetEvenInExtraTurns()
  scenario(false, function(room, actor, other)
    round(room, 1)
    round(room, 15)
    local hp, hand = actor.hp, actor:getHandcardNum()
    turnWithDamage(room, actor, function()
      room:damage { from = actor, to = other, damage = 2 }
    end)
    lu.assertEquals({actor.hp, actor:getHandcardNum()}, {hp, hand+2})
    -- 没有准备阶段的额外回合不摸牌，上个回合造成的伤害不能免除这次失去体力。
    GameEvent.Turn:create(TurnData:new(actor, "test", {})):exec()
    lu.assertEquals({actor.hp, actor:getHandcardNum()}, {hp-2, hand+2})
    lu.assertEquals(actor:getMark(mark), 2)
  end)
end

function Testziqiao_machine_doom:testOnlyLoseTheDifferenceAfterPartialDamage()
  scenario(false, function(room, actor, other)
    round(room, 1)
    round(room, 22)
    local hp, hand = actor.hp, actor:getHandcardNum()
    turnWithDamage(room, actor, function()
      room:damage { from = actor, to = other, damage = 1 }
    end)
    lu.assertEquals({actor.hp, actor:getHandcardNum()}, {hp-2, hand+3})
  end)
end

function Testziqiao_machine_doom:testDamageAccumulatesAcrossTargetsAndExcessDoesNotHeal()
  scenario(false, function(room, actor, other)
    round(room, 1)
    round(room, 15)
    room:setPlayerProperty(actor, "hp", actor.maxHp - 1)
    local hp = actor.hp
    turnWithDamage(room, actor, function()
      room:damage { from = actor, to = other, damage = 1 }
      room:damage { from = actor, to = room:getPlayerById(3), damage = 1 }
      room:damage { from = actor, to = room:getPlayerById(4), damage = 1 }
    end)
    lu.assertEquals(actor.hp, hp)
  end)
end

function Testziqiao_machine_doom:testTakingDamageDoesNotExemptTheActiveRobot()
  scenario(false, function(room, actor, other)
    round(room, 1)
    round(room, 8)
    local hp, hand = actor.hp, actor:getHandcardNum()
    turnWithDamage(room, actor, function()
      room:damage { from = other, to = actor, damage = 1 }
    end)
    lu.assertEquals({actor.hp, actor:getHandcardNum()}, {hp-2, hand+1})
  end)
end

-- 截图中的两张装备反复易手。使用真实机器人回复，保留普通摸牌及替代摸牌的差异。
function Testziqiao_machine_doom:testCanshiExchangeStopsBeingTheOnlySourceOfCards()
  scenario(false, function(room, actor, sun)
    local fixture = __dofile("../../../tests/support/skill_test.lua")
    fixture.installDualGenerals(room, actor, {main = "ziqiao_test__shu_1", deputy = "ziqiao_test__shu_2"})
    fixture.installDualGenerals(room, sun, {main = "ziqiao_heg__wu045", deputy = "ziqiao_test__wu_2"})
    for _, p in ipairs(room.players) do
      p.ai.personalityAxes = nil
      if p ~= actor and p ~= sun then room:killPlayer {who = p} end
    end
    for _, p in ipairs({actor, sun}) do p:throwAllCards("he") end
    local chain = room:printCard("ziqiao__black_chain", Card.Spade, 13)
    local seal = room:printCard("ziqiao__zhoujun_lingbingyin", Card.Spade, 2)
    room:moveCardTo(chain, Card.PlayerEquip, sun, fk.ReasonPut)
    room:moveCardTo(seal, Card.PlayerEquip, sun, fk.ReasonPut)
    local logs, broadcast = {}, room.doBroadcastNotify
    function room:doBroadcastNotify(cmd, msg, ...)
      if cmd == "GameLog" and msg.arg == "ziqiao__skill_wu045_1" and msg.type:startsWith("#InvokeSkill") then
        table.insert(logs, {msg.type, msg.from, msg.to})
      end
      return broadcast(self, cmd, msg, ...)
    end
    for n = 1, 7 do
      room:setCurrent(actor)
      round(room, n)
      for _, p in ipairs({actor, sun}) do
        room:setCurrent(p)
        GameEvent.Turn:create(TurnData:new(p, "game_rule", {Player.Start, Player.Draw, Player.Play})):exec()
        lu.assertItemsEquals(p:getCardIds("e"), {chain.id, seal.id})
        lu.assertTrue(p:isKongcheng())
      end
      lu.assertEquals(logs, {
        {"#InvokeSkillZiqiaoOther", actor.id, {sun.id}},
        {"#InvokeSkillTo", sun.id, {actor.id}},
      })
      logs = {}
      room.logic:trigger(fk.RoundEnd, sun, {})
      room:clearHistory(Player.HistoryRound)
    end
    room.doBroadcastNotify = broadcast
    room:setCurrent(actor)
    round(room, 8)
    -- 只走到摸牌后。〖残蚀〗至多替代其中一次摸牌，不让随后随机摸到的牌影响断言。
    local hp = actor.hp
    GameEvent.Turn:create(TurnData:new(actor, "game_rule", {Player.Start, Player.Draw})):exec()
    lu.assertTrue(actor:getHandcardNum() >= 3)
    lu.assertEquals(actor.hp, hp-1)
  end)
end

return { name = "ziqiao_machine_doom" }
