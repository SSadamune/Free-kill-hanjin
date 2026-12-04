-- 延迟确定势力（Issue #2）：模式开关、选将时只记录候选、首次明置时选择，
-- 以及响应效果按全部候选势力判断并在亮将时固定该势力。
local support = __dofile("../../../tests/support/hegemony.lua")
local fixture = __dofile("../../../tests/support/skill_test.lua")
local Guest = require "packages.qiao.pkg.qiao_mode.rules.guest_factions"
local Selection = require "packages.qiao.pkg.qiao_mode.rules.selection"
local Deferred = require "packages.qiao.pkg.qiao_mode.rules.deferred_kingdom"
local Modes = require "packages.qiao.pkg.qiao_mode.modes"

Testqiao_deferred_kingdom = {
  setup = function()
    __dofile("../../../tests/support/guest_allegiance_content.lua")
  end,
  tearDown = support.clearRoom,
}

local DUAL_A = "qiao_test__guest_dual_1"
local DUAL_B = "qiao_test__guest_dual_2"

local function fakeRoom(mode, value)
  return {
    getSettings = function(_, key)
      if key == "gameMode" then return mode end
      if key == Deferred.settingKey then return value end
    end,
  }
end

local function storeDualFactions(room)
  room:setBanner("all_kingdoms", { "wei", "shu" })
  local map = room:getTag(Guest.key) or {}
  for _, name in ipairs({ DUAL_A, DUAL_B }) do
    map[name] = { name = name, source = "original", kingdoms = { "wei", "shu" } }
  end
  room:setTag(Guest.key, map)
end

local function createRoom(mode, settings)
  local room = support.createRoom {
    mode = mode or "qiao_heg_mode",
    realSelection = true,
    settings = settings or {},
  }
  storeDualFactions(room)
  return room
end

--- 安装一对双暗将牌，并保留等待确定的候选势力。
local function hiddenPair(room, player)
  fixture.installDualGenerals(room, player, {
    main = DUAL_A, deputy = DUAL_B, kingdom = "wei",
  })
  player:hideGeneral(false)
  player:hideGeneral(true)
  room:setPlayerProperty(player, "kingdom", "unknown")
  Deferred.store(room, player, { "wei", "shu" })
end

local function withAskKingdom(reply, fn)
  local original = Selection.askKingdom
  local calls = 0
  Selection.askKingdom = function(_, _, legal)
    calls = calls + 1
    return type(reply) == "function" and reply(legal) or reply
  end
  local ok, err = pcall(fn)
  Selection.askKingdom = original
  if not ok then error(err, 0) end
  return calls
end

function Testqiao_deferred_kingdom:testModeDefaultsAndFreeSwitch()
  lu.assertTrue(Deferred.enabled(fakeRoom(Modes.collection)))
  lu.assertTrue(Deferred.enabled(fakeRoom(Modes.free)))
  lu.assertFalse(Deferred.enabled(fakeRoom(Modes.free, false)))
  lu.assertFalse(Deferred.enabled(fakeRoom(Modes.locked)))
  lu.assertFalse(Deferred.enabled(fakeRoom(Modes.landlord)))
  lu.assertFalse(Deferred.enabled(fakeRoom(Modes.humanVsAI)))
  lu.assertFalse(Deferred.enabled(nil))
end

function Testqiao_deferred_kingdom:testSelectionKeepsEveryLegalFactionWithoutAsking()
  local room = createRoom()
  local player = room.players[1]
  local offers = { [player] = { DUAL_A, DUAL_B } }
  FkTest.setNextReplies(player, { { DUAL_A, DUAL_B } })
  local pairs, kingdoms, fallbacks, options
  local calls = withAskKingdom("shu", function()
    FkTest.runInRoom(function()
      pairs, kingdoms, fallbacks, options = Selection.choose(room, { player }, offers, nil, true)
    end)
  end)
  lu.assertEquals(calls, 0, "延迟模式不得在选将结束时询问势力")
  lu.assertEquals(pairs[player], { DUAL_A, DUAL_B })
  lu.assertEquals(options[player], { "wei", "shu" })
  lu.assertEquals(kingdoms[player], "wei", "占位值取第一项合法势力")
  lu.assertEquals(#fallbacks, 0)
end

function Testqiao_deferred_kingdom:testNonDeferredSelectionStillAsksImmediately()
  local room = createRoom()
  local player = room.players[1]
  local offers = { [player] = { DUAL_A, DUAL_B } }
  FkTest.setNextReplies(player, { { DUAL_A, DUAL_B }, { "shu" } })
  local kingdoms
  FkTest.runInRoom(function()
    local _, picked = Selection.choose(room, { player }, offers)
    kingdoms = picked
  end)
  lu.assertEquals(kingdoms[player], "shu")
end

function Testqiao_deferred_kingdom:testFirstRevealAsksAmongLegalFactions()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    local calls = withAskKingdom("shu", function()
      player:revealGeneral(false)
    end)
    lu.assertEquals(calls, 1, "首次明置应询问一次势力")
    lu.assertEquals(player.kingdom, "shu")
    lu.assertEquals(player:getMark("__heg_kingdom"), "shu")
    lu.assertEquals(player:getMark("__heg_init_kingdom"), "shu")
    lu.assertNil(Deferred.options(room, player), "确定后应清除候选")
  end)
