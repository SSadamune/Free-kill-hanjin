local support = __dofile("../../../tests/support/hegemony.lua")
local skillTest = __dofile("../../../tests/support/skill_test.lua")
local Heg = require "packages.hegemony.util"

Testqiao_robot_hegemony_resources = { setup = support.initQiaoRoom, tearDown = support.clearRoom }

local function scenario(fn, kingdoms)
  local ok, err
  FkTest.runInRoom(function()
    ok, err = xpcall(function()
      local room = FkTest.room
      skillTest.installBlankGenerals(room, kingdoms or { "wei", "wei", "shu", "wu", "qun", "jin", "han", "shu" })
      for _, player in ipairs(room.players) do
        player.ai.personality = nil
        local hand = player:getCardIds("h")
        if #hand > 0 then room:throwCard(hand, "test", player, player) end
      end
      local player = room.players[1]
      player.serverplayer:setState(fk.Player_Robot)
      room.current = player
      room:setPlayerProperty(player, "phase", Player.Play)
      fn(room, table.unpack(room.players, 1, 3))
    end, debug.traceback)
  end)
  assert(ok, err or "Robot resource scenario did not reach its assertions")
end

local function give(room, player, name, suit)
  local card = room:printCard(name, suit or Card.Heart, 5)
  room:obtainCard(player, card, true)
  return card.id
end

local function play(room, player, skill, option)
  local response = Request:new(player, "PlayCard"):getResult(player)
  lu.assertEquals(response.card.skill, skill)
  lu.assertEquals(response.interaction_data, option)
  room:handleUseCardReply(player, response)
  return response
end

function Testqiao_robot_hegemony_resources:testVanguardAndWildChoosePresentHiddenTarget()
  scenario(function(room, player, _, enemy)
    enemy:hideGeneral(true)
    for _, mark in ipairs({ "vanguard", "wild" }) do
      Heg.addHegMark(player, mark)
      local response = play(room, player, mark .. "_skill&", mark == "wild" and "wild_vanguard" or nil)
      lu.assertEquals(response.targets, { enemy.id })
      lu.assertEquals(player:getMark("@!!" .. mark), 0)
      lu.assertEquals(player:getHandcardNum(), 4)
      room:throwCard(player:getCardIds("h"), "test", player, player)
    end
  end)
end

function Testqiao_robot_hegemony_resources:testCompanionDrawAndFishDrawThroughPlayCard()
  scenario(function(room, player)
    Heg.addHegMark(player, "companion")
    play(room, player, "companion_skill&", "draw2")
    lu.assertEquals(player:getMark("@!!companion"), 0)
    lu.assertEquals(player:getHandcardNum(), 2)
    Heg.addHegMark(player, "yinyangfish")
    play(room, player, "yinyangfish_skill&")
    lu.assertEquals(player:getMark("@!!yinyangfish"), 0)
    lu.assertEquals(player:getHandcardNum(), 3)
  end)
end

function Testqiao_robot_hegemony_resources:testDiscardKeepsMarkersUntilThereAreUsefulCardsToSave()
  scenario(function(room, player)
    Heg.addHegMark(player, "yinyangfish")
    Heg.addHegMark(player, "wild")
    room:setPlayerProperty(player, "phase", Player.Discard)
    local phase = { who = player, phase = Player.Discard }
    room.logic:trigger(fk.EventPhaseStart, player, phase)
    lu.assertEquals(player:getMark("@!!yinyangfish"), 1)
    lu.assertEquals(player:getMark("@!!wild"), 1)
    local limit = player:getMaxCards()
    for _ = 1, limit + 2 do give(room, player, "qiao__peach") end
    room.logic:trigger(fk.EventPhaseStart, player, phase)
    lu.assertEquals(player:getMark("@!!yinyangfish"), 0)
    lu.assertEquals(player:getMark("@!!wild"), 1)
    lu.assertEquals(player:getMaxCards(), limit + 2)
    for _ = 1, 2 do give(room, player, "qiao__peach") end
    room.logic:trigger(fk.EventPhaseStart, player, phase)
    lu.assertEquals(player:getMark("@!!wild"), 0)
    lu.assertEquals(player:getMaxCards(), limit + 4)
  end)
end

function Testqiao_robot_hegemony_resources:testMarkerPeachHealsDuringPlay()
  scenario(function(room, player)
    room:setPlayerProperty(player, "hp", 1)
    Heg.addHegMark(player, "companion")
    play(room, player, "companion_skill&", "companion_peach")
    lu.assertEquals(player.hp, 2)
    lu.assertEquals(player:getMark("@!!companion"), 0)
  end)
end

function Testqiao_robot_hegemony_resources:testMarkerPeachSavesAllyAndRefusesEnemy()
  scenario(function(room, player, ally, enemy)
    for _, mark in ipairs({ "companion", "wild" }) do
      Heg.addHegMark(player, mark)
      room:setPlayerProperty(enemy, "hp", 0)
      local request = { skill_name = "peach", pattern = "peach", prompt = "#AskForPeaches:" .. enemy.id,
        extra_data = { analepticRecover = true, must_targets = { enemy.id }, fix_targets = { enemy.id } } }
      lu.assertNil(room:askToUseCard(player, request))
      lu.assertEquals(player:getMark("@!!" .. mark), 1)
      room:setPlayerProperty(ally, "hp", 0)
      room:enterDying { who = ally }
      lu.assertEquals(ally.hp, 1)
      lu.assertEquals(player:getMark("@!!" .. mark), 0)
    end
  end)
end

return { name = "qiao_robot_hegemony_resources" }