end

function Testqiao_deferred_kingdom:testForcedRevealSkipsFactionPrompt()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    local calls = withAskKingdom("wei", function()
      Deferred.revealAs(player, false, "shu")
    end)
    lu.assertEquals(calls, 0, "响应已经指定势力，不再询问")
    lu.assertEquals(player.kingdom, "shu")
    lu.assertEquals(player:getMark("__heg_kingdom"), "shu")
    lu.assertNil(Deferred.options(room, player))
  end)
end

function Testqiao_deferred_kingdom:testUnrelatedFactionIsNotAValidResponse()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    lu.assertTrue(Deferred.includes(player, "wei"))
    lu.assertTrue(Deferred.includes(player, "shu"))
    lu.assertFalse(Deferred.includes(player, "wu"))
    lu.assertFalse(Deferred.includes(player, "wild"))
  end)
end

function Testqiao_deferred_kingdom:testHiddenSingleRevealedPositionIsNotAskedAgain()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    local calls = withAskKingdom("wei", function()
      Deferred.revealAs(player, true, "wei")
    end)
    lu.assertEquals(calls, 0)
    lu.assertEquals(player.kingdom, "wei")
    -- 主将再明置时势力已经确定，不重复询问。
    local again = withAskKingdom("shu", function()
      player:revealGeneral(false)
    end)
    lu.assertEquals(again, 0)
    lu.assertEquals(player.kingdom, "wei")
  end)
end

function Testqiao_deferred_kingdom:testWildMainRevealDoesNotAsk()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    fixture.installDualGenerals(room, player, {
      main = "qiao_heg__em_am_wei002_jin009", deputy = DUAL_B, kingdom = "wei",
    })
    player:hideGeneral(false)
    player:hideGeneral(true)
    room:setPlayerProperty(player, "kingdom", "unknown")
    room:setPlayerMark(player, "__heg_wild", 1)
    Deferred.store(room, player, { "wei", "shu" })
    local calls = withAskKingdom("shu", function()
      player:revealGeneral(false)
    end)
    lu.assertEquals(calls, 0, "野心家主将明置即成为野，不询问常规势力")
    lu.assertEquals(player.kingdom, "wild")
    lu.assertNil(Deferred.options(room, player))
  end)
end

function Testqiao_deferred_kingdom:testChosenFactionCanOverflowIntoWild()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    for seat = 2, 5 do
      fixture.installDualGenerals(room, room.players[seat], {
        main = "qiao_test__wei_1", deputy = "qiao_test__wei_2", kingdom = "wei",
      })
    end
    hiddenPair(room, player)
    local calls = withAskKingdom("wei", function()
      player:revealGeneral(false)
    end)
    lu.assertEquals(calls, 1)
    lu.assertEquals(player.kingdom, "wild", "确定魏势力后仍按明置人数上限转为野心家")
    lu.assertEquals(player:getMark("__heg_kingdom"), "wei", "占位记录保留本次声明的魏势力")
  end)
end

function Testqiao_deferred_kingdom:testDeathFlipAsksDyingPlayerAndRevealsCards()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
  end)
  FkTest.setNextReplies(player, { { "shu" } })
  FkTest.runInRoom(function()
    room:killPlayer { who = player }
  end)
  lu.assertEquals(player.kingdom, "shu", "死亡翻牌应由死亡角色确定势力")
  lu.assertEquals(player.general, DUAL_A, "死亡翻牌应亮出主将")
  lu.assertEquals(player.deputyGeneral, DUAL_B, "死亡翻牌应亮出副将")
  lu.assertNil(Deferred.options(room, player))
end

function Testqiao_deferred_kingdom:testDeathFlipWithoutPendingUsesRecordedFaction()
  local room = createRoom()
  local player = room.players[1]
  FkTest.runInRoom(function()
    hiddenPair(room, player)
    Deferred.clear(room, player)
  end)
  local calls = withAskKingdom("shu", function()
    FkTest.runInRoom(function() room:killPlayer { who = player } end)
  end)
  lu.assertEquals(calls, 0, "旧流程已有记录势力，死亡翻牌不再询问")
  lu.assertEquals(player.kingdom, "wei")
  lu.assertEquals(player.general, DUAL_A)
  lu.assertEquals(player.deputyGeneral, DUAL_B)
end

return { name = "qiao_deferred_kingdom" }
